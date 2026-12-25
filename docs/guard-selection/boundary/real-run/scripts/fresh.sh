#!/bin/bash
# fresh.sh <prefix|fixed> <label> <orders> : empty database, that jar, one run of the sequence
. "$(dirname "$0")/env.sh"
$W/scripts/server.sh stop
if [ -f $W/run/pristine.sql ]; then docker exec -i gbx-mariadb mariadb -uroot -pmysql < $W/run/pristine.sql; fi
# let the database log the plan it used for each statement; set before the server connects, so its pooled connections get it
docker exec gbx-mariadb mariadb -uroot -pmysql -e "set global log_output='TABLE,FILE', slow_query_log_file='gbx-slow.log', general_log_file='gbx-general.log', long_query_time=0, log_slow_min_examined_row_limit=0, log_slow_verbosity='query_plan,explain', slow_query_log=1"
$W/scripts/server.sh start $W/jars/$1.jar $W/logs/server-$1-$2.log || exit 1
python3 -B $W/scripts/sequence.py "$1" "$2" "$3"
