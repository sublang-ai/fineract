#!/bin/bash
# starts the throwaway MariaDB with the settings of the project's docker-compose.yml
set -e
. "$(dirname "$0")/env.sh"
docker network create gbx-net >/dev/null 2>&1 || true
docker volume create gbx-dbdata >/dev/null
docker run -d --name gbx-mariadb --network gbx-net -p 127.0.0.1:33306:3306 \
  -e MARIADB_ROOT_PASSWORD=mysql \
  -v gbx-dbdata:/var/lib/mysql \
  -v $W/src/config/docker/mysql/conf.d/server_collation.cnf:/etc/mysql/conf.d/server_collation.cnf:ro \
  -v $W/src/config/docker/mysql/docker-entrypoint-initdb.d:/docker-entrypoint-initdb.d:ro \
  mariadb:11.4
for i in $(seq 60); do docker exec gbx-mariadb healthcheck.sh --su-mysql --connect --innodb_initialized 2>/dev/null && break; sleep 2; done
docker exec gbx-mariadb mariadb -uroot -pmysql -e 'select version(); show databases'
