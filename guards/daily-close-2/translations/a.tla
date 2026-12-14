---- MODULE a ----
\* Licensed to the Apache Software Foundation (ASF) under one
\* or more contributor license agreements. See the NOTICE file
\* distributed with this work for additional information
\* regarding copyright ownership. The ASF licenses this file
\* to you under the Apache License, Version 2.0 (the
\* "License"); you may not use this file except in compliance
\* with the License. You may obtain a copy of the License at
\*
\* http://www.apache.org/licenses/LICENSE-2.0
\*
\* Unless required by applicable law or agreed to in writing,
\* software distributed under the License is distributed on an
\* "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
\* KIND, either express or implied. See the License for the
\* specific language governing permissions and limitations
\* under the License.
EXTENDS Declaration, Naturals

\* The model's state. Each closeDay is one fresh scheduled run over the same
\* fixture: loans 1, 2 and 3 assigned to the first partition and loan 4 to the
\* second, each eligible, one day behind and processing-locked. Nothing a run
\* changes is read by a later run, so the state stays the same.
Start == [fresh |-> TRUE]

\* binding events.closeDay: a fresh run can be started in any state, whatever
\* its day, failure, skip budget and initialization order.
Legal(s, e) == e.event = "closeDay"

\* Whether loan 2's business work throws and no skip is left to recover it.
\* AbstractCOBItemWriter.write: loan 2's failure is raised as a
\* COBAccountFailedException inside the write of chunk {1,2,3}; the chunk rolls
\* back and scan mode writes each loan alone. With a skip budget of one, loan 2
\* is skipped and loans 1 and 3 each commit their business steps, last closed
\* date and lock release. With a budget of zero, the failure is not skippable
\* and the first partition's step fails, leaving at least loan 3 unworked,
\* behind and locked.
Exhausted(e) == e.fails /\ ~e.skip

\* WorkingCapitalLoanCOBWorkerConfiguration: reader and writer are @StepScope,
\* so each partition has its own queue and business date, and the order in
\* which the two partitions initialize (reverse) changes nothing. The second
\* partition's loan 4 always commits in its own chunk.
\* AbstractWorkingCapitalLoanCOBWorkerItemWriter.setLastRun: the last closed
\* date is the business date resolved from the job context, i.e. e.day.
Effect(s, e) ==
  [completed |-> ~Exhausted(e),
   worked    |-> ~Exhausted(e),
   advanced  |-> ~Exhausted(e),
   unlocked  |-> ~Exhausted(e)]

\* Each run is fresh: the fixture is set up again before the next one.
After(s, e) == s

\* daily-close-1: when a scheduled working-capital loan close runs.
When(e) == e.event = "closeDay"

\* daily-close-1: no further Where or While condition; every assigned eligible
\* healthy loan is covered, including one sharing a chunk with a skipped loan.
While(s, e) == TRUE

\* daily-close-1: when all partitions report successful completion, every
\* healthy assignment shall have its configured work committed for the
\* scheduled date, that date recorded as last closed, and its lock released.
Shall(s, e, f) ==
  f.completed => (f.worked /\ f.advanced /\ f.unlocked)
====
