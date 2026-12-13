---- MODULE c ----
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
EXTENDS Declaration, Naturals, FiniteSets

\* Each closeDay is one fresh scheduled run over the same fixture: loans
\* 1, 2, 3 and 4 eligible, assigned, one day behind and processing-locked
\* (binding: closeDay). No run leaves anything a later run depends on, so
\* the model keeps a single state.
Start == [fixture |-> "fresh"]

\* binding closeDay: a fresh run can be started on any declared day, with
\* or without the failing loan, with or without a skip, in either order.
Legal(s, e) ==
  CASE e.event = "closeDay" -> TRUE
    [] OTHER -> FALSE

\* WorkingCapitalLoanCOBWorkerConfiguration: reader and writer are
\* step-scoped, so each partition keeps its own queue, execution context and
\* business date, whichever partition initializes first (e.reverse).
\* AbstractCOBItemWriter.write: loan 2 throws COBAccountFailedException in
\* its business steps; Batch rolls the chunk {1,2,3} back and scans it, each
\* loan in a transaction of its own. With a skip budget of one, loan 2 is
\* skipped, loans 1 and 3 commit their steps, last closed date and lock
\* release, and the step completes. With a budget of zero the skip limit is
\* exceeded at loan 2, the step fails, and loan 3 is never written again.
\* StepRetryPolicyFactory.noRetryPolicy: no retry hides the failure.
RunCompletes(e) == ~(e.fails /\ ~e.skip)

\* The single-loan partition (loan 4) and every healthy loan scanned before
\* the failure close normally; the healthy loans as a whole are closed only
\* where the step completes.
AllHealthyClosed(e) == RunCompletes(e)

After(s, e) ==
  CASE e.event = "closeDay" -> Start
    [] OTHER -> s

\* AbstractCOBItemWriter.write and AbstractWorkingCapitalLoanCOBWorkerItemWriter.setLastRun:
\* the work, the last closed date (the job's business date, e.day) and the
\* release of the lock commit together, in one transaction per loan.
Effect(s, e) ==
  CASE e.event = "closeDay" ->
         [completed |-> RunCompletes(e),
          worked    |-> AllHealthyClosed(e),
          advanced  |-> AllHealthyClosed(e),
          unlocked  |-> AllHealthyClosed(e)]
    [] OTHER -> <<>>

\* daily-close-1: a scheduled working-capital loan close.
When(e) == e.event = "closeDay"

\* daily-close-1 has no Where or While clause; the fixture of every run is
\* the one the binding describes.
While(s, e) == TRUE

\* daily-close-1: when all partitions report successful completion, every
\* assigned eligible healthy loan (loan 2 excluded where it fails) shall have
\* its configured work committed for the scheduled date, that date recorded
\* as last closed, and its processing lock released.
Shall(s, e, f) ==
  f.completed => (f.worked /\ f.advanced /\ f.unlocked)
====
