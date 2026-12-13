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
EXTENDS Declaration, Naturals

\* Each event is an independent completed operation on a fresh cash account
\* fixture (binding declaration), so the model keeps no state between events.
Start == "fresh"

\* Every closure and every reconcile can happen on a fresh fixture.
Legal(s, e) == TRUE

\* Whether a reconcile at this stage must book rows for the interest movement:
\* stage 0 is a new movement and stage 2 a newly reversed booked movement.
\* Stage 1 is booked and unchanged. Stage 3 was already reversed.
RowsDue(e) == e.stage = 0 \/ e.stage = 2

Effect(s, e) ==
  CASE e.event = "close" ->
         \* DepositAccountDomainServiceJpa.handleFDAccountPreMatureClosure:
         \* the outer snapshot is taken before postPreMaturityInterest adds the
         \* interest credit. handleClosureWithdrawal flushes the account, so the
         \* credit gets an id, and only then takes the inner snapshot. The inner
         \* SavingsAccountDomainServiceJpa.handleWithdrawal therefore books only
         \* the withdrawal: debit SAVINGS_CONTROL, credit SAVINGS_REFERENCE.
         \* The withdrawal id is added to the outer set, so the outer
         \* postJournalEntries books only the interest credit: one leg of 7 to
         \* savings control, as there is no overdraft (SavingsInterestPostingLegs).
         [payout |-> 1,
          credit |-> IF e.interest THEN 1 ELSE 0,
          other  |-> FALSE]
    [] OTHER ->
         \* SavingsAccount.deriveAccountingBridgeData and
         \* CashBasedAccountingProcessorForSavings:
         \* - stage 0: a new interest posting goes through
         \*   SavingsInterestPostingLegs.legsFor(true, 7, overdraft). That gives
         \*   5 to OVERDRAFT_PORTFOLIO_CONTROL and 2 to SAVINGS_CONTROL when
         \*   split, or one leg of 7 to SAVINGS_CONTROL when not.
         \* - stage 1: the id is in the opening snapshot and the movement is not
         \*   reversed, so it is skipped.
         \* - stage 2: the movement is reversed and not in the reversed
         \*   snapshot, so createJournalEntriesForReversedSavingsTransaction
         \*   books the opposite of every stored row.
         \* - stage 3: the movement is in both snapshots, so it is skipped.
         [regular   |-> IF RowsDue(e) /\ ~e.split THEN 1 ELSE 0,
          debt      |-> IF RowsDue(e) /\ e.split THEN 1 ELSE 0,
          remainder |-> IF RowsDue(e) /\ e.split THEN 1 ELSE 0,
          other     |-> FALSE]

After(s, e) == Start

\* savings-journal-3, When: a fee-free early fixed deposit closure that pays
\* out a positive balance in cash, or a savings interest update, completes
\* successfully.
When(e) == e.event = "close" \/ e.event = "reconcile"

\* savings-journal-3, Where: the savings use cash accounting. Every fixture is
\* a cash account.
While(s, e) == TRUE

Shall(s, e, f) ==
  CASE e.event = "close" ->
         \* savings-journal-3 with savings-journal-1: exactly one payout pair
         \* (debit savings control, credit savings reference), and exactly one
         \* pair for the positive interest when there is new interest.
         /\ f.payout = 1
         /\ f.credit = (IF e.interest THEN 1 ELSE 0)
         \* savings-journal-3: no other rows; every earlier row is kept.
         /\ ~f.other
    [] OTHER ->
         \* savings-journal-1 (stage 0): one pair for each nonzero portion.
         \* That is 5 to overdraft control and 2 to savings control when the
         \* interest repays overdraft, or one pair of 7 to savings control.
         \* savings-journal-2 (stage 2): the opposite of every stored row, the
         \* same portions mirrored.
         \* savings-journal-2 (stages 1 and 3): no rows.
         /\ f.regular   = (IF RowsDue(e) /\ ~e.split THEN 1 ELSE 0)
         /\ f.debt      = (IF RowsDue(e) /\ e.split THEN 1 ELSE 0)
         /\ f.remainder = (IF RowsDue(e) /\ e.split THEN 1 ELSE 0)
         \* savings-journal-3: no other rows; every earlier row is kept.
         /\ ~f.other
====
