#!/bin/bash
# server.sh start <jar> <logfile> | stop
. "$(dirname "$0")/env.sh"
PIDF=$W/logs/server.pid
case $1 in
start)
  mkdir -p $W/run && cd $W/run
  export FINERACT_SERVER_SSL_ENABLED=false FINERACT_SERVER_PORT=18080
  export FINERACT_HIKARI_JDBC_URL=jdbc:mariadb://127.0.0.1:33306/fineract_tenants FINERACT_HIKARI_USERNAME=root FINERACT_HIKARI_PASSWORD=mysql
  export FINERACT_DEFAULT_TENANTDB_HOSTNAME=127.0.0.1 FINERACT_DEFAULT_TENANTDB_PORT=33306 FINERACT_DEFAULT_TENANTDB_UID=root FINERACT_DEFAULT_TENANTDB_PWD=mysql
  nohup java -Xmx1500m -Duser.home=$W/run -Duser.timezone=UTC -Dfile.encoding=UTF-8 \
    --add-exports=java.naming/com.sun.jndi.ldap=ALL-UNNAMED --add-opens=java.base/java.lang=ALL-UNNAMED --add-opens=java.base/java.lang.invoke=ALL-UNNAMED \
    --add-opens=java.base/java.io=ALL-UNNAMED --add-opens=java.base/java.security=ALL-UNNAMED --add-opens=java.base/java.util=ALL-UNNAMED \
    --add-opens=java.management/javax.management=ALL-UNNAMED --add-opens=java.naming/javax.naming=ALL-UNNAMED \
    -jar "$2" > "$3" 2>&1 < /dev/null &
  echo $! > $PIDF
  for i in $(seq 300); do
    curl -s http://127.0.0.1:18080/fineract-provider/actuator/health 2>/dev/null | grep -q '"UP"' && { echo "up after ${i}x2s"; exit 0; }
    kill -0 $(cat $PIDF) 2>/dev/null || { echo "server died"; tail -40 "$3"; exit 1; }
    sleep 2
  done; echo timeout; exit 1;;
stop)
  P=$(cat $PIDF); kill $P; for i in $(seq 60); do kill -0 $P 2>/dev/null || break; sleep 1; done; kill -9 $P 2>/dev/null; echo stopped;;
esac
