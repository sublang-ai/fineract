---- MODULE b ----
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
EXTENDS Declaration

\* The model's state. Every closeDay is one fresh scheduled run, set up anew:
\* loans 1, 2 and 3 assigned to the first partition, loan 4 to the second, all
\* eligible, one day behind and processing-locked. The code keeps nothing from
\* one run that a later run depends on, so the state never changes.
Start == [run |-> "fresh"]

\* A fresh run can be started in any state, with any params.
Legal(s, e) ==
  CASE e.event = "closeDay" -> TRUE

\* A healthy loan is one whose load, business work and flush succeed alone.
\* Only loan 2 can fail, and only when e.fails holds.
\*
\* WorkingCapitalLoanCOBWorkerConfiguration#workingCapitalLoanCOBWorkerStep:
\* reader and writer are step-scoped, so each partition reads its own queue
\* (RemainingDataFilter keeps the locked, assigned loans) whichever partition
\* initializes first; e.reverse changes nothing.
\* BusinessDateResolver / AbstractWorkingCapitalLoanCOBWorkerItemWriter#setLastRun:
\* every written loan gets last closed date e.day, the job's scheduled date.
\* AbstractCOBItemWriter#write: work, flush and lock release run in one
\* transaction per chunk.
\*  - No failure: the chunk {1,2,3} and the chunk {4} commit; both partitions
\*    complete with every loan worked, advanced and unlocked.
\*  - Loan 2 fails: COBAccountFailedException in the write. StepRetryPolicyFactory:
\*    no retry; Batch 6 rolls the chunk back and scans it item by item, each in
\*    its own transaction.
\*      - Skip budget of one: loan 2 is skipped, loans 1 and 3 commit alone,
\*        loan 4 commits in the other partition; both partitions complete and
\*        every healthy loan is worked, advanced and unlocked.
\*      - Skip budget of zero: loan 2's failure cannot be skipped, the first
\*        partition fails before loan 3 is written, so loan 3 stays without
\*        work, behind and locked.
Effect(s, e) ==
  CASE e.event = "closeDay" ->
         LET ok == (~e.fails) \/ e.skip
         IN [completed |-> ok, worked |-> ok, advanced |-> ok, unlocked |-> ok]

\* Each run starts fresh; nothing carries over.
After(s, e) ==
  CASE e.event = "closeDay" -> s

\* daily-close-1: a scheduled working-capital loan close.
When(e) == e.event = "closeDay"

\* daily-close-1 has no Where or While clause.
While(s, e) == TRUE

\* daily-close-1: when all partitions report successful completion, every
\* assigned eligible healthy loan shall have committed work for the scheduled
\* date, that date as last closed, and its processing lock released.
Shall(s, e, f) ==
  f.completed => (f.worked /\ f.advanced /\ f.unlocked)
====
