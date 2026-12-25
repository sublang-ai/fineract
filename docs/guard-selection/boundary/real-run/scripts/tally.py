#!/usr/bin/env python3
"""tally.py <variant> <label-regex> : one line per run and totals, from the result.json files"""
import json, os, re, sys, glob, collections
W = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); v, rx = sys.argv[1:3]; tot = collections.Counter()
fs = [f for f in glob.glob(f"{W}/evidence/{v}/*/result.json") if re.search(rx, f.split("/")[-2])]
for f in sorted(fs, key=os.path.getmtime):
    for r in json.load(open(f))["results"]:
        s, l = list(r["savingsMapped"].values()), r["loanMapped"] and list(r["loanMapped"].values())
        k = "right" if r["debitIs"] == r["creditIs"] == "savings" else f"wrong: debit {r['debitIs']}, credit {r['creditIs']}"
        tot[r["order"], k] += 1
        print(f"{f.split('/')[-2]:28} no.{r['productNumber']:<3} dep {r['deposits'] if 'deposits' in r else 1} posts {r['interestPostings']} debit {r['bookedDebit']} credit {r['bookedCredit']} | savings interest,control {s} | loan interest,portfolio {l} | {k}")
print(); [print(f"{n:3}  {k[0]:34} {k[1]}") for k, n in sorted(tot.items())]
