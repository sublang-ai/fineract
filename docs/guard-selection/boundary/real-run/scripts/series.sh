#!/bin/bash
# series.sh <prefix|fixed> <label> <order>... : one job run for each order, on the server that is running
. "$(dirname "$0")/env.sh"; v=$1; l=$2; shift 2; i=0
for o in "$@"; do i=$((i+1)); python3 -B $W/scripts/sequence.py $v $l-$i-${o/:/x} $o | tail -n +2 | python3 -c 'import json,sys
for l in sys.stdin:
  r=json.loads(l); print(r["order"],"deposits",r["deposits"],"product",r["productNumber"],"debit",r["bookedDebit"],r["debitIs"],"credit",r["bookedCredit"],r["creditIs"],"| savings",list(r["savingsMapped"].values()),"loan",r["loanMapped"] and list(r["loanMapped"].values()),"| first row",r["firstRowBeforeJob(interest,control)"])'; done
