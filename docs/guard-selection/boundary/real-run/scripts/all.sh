#!/bin/bash
# Every step from the snapshot to the results. Put together from the commands that were run one by one; not itself run as one script.
# Needs java 21, docker, python3, curl, about 6 GB of disk, ports 18080 and 33306 free. GRADLE in env.sh is any Gradle 8.10.2.
set -e; . "$(dirname "$0")/env.sh"; T=$W/../../trees/X2/rule-only; F=$HOME/Projects/SubLang/fineract
cp -R $T $W/src; cd $W/src
git init -q .; git -c user.name=x -c user.email=x@example.invalid commit -q --allow-empty -m x --no-gpg-sign   # the build's version plugin wants a repository
B=":fineract-provider:bootJar -x test -x checkstyleMain -x spotlessCheck -x spotbugsMain"; mkdir -p $W/jars $W/run $W/logs
$GRADLE --no-daemon --console=plain $B; cp fineract-provider/build/libs/*.jar $W/jars/prefix.jar
git -C $F show --format= 91f0662998 > $W/fix-91f0662998.diff; patch -p1 < $W/fix-91f0662998.diff
$GRADLE --no-daemon --console=plain $B; cp fineract-provider/build/libs/*.jar $W/jars/fixed.jar
$W/scripts/db.sh
$W/scripts/server.sh start $W/jars/prefix.jar $W/logs/server-prefix.log     # creates the schema
docker exec gbx-mariadb mariadb-dump -uroot -pmysql --databases --add-drop-database --routines fineract_tenants fineract_default > $W/run/pristine.sql
M=savings-first,loan-first,savings-first,loan-first,savings-first,loan-first
for v in prefix fixed; do
  for i in 1 2 3 4 5; do for o in savings-first loan-first; do NO_REPLAY=1 $W/scripts/fresh.sh $v rep$i-$o $o; done; done
  $W/scripts/fresh.sh $v many $M
  $W/scripts/series.sh $v s2 savings-first:3 loan-first:3 savings-first-loan-mapped-first loan-first-savings-mapped-first savings-only
  python3 -B $W/scripts/tally.py $v .
done
$W/scripts/server.sh stop; docker rm -f gbx-mariadb; docker volume rm gbx-dbdata; docker network rm gbx-net
