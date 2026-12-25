#!/bin/bash
# plans.sh <variant> <run>... : how the database reads the mapping table in each EXPLAIN of a run, and the first rows returned
. "$(dirname "$0")/env.sh"; v=$1; shift
for d in "$@"; do awk -v d=$d -F'|' '/^-- EXPLAIN/{n++} /PRIMARY +\| (apm|apm1|sa|tr) /{for(i=1;i<=NF;i++)gsub(/^ +| +$/,"",$i); print d" ["(n==1?"before job":"after job")"] "$4" type="$5" key="$7" rows="$10" "$11} /^-- rows of the job/{p=1;next} /^-- EXPLAIN/{p=0} p&&k++<4{print d" row: "$0}' $W/evidence/$v/$d/sql.txt; done
