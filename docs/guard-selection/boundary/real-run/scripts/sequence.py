#!/usr/bin/env python3
"""Runs the sequence through the HTTP API and reads the result from MariaDB.

sequence.py <variant> <label> <order>[,<order>...]
  variant : prefix | fixed      (only a label; the server that is running decides)
  order   : loan-first | savings-first | savings-only   (order in which the products, and so their mappings, are made)
            loan-first-savings-mapped-first | savings-first-loan-mapped-first
            (the first product is made without accounting and switched to cash accounting after the second is made)
<order> may end in ":k": k deposits, on k successive days, instead of one.
Every <order> makes a new pair of products. A pair is refused unless both products got the same number.
"""
import base64, datetime, json, os, re, subprocess, sys, time, urllib.request, urllib.error

W = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = "http://127.0.0.1:18080/fineract-provider/api/v1"
variant, label, orders = sys.argv[1], sys.argv[2], sys.argv[3].split(",")
OUT = f"{W}/evidence/{variant}/{label}"
os.makedirs(OUT, exist_ok=True)
httplog = open(f"{OUT}/http.jsonl", "w")
sqllog = open(f"{OUT}/sql.txt", "w")
AUTH = base64.b64encode(b"mifos:password").decode()   # the demo login every fresh Fineract database is seeded with
FMT = "dd MMMM yyyy"

def api(method, path, body=None, ok=(200, 202)):
    req = urllib.request.Request(BASE + path, method=method, data=None if body is None else json.dumps(body).encode())
    for k, v in (("Fineract-Platform-TenantId", "default"), ("Content-Type", "application/json"), ("Authorization", "Basic " + AUTH)):
        req.add_header(k, v)
    try:
        with urllib.request.urlopen(req) as r: status, text = r.status, r.read().decode()
    except urllib.error.HTTPError as e: status, text = e.code, e.read().decode()
    httplog.write(json.dumps({"method": method, "path": path, "request": body, "status": status, "response": json.loads(text) if text else None}) + "\n"); httplog.flush()
    if status not in ok: raise SystemExit(f"{method} {path} -> {status} {text[:1500]}")
    return json.loads(text) if text else None

def sql(q, note="", db="fineract_default", quiet=False, table=True):
    r = subprocess.run(["docker", "exec", "-i", "gbx-mariadb", "mariadb", "-uroot", "-pmysql", *(["-t"] if table else ["-B"]), db], input=q, capture_output=True, text=True)
    if r.returncode: raise SystemExit(r.stderr)
    if not quiet: sqllog.write(f"-- {note}\n{q.strip()}\n{r.stdout}\n"); sqllog.flush()
    return r.stdout

def rows(q, note=""):
    if note: sql(q, note)
    t = sql(q, quiet=True, table=False).splitlines()
    return [dict(zip(t[0].split("\t"), l.split("\t"))) for l in t[1:]] if t else []

def gl(name, typ, tag):
    return api("POST", "/glaccounts", {"name": f"{name} {tag}", "glCode": f"{name}-{tag}".replace(" ", "")[:44], "manualEntriesAllowed": True, "type": typ, "usage": 1})["resourceId"]

ASSET, LIAB, INCOME, EXPENSE = 1, 2, 4, 5

def savings_product(tag, late=False):
    a = {k: gl("SAV " + k, t, tag) for k, t in (("reference", ASSET), ("overdraft", ASSET), ("control", LIAB), ("suspense", LIAB),
         ("interest", EXPENSE), ("writeoff", EXPENSE), ("fees", INCOME), ("penalties", INCOME), ("odinterest", INCOME))}
    body = {"name": f"Savings {tag}", "shortName": tag[-4:], "currencyCode": "USD", "digitsAfterDecimal": 2, "inMultiplesOf": 0, "locale": "en",
        "nominalAnnualInterestRate": 10, "interestCompoundingPeriodType": 1, "interestPostingPeriodType": 1, "interestCalculationType": 1, "interestCalculationDaysInYearType": 365,
        "accountingRule": 2, "savingsReferenceAccountId": a["reference"], "overdraftPortfolioControlId": a["overdraft"], "savingsControlAccountId": a["control"],
        "transfersInSuspenseAccountId": a["suspense"], "interestOnSavingsAccountId": a["interest"], "writeOffAccountId": a["writeoff"],
        "incomeFromFeeAccountId": a["fees"], "incomeFromPenaltyAccountId": a["penalties"], "incomeFromInterestId": a["odinterest"]}
    return create("/savingsproducts", body, late), a

def loan_product(tag, late=False):
    a = {k: gl("LOAN " + k, t, tag) for k, t in (("fund", ASSET), ("portfolio", ASSET), ("suspense", ASSET), ("interest", INCOME), ("fees", INCOME),
         ("penalties", INCOME), ("recovery", INCOME), ("writeoff", EXPENSE), ("overpayment", LIAB))}
    body = {"name": f"Loan {tag}", "shortName": tag[-4:], "currencyCode": "USD", "locale": "en", "dateFormat": FMT, "digitsAfterDecimal": 2, "inMultiplesOf": 0,
        "principal": 10000, "numberOfRepayments": 5, "repaymentEvery": 1, "repaymentFrequencyType": 2, "interestRatePerPeriod": 2, "interestRateFrequencyType": 2,
        "amortizationType": 1, "interestType": 1, "interestCalculationPeriodType": 1, "transactionProcessingStrategyCode": "mifos-standard-strategy",
        "loanScheduleType": "CUMULATIVE", "loanScheduleProcessingType": "HORIZONTAL", "daysInYearType": 1, "daysInMonthType": 1, "isInterestRecalculationEnabled": False,
        "accountingRule": 2, "fundSourceAccountId": a["fund"], "loanPortfolioAccountId": a["portfolio"], "transfersInSuspenseAccountId": a["suspense"],
        "interestOnLoanAccountId": a["interest"], "incomeFromFeeAccountId": a["fees"], "incomeFromPenaltyAccountId": a["penalties"],
        "incomeFromRecoveryAccountId": a["recovery"], "writeOffAccountId": a["writeoff"], "overpaymentLiabilityAccountId": a["overpayment"]}
    return create("/loanproducts", body, late), a

late_bodies = {}
def create(path, body, late):
    if not late: return api("POST", path, body)["resourceId"]
    plain = {k: v for k, v in body.items() if not (k.endswith("AccountId") or k in ("overdraftPortfolioControlId", "incomeFromInterestId"))}
    i = api("POST", path, {**plain, "accountingRule": 1})["resourceId"]
    late_bodies[path] = {k: v for k, v in body.items() if k not in plain or k in ("accountingRule", "locale")}
    return i
def switch_on(path, i): api("PUT", f"{path}/{i}", late_bodies.pop(path))

def day(n): return (datetime.date.today() - datetime.timedelta(days=n)).strftime("%d %B %Y")
START = day(8)
D = {"locale": "en", "dateFormat": FMT}

def make(order, n):
    order, _, k = order.partition(":"); k = int(k or 1)
    tag = "P%03d" % (int(rows("select coalesce(max(id),0) as m from m_savings_product")[0]["m"]) + 1)
    s = l = None; sa = la = {}
    if order == "loan-first": l, la = loan_product(tag); s, sa = savings_product(tag)
    elif order == "savings-first": s, sa = savings_product(tag); l, la = loan_product(tag)
    elif order == "loan-first-savings-mapped-first":
        l, la = loan_product(tag, True); s, sa = savings_product(tag); switch_on("/loanproducts", l)
    elif order == "savings-first-loan-mapped-first":
        s, sa = savings_product(tag, True); l, la = loan_product(tag); switch_on("/savingsproducts", s)
    elif order == "savings-only": s, sa = savings_product(tag)
    else: raise SystemExit("order " + order)
    if l is not None and l != s: raise SystemExit(f"products got different numbers: savings {s}, loan {l}")
    c = api("POST", "/clients", {"officeId": 1, "legalFormId": 1, "firstname": "Test", "lastname": tag, "active": True, "activationDate": START, "submittedOnDate": START, **D})["clientId"]
    acc = api("POST", "/savingsaccounts", {"clientId": c, "productId": s, "submittedOnDate": START, **D})["savingsId"]
    api("POST", f"/savingsaccounts/{acc}?command=approve", {"approvedOnDate": START, **D})
    api("POST", f"/savingsaccounts/{acc}?command=activate", {"activatedOnDate": START, **D})
    dep = api("POST", f"/savingsaccounts/{acc}/transactions?command=deposit", {"transactionDate": START, "transactionAmount": 100000, "paymentTypeId": 1, **D})["resourceId"]
    for i in range(1, k): api("POST", f"/savingsaccounts/{acc}/transactions?command=deposit", {"transactionDate": day(8 - i), "transactionAmount": 1000, "paymentTypeId": 1, **D})
    return {"order": order, "deposits": k, "savingsProduct": s, "loanProduct": l, "savingsAccount": acc, "deposit": dep, "savGL": sa, "loanGL": la}

def run_job():
    subprocess.run(["docker", "exec", "gbx-mariadb", "sh", "-c", ": > /var/lib/mysql/gbx-slow.log"])
    j = api("GET", "/jobs/short-name/SA_PINT")
    last = lambda: api("GET", f"/jobs/{j['jobId']}").get("lastRunHistory") or {}
    before = last().get("version", 0)
    sql("truncate mysql.general_log; set global general_log=1;", quiet=True, db="mysql")
    api("POST", f"/jobs/{j['jobId']}?command=executeJob")
    for _ in range(180):
        time.sleep(1)
        h = last()
        if h.get("version", 0) > before and h.get("jobRunEndTime"): break
    else: raise SystemExit("job did not finish")
    sql("set global general_log=0;", quiet=True, db="mysql")
    # the plan the database logged for the job's own statement
    t = subprocess.run(["docker", "exec", "gbx-mariadb", "sh", "-c", "cat /var/lib/mysql/gbx-slow.log; : > /var/lib/mysql/gbx-slow.log; : > /var/lib/mysql/gbx-general.log"], capture_output=True, text=True).stdout
    plans = [x for x in t.split("# User@Host:") if "glAccountIdForInterestOnSavings" in x and "EXPLAIN" not in x.split("SET timestamp")[-1][:200].upper() and "docker" not in x[:0]]
    sqllog.write("-- plans the database logged for the job's own statement (slow log with log_slow_verbosity=explain); the statement is cut\n")
    for x in plans: sqllog.write("# User@Host:" + "\n".join(l[:260] for l in x.splitlines()) + "\n\n")
    return {"displayName": j["displayName"], "history": h}

pairs = [make(o, i + 1) for i, o in enumerate(orders)]
ids = ",".join(str(p["savingsAccount"]) for p in pairs); prods = ",".join(str(p["savingsProduct"]) for p in pairs)
sql("select version(), @@optimizer_switch\\G", "database")
MAPQ = f"""select m.id as mapping_id, m.product_id, case m.product_type when 1 then 'LOAN' when 2 then 'SAVING' else m.product_type end as product_type,
  m.financial_account_type as role, m.gl_account_id, g.name as gl_account from acc_product_mapping m join acc_gl_account g on g.id=m.gl_account_id
  where m.product_id in ({prods}) and m.payment_type is null and m.charge_id is null and m.financial_account_type in (2,3) order by m.product_id, m.id"""
maps = rows(MAPQ, "mapping rows for roles 2 and 3 (savings: 2 control, 3 interest on savings; loan: 2 portfolio, 3 interest on loans)")
sql(f"select id,savings_account_id,transaction_type_enum,transaction_date,amount from m_savings_account_transaction where savings_account_id in ({ids}) order by id", "transactions before the job")
# the job's own statement, as first captured from the server's log in job-query.sql, run just before the job: which rows, in which order
qf = f"{W}/scripts/job-query-{variant}.sql"
if os.path.exists(qf) and not os.environ.get("NO_REPLAY"):
    q = open(qf).read().replace("\n", " ")
    sql("explain " + q, "EXPLAIN of the job's own statement just before the job")
    r = rows(q); sqllog.write("-- rows of the job's own statement just before the job, in the order returned (account, transaction, GL for interest on savings, GL for savings control)\n")
    for x in r: sqllog.write("  ".join(x[c] for c in ("id", "transactionId", "glAccountIdForInterestOnSavings", "glAccountIdForSavingsControl")) + "\n")
    first = {}
    for x in r: first.setdefault(x["id"], (int(x["glAccountIdForInterestOnSavings"]), int(x["glAccountIdForSavingsControl"])))
    n = int(os.environ.get("REPLAYS", 0)); tally = {}
    for _ in range(n):   # the same statement again, each time on a new connection
        x = rows(q)[0]; k = (x["glAccountIdForInterestOnSavings"], x["glAccountIdForSavingsControl"]); tally[k] = tally.get(k, 0) + 1
    if n: sqllog.write(f"-- first row of {n} further executions on new connections, (interest, control): count\n{tally}\n\n"); print("replays", tally, file=sys.stderr)
else: first = {}
job = run_job()
# the statement the job really sent, taken from the server's own log
g = rows("select event_time, command_type, convert(argument using utf8mb4) as argument from mysql.general_log where argument like '%glAccountIdForInterestOnSavings%' and argument not like '%general_log%' order by event_time")
stmts = [x for x in g if x["command_type"] in ("Execute", "Query")]
open(f"{OUT}/job-query.sql", "w").write("\n;\n".join(x["argument"].replace("\\n", "\n") for x in stmts) + "\n;\n")
if stmts:
    q = stmts[0]["argument"].replace("\\n", " ").replace("\\t", " ")
    sql("explain " + q, "EXPLAIN of the job's own statement (first page), replayed after the job")
JE = f"""select e.entity_id as savings_account, e.savings_transaction_id as txn, t.transaction_type_enum as txn_type, t.transaction_date, if(e.type_enum=1,'CREDIT','DEBIT') as side,
  e.amount, e.account_id as gl_account_id, g.name as gl_account from acc_gl_journal_entry e join m_savings_account_transaction t on t.id=e.savings_transaction_id
  join acc_gl_account g on g.id=e.account_id where t.savings_account_id in ({ids}) order by e.entity_id, e.id"""
je = rows(JE, "journal entries of the accounts (type 1 deposit, booked by the request; type 3 interest posting, booked by the job)")
sql("select id, transaction_type_enum, transaction_date, amount, submitted_on_date from m_savings_account_transaction where savings_account_id in (%s) order by id" % ids, "transactions after the job")
res = []
for p in pairs:
    e = [x for x in je if x["savings_account"] == str(p["savingsAccount"])]
    def booked(side, typ): return sorted({int(x["gl_account_id"]) for x in e if x["side"] == side and x["txn_type"] == typ})
    def mapped(pt): return {int(m["role"]): int(m["gl_account_id"]) for m in maps if m["product_id"] == str(p["savingsProduct"]) and m["product_type"] == pt}
    sm, lm = mapped("SAVING"), mapped("LOAN")
    d, c = booked("DEBIT", "3"), booked("CREDIT", "3")
    def name(ids, role): return "savings" if ids == [sm[role]] else "LOAN" if lm and ids == [lm[role]] else "none" if not ids else "mixed"
    res.append({"order": p["order"], "deposits": p["deposits"], "productNumber": p["savingsProduct"], "savingsAccount": p["savingsAccount"],
        "interestPostings": len({x["txn"] for x in e if x["txn_type"] == "3"}),
        "bookedDebit": d, "bookedCredit": c, "savingsMapped": {"interestOnSavings(3)": sm.get(3), "savingsControl(2)": sm.get(2)},
        "loanMapped": {"interestOnLoans(3)": lm.get(3), "loanPortfolio(2)": lm.get(2)} if lm else None,
        "firstRowBeforeJob(interest,control)": first.get(str(p["savingsAccount"])), "debitIs": name(d, 3), "creditIs": name(c, 2),
        "depositBooked(DEBIT,CREDIT)": [booked("DEBIT", "1"), booked("CREDIT", "1")]})
out = {"variant": variant, "label": label, "job": job, "results": res}
json.dump(out, open(f"{OUT}/result.json", "w"), indent=1)
print(json.dumps(job)); [print(json.dumps(r)) for r in res]
