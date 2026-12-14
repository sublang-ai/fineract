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
EXTENDS Declaration

\* rescheduleNextInstallments is independent for each input loan.
Start == <<>>
Legal(s, e) == e.event = "rebuild"
After(s, e) == Start

\* DefaultScheduledDateGenerator.generateNextRepaymentDate and getRepaymentPeriodDate.
\* In chronological order, -3 is Nov 29, -2 and -1 are the advances,
\* 0 is Dec 4 and 1 through 6 are the declared contractual date codes.
NextDue(last, initial) ==
  IF initial THEN 2
  ELSE CASE last = -3 -> 1
         [] last = 2 -> 3
         [] last = 3 -> 5
         [] last = 4 -> 6
         [] OTHER -> 0

\* AbstractCumulativeLoanScheduleGenerator.rescheduleNextInstallments,
\* retained loop. On working days lastInstallmentDate and actualRepaymentDate
\* coincide. The February variation cannot be reached before the cutoff.
Replay(last, initial, row, cutoffDate) ==
  LET candidate == NextDue(last, initial)
  IN IF row > last /\ candidate < cutoffDate THEN candidate ELSE last

\* fetchRetainedInstallments keeps a positive-interest prefix. Both possible
\* advances precede every cutoff. Only January can survive among contractual rows.
Prefix(e) ==
  LET cutoffDate == <<0, 2, 3>>[e.cutoff + 1]
      kept == {i \in 1..3 : <<2, 3, 5>>[i] < cutoffDate}
      a1 == Replay(-3, TRUE, -2, cutoffDate)
      \* rescheduleNextInstallments clears isFirstRepayment even on rollback.
      a2 == IF e.advances = 2 THEN Replay(a1, FALSE, -1, cutoffDate) ELSE a1
      \* rescheduleNextInstallments passes actualRepaymentDate to partial generation.
      last == IF 1 \in kept THEN Replay(a2, FALSE, 2, cutoffDate) ELSE a2
  IN [ids |-> kept, actual |-> last]

\* LoanTermVariationsDataWrapper.hasDueDateVariation and nextDueDateVariation
\* consume the one due change separately from ordinary variations.
GenerateRow(last, initial, pending) ==
  LET due == NextDue(last, initial)
      consumed == pending # 0 /\ due >= 3
      matched == consumed /\ due = 3
      \* applyLoanTermVariations changes the schedule on an exact match.
      shown == IF matched THEN 4 ELSE due
      \* applyLoanTermVariations resets the chain only for a recurring move.
      actual == IF matched /\ pending = 2 THEN shown ELSE due
      \* nextDueDateVariation advances the iterator.
      remaining == IF consumed THEN 0 ELSE pending
      \* applyLoanTermVariations marks an exact match processed.
      marks == IF matched THEN 1 ELSE 0
  IN [date |-> shown, actual |-> actual, pending |-> remaining, marks |-> marks]

\* AbstractCumulativeLoanScheduleGenerator.generate recomputes isFirstRepayment
\* from the saved actual date. Principal remains for each unretained slot.
Effect(s, e) ==
  LET p == Prefix(e)
      \* rescheduleNextInstallments preserves original rows by identity.
      jan == IF 1 \in p.ids
             THEN [date |-> 2, actual |-> p.actual, pending |-> e.change, marks |-> 0]
             ELSE GenerateRow(p.actual, 2 > p.actual, e.change)
      feb == GenerateRow(jan.actual, FALSE, jan.pending)
      mar == GenerateRow(feb.actual, FALSE, feb.pending)
  IN [retained |-> e.advances + Cardinality(p.ids), originals |-> p.ids,
      first |-> jan.date, second |-> feb.date, third |-> mar.date,
      applications |-> jan.marks + feb.marks + mar.marks]

\* loan-dates-1 and loan-dates-2. Every rebuild follows at least one advance.
When(e) == e.event = "rebuild" /\ e.advances > 0

\* loan-dates-1. Monthly cumulative terms, explicit first due date, positive
\* interest and no holiday or term-length adjustment hold by declaration.
While(s, e) == TRUE

\* loan-dates-1. Retain exactly the rows strictly before the cutoff.
Shall(s, e, f) ==
  /\ f.originals = (IF e.cutoff = 2 THEN {1} ELSE {})
  /\ f.retained = e.advances + Cardinality(f.originals)
  \* loan-dates-1. Advances take no contractual slot, including at equality.
  /\ f.first = 2
  \* loan-dates-1. Apply a supplied move once to February alone unless recurring.
  /\ f.applications = (IF e.change = 0 THEN 0 ELSE 1)
  /\ f.second = (IF e.change = 0 THEN 3 ELSE 4)
  \* loan-dates-1. Only a recurring move carries forward to March.
  /\ f.third = (IF e.change = 2 THEN 6 ELSE 5)
====
