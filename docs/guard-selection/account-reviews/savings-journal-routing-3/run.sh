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

# Runs the named histories in memory, all seven without arguments. The build fetches Lombok and commons-lang3 unless ROUTING_JARS holds them.
set -eu
[ $# -gt 0 ] || set -- d7 d3 s0 s3 reverse used mixed
here=$(cd "$(dirname "$0")" && pwd)
export R=$(cd "$here/../../../.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cd "$work"
export HOME="$work" TMPDIR="$work" XDG_CACHE_HOME="$work"
export H="$R/guards/bindings/savings-journal-routing/harness"
cp "$here/paths" "$here/Trial.java" "$here/Origins.template" .
python3 -B "$here/prepare.py"
javac Build.java
java Build
java -cp "$(cat build/classpath.txt)" Trial "$@"
