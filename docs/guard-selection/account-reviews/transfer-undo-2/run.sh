#!/bin/sh
# Licensed to the Apache Software Foundation (ASF) under one
# or more contributor license agreements. See the NOTICE file
# distributed with this work for additional information
# regarding copyright ownership. The ASF licenses this file
# to you under the Apache License, Version 2.0 (the
# "License"); you may not use this file except in compliance
# with the License. You may obtain a copy of the License at
#
# http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing,
# software distributed under the License is distributed on an
# "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
# KIND, either express or implied. See the License for the
# specific language governing permissions and limitations
# under the License.

# Runs the production transfer undo in memory: ./run.sh [<history> <first|second>], both kept histories without arguments.
# Jars come from Maven Central, or from TRANSFER_JARS, a folder laid out as a Maven repository. Digests are always checked.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
repo=$(cd "$here/../../../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir "$work/lib" "$work/list" "$work/classes"

while read -r digest jar; do
  case $digest in '#'*|'') continue;; esac
  file="$work/lib/${jar##*/}"
  if [ -n "${TRANSFER_JARS:-}" ]; then cp "$TRANSFER_JARS/$jar" "$file"
  else curl -fsSL --retry 2 --max-time 120 -o "$file" "https://repo.maven.apache.org/maven2/$jar"; fi
  python3 -c 'import hashlib,sys; sys.exit(hashlib.sha256(open(sys.argv[1],"rb").read()).hexdigest() != sys.argv[2])' "$file" "$digest" ||
    { echo "digest differs for $jar" >&2; exit 1; }
done < "$here/libraries.sha256"

cd "$repo"
provider=fineract-provider/src/main/java/org/apache/fineract/portfolio
savings=fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service
transfer=fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service
sources="$here/stubs:$(printf '%s:' fineract-*/src/main/java)"

# Lombok needs every source named, so a first pass lists what these six production classes reach. Its errors are expected.
javac -proc:none -verbose -nowarn -d "$work/list" -cp "$work/lib/*" -sourcepath "$sources" \
  $provider/account/service/AccountTransfersWritePlatformServiceImpl.java \
  $provider/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java \
  $provider/savings/domain/SavingsAccountDomainServiceJpa.java \
  $transfer/SavingsAccountTransfersServiceImpl.java \
  $savings/SavingsAccountPostInterestServiceImpl.java \
  $savings/SavingsAccountInterestCalculationServiceImpl.java 2>&1 |
  sed -n 's/^\[parsing started [A-Za-z]*\[\(.*\.java\)\]\]$/"\1"/p' | tr : / > "$work/reached"
# Lombok also writes references to two of the stand-in annotations, which the first pass cannot see.
find "$here/stubs" -name '*.java' | sed 's/.*/"&"/' | sort -u - "$work/reached" > "$work/sources"

# Second pass: the production sources as they stand, and the driver.
javac -nowarn -parameters -encoding UTF-8 -cp "$work/lib/*" -processorpath "$(echo "$work"/lib/lombok-*.jar)" \
  -d "$work/classes" "@$work/sources" "$here/Undo.java" > "$work/javac.log" 2>&1 || { cat "$work/javac.log" >&2; exit 1; }

run() { echo "== $1, undo the $2 transfer"; java -cp "$work/classes:$work/lib/*" Undo "$1" "$2"; }
if [ $# -eq 2 ]; then run "$1" "$2"; else run overdraft-source first; run overdraft-destination first; fi
