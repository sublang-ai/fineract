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

\* rescheduleNextInstallments starts each independent rebuild with fresh parameters.
Start == <<>>
Legal(s, e) == e.event = "rebuild"
After(s, e) == Start

\* fetchRetainedInstallments stops at equality. Every earlier row has interest.
\* Internal dates use the declared slot codes, with -1 for November 29
\* and 0 for December 4. Both advance rows precede every cutoff.
Boundary(e) == <<0, 2, 3>>[e.cutoff + 1]
Kept(e) == {i \in 1..3 : <<2, 3, 5>>[i] < Boundary(e)}

\* DefaultScheduledDateGenerator.generateNextRepaymentDate, monthly branch.
\* November 29 advances to December 29 when the explicit first date is off.
NextMonth(d) ==
  CASE d = -1 -> 1
    [] d = 2 -> 3
    [] d = 3 -> 5
    [] d = 4 -> 6
    [] OTHER -> 0

\* rescheduleNextInstallments restores lastInstallmentDate at or beyond cutoff.
\* The first advance probes January 3. A second probes from November only
\* when January was rolled back. Otherwise the advance precedes January.
Replay(e) ==
  LET initial == IF 2 < Boundary(e) THEN 2 ELSE -1
      following == NextMonth(initial)
  IN IF e.advances = 2 /\ initial = -1 /\ following < Boundary(e)
     THEN following
     ELSE initial

\* generate recomputes isFirstRepayment from actualRepaymentDate.
\* A retained January row equals the replay date and needs no further step.
\* The remaining principal covers all remaining contractual periods.
Effect(s, e) ==
  LET anchor == Replay(e)
      january == IF 1 \in Kept(e) THEN 2
                 ELSE IF 2 > anchor THEN 2 ELSE NextMonth(anchor)
      february == NextMonth(january)
      \* LoanTermVariationsDataWrapper.hasNext only peeks until February.
      \* applyLoanTermVariations consumes the matching change and marks it.
      applied == e.change # 0 /\ february = 3
      due == IF applied THEN 4 ELSE february
      \* applyLoanTermVariations resets actualRepaymentDate only for recurrence.
      base == IF applied /\ e.change = 2 THEN due ELSE february
  IN [retained |-> e.advances + Cardinality(Kept(e)),
      originals |-> Kept(e),
      first |-> january,
      second |-> due,
      third |-> NextMonth(base),
      applications |-> IF applied THEN 1 ELSE 0]

\* loan-dates-1 and loan-dates-2. Every declared rebuild meets the conditions.
When(e) == e.event = "rebuild"
While(s, e) == TRUE

\* loan-dates-1. Retain the entire strict prefix, including advances.
\* January is the only contractual row that can precede a declared cutoff.
Shall(s, e, f) ==
  /\ f.originals = (IF e.cutoff = 2 THEN {1} ELSE {})
  /\ f.retained = e.advances + (IF e.cutoff = 2 THEN 1 ELSE 0)
  \* loan-dates-1. All three contractual slots remain in order.
  /\ f.first = 2
  \* loan-dates-1. Only a recurring February change also moves March.
  /\ f.second = (IF e.change = 0 THEN 3 ELSE 4)
  /\ f.third = (IF e.change = 2 THEN 6 ELSE 5)
  \* loan-dates-1. A recurring change still has just one application.
  /\ f.applications = (IF e.change = 0 THEN 0 ELSE 1)
====
