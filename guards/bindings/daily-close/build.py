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

"""Compile the copied production class bodies with local boundary adapters."""
from concurrent.futures import ThreadPoolExecutor
from hashlib import sha256
from pathlib import Path
from tempfile import TemporaryDirectory
import os
import re
import subprocess

base = Path(__file__).parent
out = Path("worker-build")
out.mkdir(exist_ok=True)
repository = Path(os.environ.get("COB_JARS", Path.home()/".m2/repository"))
cache = Path(os.environ.get("XDG_CACHE_HOME") or Path.home()/".cache") / "fineract-guards/maven"

def library(line):
    digest, artifact = line.split()
    local = repository / artifact
    dest = out / Path(artifact).name
    cached = cache / (digest + "-" + dest.name)
    source = local if local.is_file() else cached
    download = not source.is_file()
    if not download:
        data = source.read_bytes()
    else:
        data = subprocess.check_output(["curl", "-fsSL", "--retry", "2", "--max-time", "60",
            "https://repo.maven.apache.org/maven2/" + artifact])
    if sha256(data).hexdigest() != digest:
        raise ValueError("Bad digest for " + artifact)
    # Publish only verified bytes, atomically across concurrent verifier copies.
    if download:
        cache.mkdir(parents=True, exist_ok=True)
        with TemporaryDirectory(dir=cache) as staging:
            pending = Path(staging) / dest.name
            pending.write_bytes(data)
            pending.replace(cached)
    dest.write_bytes(data)
    return dest

with ThreadPoolExecutor(6) as pool:
    jars = list(pool.map(library, (line for line in (base/"libraries.sha256").read_text().splitlines() if line and not line.startswith("#"))))

# Only retarget package/import lines. Spring still processes the original
# @Configuration, @Bean and @StepScope annotations. Lombok generates constructors.
sources = []
for path in Path(".").glob("fineract-*/src/main/java/**/*.java"):
    src = path.read_text()
    src = re.sub(r"^package .*?;", "package worker;", src, flags=re.M)
    src = re.sub(r"^import (org.apache.fineract|org.springframework.(data.jpa|batch.integration|messaging))\..*?;$", "", src, flags=re.M)
    src = re.sub(r"^import static org.apache.fineract\..*\.([A-Za-z0-9_]+\.[A-Za-z0-9_]+);$", r"import static worker.\1;", src, flags=re.M)
    dest = out/path.name
    dest.write_text(src)
    sources.append(dest)
lombok = next(j for j in jars if j.name.startswith("lombok-"))
subprocess.run(["javac", "-cp", str(out/"*"), "-processorpath", lombok, "-d", out,
                base/"Run.java", *sources], check=True)
