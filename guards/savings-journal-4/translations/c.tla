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
EXTENDS Declaration, Naturals

\* Every event runs on a fresh cash account fixture, so the model keeps
\* no state between events.
Start == "fresh"

\* Both operations can always be run on a fresh fixture.
Legal(s, e) == TRUE

\* Each event leaves the next one a fresh fixture again.
After(s, e) == Start

\* The rows each portion of a positive interest credit of 7 needs, from
\* SavingsInterestPostingLegs.legsFor(true, 7, overdraft): with split, one
\* leg of 5 to overdraft control and one of 2 to savings control;
\* without split, one leg of 7 to savings control.
LegCounts(split) ==
  IF split
  THEN [regular |-> 0, debt |-> 1, remainder |-> 1]
  ELSE [regular |-> 1, debt |-> 0, remainder |-> 0]

NoRows == [regular |-> 0, debt |-> 0, remainder |-> 0]

Effect(s, e) ==
  CASE e.event = "close" ->
         \* DepositAccountDomainServiceJpa.handleFDAccountPreMatureClosure:
         \* handleClosureWithdrawal flushes the account first, so the new
         \* interest credit has an id. The inner
         \* SavingsAccountDomainServiceJpa.handleWithdrawal then treats that
         \* credit as existing and books only the withdrawal pair (savings
         \* control to savings reference). The withdrawal's id goes into
         \* the outer snapshot. The outer postJournalEntries then books
         \* only the interest credit, which is missing from the opening
         \* snapshot.
         [payout |-> 1,
          credit |-> IF e.interest THEN 1 ELSE 0,
          other  |-> FALSE]
    [] e.event = "reconcile" ->
         \* SavingsAccount.deriveAccountingBridgeData and
         \* CashBasedAccountingProcessorForSavings.
         IF e.stage = 0
         \* new: the interest posting branch books legsFor(...)
         THEN [regular   |-> LegCounts(e.split).regular,
               debt      |-> LegCounts(e.split).debt,
               remainder |-> LegCounts(e.split).remainder,
               other     |-> FALSE]
         ELSE IF e.stage = 2
         \* newly reversed: createJournalEntriesForReversedSavingsTransaction
         \* mirrors every stored unreversed row of the transaction
         THEN [regular   |-> LegCounts(e.split).regular,
               debt      |-> LegCounts(e.split).debt,
               remainder |-> LegCounts(e.split).remainder,
               other     |-> FALSE]
         \* stages 1 and 3: the id is in the opening snapshot (for stage 3,
         \* also among the reversed ids), so the transaction is not sent
         ELSE [regular |-> 0, debt |-> 0, remainder |-> 0, other |-> FALSE]

\* savings-journal-3: when a fee-free early fixed deposit closure paying
\* out in cash, or a savings interest update, completes successfully
When(e) == e.event \in {"close", "reconcile"}

\* savings-journal-3: where savings use cash accounting. Every fixture is
\* a cash account.
While(s, e) == TRUE

\* savings-journal-2: rows due for a previously booked movement
Due(e) ==
  IF e.stage = 0 THEN LegCounts(e.split)          \* savings-journal-1, new positive interest
  ELSE IF e.stage = 2 THEN LegCounts(e.split)     \* opposite of every stored original row
  ELSE NoRows                                     \* unchanged or already reversed

Shall(s, e, f) ==
  CASE e.event = "close" ->
         \* savings-journal-3 with savings-journal-1: exactly one payout pair,
         \* one interest pair per new positive credit, and earlier rows kept
         /\ f.payout = 1
         /\ f.credit = (IF e.interest THEN 1 ELSE 0)
         /\ ~f.other
    [] e.event = "reconcile" ->
         \* savings-journal-3 with savings-journal-1 and savings-journal-2
         /\ f.regular = Due(e).regular
         /\ f.debt = Due(e).debt
         /\ f.remainder = Due(e).remainder
         /\ ~f.other
    [] OTHER -> TRUE
====
