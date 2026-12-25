#!/bin/zsh
# By hand: from the folder where Build.java and Counts.java were compiled. $1: MariaDB driver jar.
PW=$(openssl rand -hex 12); CP=".:interest-libraries/*:$1"
docker run -d --name interest4-mariadb -e MARIADB_ROOT_PASSWORD=$PW -e MARIADB_DATABASE=interest -p 127.0.0.1:33399:3306 mariadb:11.4 >/dev/null
for i in $(seq 60); do docker logs interest4-mariadb 2>&1 | grep -q "port: 3306" && break; sleep 1; done; sleep 2
OPTS="cachePrepStmts=true&prepStmtCacheSize=250&prepStmtCacheSqlLimit=2048&useServerPrepStmts=true&useLocalSessionState=true&rewriteBatchedStatements=true&cacheResultSetMetadata=true&cacheServerConfiguration=true&elideSetAutoCommits=true&maintainTimeStats=false"
args() { A=(-Dinterest.jdbc="jdbc:mariadb://127.0.0.1:33399/interest?$1" -Dinterest.user=root -Dinterest.password=$PW) }
echo "# $(date)"
echo "# The first set of connection properties is the one the project delivers. The others are not."
for u in "$OPTS" "useServerPrepStmts=false&rewriteBatchedStatements=true" "useServerPrepStmts=true&rewriteBatchedStatements=true&useBulkStmts=true"; do
 args "$u"; echo; echo "## $u"; java $A -cp "$CP" Counts 2>&1 | cut -c1-400
done
args "$OPTS"; F=" false false false\n"
for q in "jobRead postByHand jobStore" "jobRead jobStore jobRead postByHand jobStore" "manual jobRead postByHand jobStore" "manual jobRead jobStore" "postByHand jobRead jobStore"; do
 echo; echo "## $q"; for e in ${=q}; do printf "$e$F"; done | java $A -cp "$CP" Driver 2>&1 | cut -c1-400
done
docker rm -f interest4-mariadb >/dev/null
