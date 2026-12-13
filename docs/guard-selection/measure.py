#!/usr/bin/env python3
#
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

"""List test declarations and production editing activity at the study revision.

Run from anywhere in the Fineract checkout. Output is TSV on stdout.
"""
import csv
from collections import defaultdict
from pathlib import Path
import re
import subprocess
import sys
import tarfile

REV = "7b90ff0d09034946e5427ff4f3156261138edf37"
START, RECENT, END = "2025-12-12", "2026-09-12", "2026-12-11"
MECHANICAL = re.compile(
    r"spotless|checkstyle|javadoc|error ?prone|licen[cs]e header|"
    r"(?:re)?formatting|whitespace|update non-major|bump dependenc", re.I
)
KEY = re.compile(r"FINERACT[- _]+(\d+)", re.I)
JUNIT = re.compile(r"^\s*@(?:org\.junit\.jupiter\.(?:api|params)\.)?"
                   r"(?:Test|ParameterizedTest|RepeatedTest|TestFactory|TestTemplate)\b", re.M)
SCENARIO = re.compile(r"^\s*(?:Scenario(?: Outline| Template)?|Example):", re.M)
ROOT = Path(subprocess.check_output(["git", "rev-parse", "--show-toplevel"], text=True).strip())


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def observations(body):
    """Count scenarios mentioning selected output checks, at most once each."""
    counts = [0] * 4
    for scenario in SCENARIO.split(body)[1:]:
        steps = [s.strip() for s in scenario.splitlines()]
        grid = any(re.match(r"Then Loan Repayment schedule has \d+ periods, with the following data for periods:", s)
                   for s in steps)
        tx = "Then Loan Transactions tab has the following data:" in steps
        paid = any(s.startswith("Then Loan is closed with zero outstanding balance and") for s in steps)
        journals = any("journal entr" in s.lower() and s.startswith(("Then ", "And ")) for s in steps)
        for i, flag in enumerate((grid, grid and tx, paid, journals)):
            counts[i] += flag
    return counts


def inventory():
    # Use committed files so later experiments and a dirty tree cannot enter the scan.
    prod = set()
    cases = {}
    checks = {}
    with subprocess.Popen(["git", "archive", REV], cwd=ROOT, stdout=subprocess.PIPE) as child:
        with tarfile.open(fileobj=child.stdout, mode="r|") as archive:
            for entry in archive:
                name = entry.name
                if not entry.isfile():
                    continue
                if "/src/main/java/" in name and name.endswith(".java"):
                    prod.add(name)
                if "/src/test/" not in name or not name.endswith((".java", ".feature")):
                    continue
                body = archive.extractfile(entry).read().decode("utf-8", errors="replace")
                if name.endswith(".java"):
                    # Count annotations, not parameter values or calls to test helpers.
                    body = re.sub(r"/\*.*?\*/", "", body, flags=re.S)
                    count = len(JUNIT.findall(body))
                else:
                    count = len(SCENARIO.findall(body))
                    checks[name] = observations(body)
                if count:
                    cases[name] = count
        child.stdout.read()
        if child.wait():
            raise RuntimeError("archive failed")
    return prod, cases, checks


def activity(prod, cases):
    ledger = Path(__file__).resolve().parent / "history" / "cases.md"
    reviewed = set(re.findall(r"^\| \[(\d+)\]", ledger.read_text(), re.M))
    assert len(reviewed) == 62
    touches = defaultdict(list)
    sources = prod | cases.keys()
    log = git("log", "--no-merges", "--no-renames", "--name-only",
              "--format=%x00%H|%cs|%s", REV).decode("utf-8", errors="replace")
    for record in log.split("\0")[1:]:
        title, *paths = record.splitlines()
        sha, date, subject = title.split("|", 2)
        if not START <= date <= END:
            continue
        key = KEY.search(subject)
        group = key[1] if key else sha
        production = {p for p in paths if "/src/main/java/" in p and p.endswith(".java")}
        keep = len(production) <= 25 and not MECHANICAL.search(subject)
        for path in set(paths).intersection(sources):
            touches[path].append((date, group, keep))
    return touches, reviewed


def main():
    prod, cases, checks = inventory()
    touches, reviewed = activity(prod, cases)
    out = csv.writer(sys.stdout, delimiter="\t", lineterminator="\n")
    out.writerow(["kind", "path", "declarations", "commits", "filtered", "groups",
                  "other_groups", "months", "recent_groups", "grid", "grid_and_tx", "paid", "journals"])
    for path in sorted(prod | cases.keys()):
        edits = touches[path]
        kept = [(d, k) for d, k, keep in edits if keep]
        groups = {k for _, k in kept}
        kind = "production" if path in prod else "feature" if path.endswith(".feature") else "junit"
        out.writerow([kind, path, cases.get(path, 0), len(edits), len(kept), len(groups),
                      len(groups - reviewed), len({d[:7] for d, _ in kept}),
                      len({k for d, k in kept if d >= RECENT}), *checks.get(path, [0]*4)])


if __name__ == "__main__":
    main()
