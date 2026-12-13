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

\* Every event is an independent completed operation on a fresh cash account
\* fixture, so the model keeps no state between events.
Start == "fresh"

\* Each declared event can happen on the fresh fixture.
Legal(s, e) == TRUE

After(s, e) == Start

\* savings-journal-1 and savings-journal-2: the posting set the rule requires.
\* A new or newly reversed interest credit of 7 books (or mirrors) one pair per
\* nonzero portion: 5 to overdraft and 2 to savings when split, else one pair of 7.
\* An unchanged or already reversed credit books nothing.
PortionsDue(e) ==
  IF e.stage \in {0, 2}
  THEN IF e.split
       THEN [regular |-> 0, debt |-> 1, remainder |-> 1]
       ELSE [regular |-> 1, debt |-> 0, remainder |-> 0]
  ELSE [regular |-> 0, debt |-> 0, remainder |-> 0]

Effect(s, e) ==
  CASE e.event = "close" ->
         \* DepositAccountDomainServiceJpa.handleFDAccountPreMatureClosure:
         \* handleClosureWithdrawal flushes the account, so the posted interest has
         \* an id in the inner snapshot of SavingsAccountDomainServiceJpa.handleWithdrawal,
         \* which books only the withdrawal (SAVINGS_CONTROL / SAVINGS_REFERENCE).
         \* The withdrawal id is then added to the outer snapshot, so the final
         \* postJournalEntries books only the interest posting
         \* (SavingsInterestPostingLegs.legsFor, one leg with no overdraft).
         [payout |-> 1, credit |-> IF e.interest THEN 1 ELSE 0, other |-> FALSE]
    [] e.event = "reconcile" ->
         \* SavingsAccount.deriveAccountingBridgeData passes the transaction at
         \* stage 0 (new id) and stage 2 (reversed, not in the reversed snapshot);
         \* it skips it at stages 1 and 3. CashBasedAccountingProcessorForSavings
         \* books the legs from legsFor at stage 0, and at stage 2 mirrors every stored
         \* unreversed row (AccountingProcessorHelperImpl.createJournalEntriesForReversedSavingsTransaction).
         [regular |-> PortionsDue(e).regular, debt |-> PortionsDue(e).debt,
          remainder |-> PortionsDue(e).remainder, other |-> FALSE]

\* savings-journal-3: when a fee-free early fixed deposit closure paying out a
\* positive balance in cash, or a savings interest update, completes successfully.
When(e) == e.event \in {"close", "reconcile"}

\* savings-journal-3: where savings use cash accounting; every fixture is cash.
While(s, e) == TRUE

\* savings-journal-3: exactly one complete posting set per new payout or positive
\* interest movement (savings-journal-1), precisely the rows due for each previously
\* booked movement (savings-journal-2), and all earlier rows preserved (other).
Shall(s, e, f) ==
  CASE e.event = "close" ->
         \* savings-journal-1: one payout pair, and one interest pair if interest is new
         /\ f.payout = 1
         /\ f.credit = (IF e.interest THEN 1 ELSE 0)
         /\ ~f.other
    [] e.event = "reconcile" ->
         \* savings-journal-1 (stage 0), savings-journal-2 (stages 1 to 3)
         /\ f.regular = PortionsDue(e).regular
         /\ f.debt = PortionsDue(e).debt
         /\ f.remainder = PortionsDue(e).remainder
         /\ ~f.other
====
