# X2 / FINERACT-2212: the sequence, run for real

Run on 2026-12-25. Real Fineract server, real MariaDB 11.4.14, products and accounts made over HTTP, the real job "Post Interest For Savings" (SA_PINT) started through the jobs API.

## Results

| | Pre-fix code (2cbca40efe) | Same code + only the diff of 91f0662998 |
| --- | --- | --- |
| Savings accounts whose product shares its number with a loan product | 46 | 22 |
| Interest booked to the savings product's own two accounts | 10 | 22 |
| Interest booked to at least one of the loan product's accounts | **36** | **0** |
| of these on an empty database, first product, one account, one deposit | 11 wrong of 14 | 0 wrong of 10 |

The defect is real and the sequence shows it, **but not on every run**. Three of the 14 clean single runs came out right on the faulty code.
In every wrong case the amounts were right and the entry balanced. Only the GL account was wrong: the debit went to the loan product's interest on loans, the credit to its loan portfolio, or both.
The deposits, booked by the request path, always credited the savings product's own control account, on both codes.

## Accounts, in the clean single runs

Ids are `acc_gl_account.id`. "Interest" is mapping number 3, "control" and "portfolio" number 2. Both products have number 1. Each run booked 8 daily postings, all to the same pair of accounts.

| Order of creation | Savings product's own: interest, control | Loan product's: interest, portfolio | Booked by the job (debit, credit), pre-fix | Booked, fixed |
| --- | --- | --- | --- | --- |
| Savings product first (as the task states it) | 5, 3 | 13, 11 | 8 runs: 5, 3 (right) x2; 5, **11** x3; **13**, 3 x3 | 5 runs: 5, 3 x5 |
| Loan product first | 14, 12 | 4, 2 | 6 runs: 14, 12 (right) x1; **4**, 12 x4; 14, **2** x1 | 5 runs: 14, 12 x5 |

Both legs wrong at once was also seen, in later runs on the same database: 10 accounts, for example product 6 in `s1-4-savings-first`, booked 108, 106 where its own are 100, 98.
Every account of every run is in `evidence/prefix/tally.txt` and `evidence/fixed/tally.txt`.

## Does the outcome depend on something the sequence does not control? Yes

On the pre-fix code the job's query returns four rows for each transaction (each of two interest mappings with each of two control mappings), and nothing in its ORDER BY tells them apart. The job uses the accounts of the first.

- **Identical runs differ.** Same dump restored, same requests, same ids, same order of creation, and the same query plan for the mapping table wherever the plan was logged. The result still changed between right, debit wrong and credit wrong.
- **Creation order does not decide it.** Savings first: 22 wrong of 24. Loan first: 12 wrong of 18. Neither order is safe and neither always shows the defect.
- **Order of the mapping rows, apart from the products.** I also made the first product without accounting and switched it to cash accounting after the second existed. Savings product first but mapped last: right, 2 of 2. Loan product first but mapped last: both legs wrong, 2 of 2. This is too few runs to call a rule.
- **The plan matters too.** With few mapping rows MariaDB scanned the table for both joins; with more it used the index on product_id (`evidence/plans.txt`). All ten both-legs-wrong results came after the database held several products or several accounts in one job.
- **Asking the database beforehand does not predict the job.** Before some runs I executed the job's own statement on another connection. In one test 40 executions out of 40 gave one first row, and the job then booked a different pair. Over all pre-fix accounts where I looked beforehand, the first row differed from the accounts then booked for 16 of 33. On the fixed code it was 0 of 12.

With the fix the query returned one row per transaction where I looked, so there is no choice left to the database. That it is always so follows from the added conditions (inferred, as long as a product has one general mapping for each number).

Why tied rows come back in a different order on identical data was not traced. Inferred: the sort leaves ties in an arbitrary order.

### What this means for a guard driver

- A driver that runs this sequence once can pass on the faulty code: 3 of 14 clean runs did. Several runs or several product pairs are needed. One job over six pairs (`many`) showed it on all six, in one try.
- Creating the loan product or its mappings first is not enough by itself.
- A separate query to confirm the row order, as the x14 plan proposes, is not a reliable check of what the job will read.

## What was run

1. Copied `trees/X2/rule-only`. It equals `git archive 2cbca40efe` except that `.github` and `CHANGELOG.md` are missing and `specs` is added. Built `:fineract-provider:bootJar` with Java 21 and Gradle 8.10.2, tests and style checks off.
2. Applied `git show 91f0662998` (`fix-91f0662998.diff`, one file) and built again. The two jars hold 5,542 entries each. They differ only in the classes compiled from `SavingsAccountReadPlatformServiceImpl.java` (`evidence/jar-difference.txt`).
3. Started `mariadb:11.4` with the project's own configuration files, let the server create its schema, and kept a dump. A "clean" run restores that dump and restarts the server.
4. For each pair, over HTTP: 9 GL accounts for the savings product and 9 others for the loan product; both products with cash accounting (`accountingRule` 2); a client; a savings account applied for, approved and activated 8 days back; a deposit of 100,000 the same day. 10% interest, compounded and posted daily. The script stops if the two products get different numbers.
5. `POST /jobs/6?command=executeJob`, then waited for a new, finished entry in the job's history. Status was `success` every time.
6. Read `acc_gl_journal_entry` and `acc_product_mapping` by SQL after the job.

## Evidence

- `evidence/<prefix|fixed>/<run>/http.jsonl`: every request and response.
- `.../sql.txt`: mapping rows, transactions, journal entries, the plan the database logged for the job's statement.
- `.../job-query.sql`: the statement the job sent, from the database's log.
- `.../result.json`: the comparison.
- Good first reads: `prefix/rep1-savings-first`, `prefix/rep2-savings-first` (same steps, right), `prefix/rep3-loan-first`, `fixed/rep1-savings-first`.
- `logs/`: build and server logs.

## Not done, and limits

- PostgreSQL and MySQL were not run. The counts hold for this MariaDB version and small data; they are not a rate to expect elsewhere.
- The job was started through the API, not by its midnight timer. It is the same job; the history marks it `application`.
- Only cash accounting, only a loan product as the second product, no overdraft, no tax, one client per account.
- The first two pre-fix runs (`savings-first`, `loan-first`) and the `s1`, `sf` and `fresh2` runs predate the logging of the actual plan. They hold an EXPLAIN taken around the job instead. In the first two, the one EXPLAIN is from after the job.
- The database's general log was on during every job run, and from `fresh3` on also its slow log for every statement. Right and wrong results occurred both with and without the slow log.
- I deleted the folders of some false starts, and they are not in the counts. One of them did have a result: pre-fix, loan product first, product 2, booked 32, 30, its own accounts (right). The runs after it stopped before the job on duplicate GL codes from my script. A first trial stopped before the job on an API error, and two fixed-code runs stopped because the two products no longer had the same number after a savings-only run.

## Repeat it

`E` is `$E`. Needs Docker, Java 21, Python 3, about 6 GB of disk and ports 18080 and 33306.

```sh
E=$E
$E/endpoint/x2/scripts/all.sh        # everything, from the snapshot to the tallies and the clean-up
```

`all.sh` was put together from the commands run one by one and was not itself run from start to end. After its build and database steps, single runs are:

```sh
cd $E/endpoint/x2/scripts
NO_REPLAY=1 ./fresh.sh prefix mytry-1 savings-first     # empty database, pre-fix jar, one run
NO_REPLAY=1 ./fresh.sh fixed  mytry-1 savings-first     # the same with the fix
./series.sh prefix more loan-first savings-first:3      # further pairs on the running server; ":3" is three deposits
python3 -B sequence.py prefix six savings-first,loan-first,savings-first,loan-first,savings-first,loan-first   # one job over six
python3 -B tally.py prefix .
```

Clean-up done: the server, the container, volume, network and the pulled image are gone, and so are the jars, the source copy and the Gradle cache of this work.
