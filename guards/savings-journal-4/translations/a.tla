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
EXTENDS Declaration, Integers

\* Fixture facts the declaration gives, shared by the model and the rule.
\* reconcile: one interest posting of 7, of which 5 repays overdraft when split.
Interest == 7
Repaid(e) == IF e.split THEN 5 ELSE 0

\* A truth value as a count of 0 or 1.
B2N(b) == IF b THEN 1 ELSE 0

\* The model.

\* Each event is an independent completed operation on a fresh cash account fixture,
\* so the code keeps nothing from one event that a later one reads.
Start == "fresh"

\* A closure or an interest update can run on any fresh fixture.
Legal(s, e) == TRUE

After(s, e) == s

\* close: DepositAccountDomainServiceJpa.handleFDAccountPreMatureClosure, paying out in cash, on an
\* account with a booked deposit of 100. postPreMaturityInterest supplies an unflushed interest posting
\* of 7 when e.interest, and handleClosureWithdrawal withdraws account.getAccountBalance(), the whole
\* closing balance, without fee.

\* handleFDAccountPreMatureClosure takes its snapshot before postPreMaturityInterest:
\* it holds the deposit, not the interest posting.
OuterSnapHasInterest == FALSE

\* handleClosureWithdrawal calls saveAndFlush before idsBeforeWithdrawal, so the interest posting has its
\* id there and in the snapshot SavingsAccountDomainServiceJpa.handleWithdrawal takes.
InnerSnapHasInterest(e) == e.interest

\* SavingsAccountDomainServiceJpa.handleWithdrawal, postJournalEntries: books what its snapshot lacks,
\* the new withdrawal, and the interest posting only were it missing there.
InnerBooksPayout == TRUE
InnerBooksInterest(e) == e.interest /\ ~InnerSnapHasInterest(e)

\* handleClosureWithdrawal adds to the outer snapshot the ids missing from idsBeforeWithdrawal, the
\* withdrawal among them; the last postJournalEntries books what the outer snapshot still lacks.
OuterBooksPayout == FALSE
OuterBooksInterest(e) == e.interest /\ ~OuterSnapHasInterest /\ InnerSnapHasInterest(e)

\* CashBasedAccountingProcessorForSavings: the withdrawal neither overdraws nor transfers, so it is one
\* pair debiting savings control and crediting savings reference with the whole balance; the interest
\* posting is SavingsInterestPostingLegs.legsFor(true, 7, 0), one pair of 7 to savings control. The
\* deposit is in both snapshots and is not booked again; no journal row is changed or removed.
CloseEffect(e) ==
  [payout |-> B2N(InnerBooksPayout) + B2N(OuterBooksPayout),
   credit |-> B2N(InnerBooksInterest(e)) + B2N(OuterBooksInterest(e)),
   other  |-> FALSE]

\* reconcile: the interest posting against the opening snapshot of ids and of reversed ids, and now.
\* Stage 0 new, 1 booked unchanged, 2 booked now reversed, 3 already reversed.
InSnapshot(e)         == e.stage # 0
InReversedSnapshot(e) == e.stage = 3
ReversedNow(e)        == e.stage \in {2, 3}

\* SavingsAccount.deriveAccountingBridgeData: skips reversal transactions; passes the posting on when it
\* is reversed and missing from the reversed snapshot, or else when it is missing from the snapshot.
BridgeSelects(e) ==
  IF ReversedNow(e) /\ ~InReversedSnapshot(e) THEN TRUE ELSE ~InSnapshot(e)

\* SavingsSchedularInterestPoster: isNewPosting (no id yet, nonzero amount) or isNewlyReversedInterest
\* (reversed, an interest posting, in the snapshot, not in the reversed snapshot).
JobSelects(e) ==
  \/ ~InSnapshot(e)
  \/ InSnapshot(e) /\ ReversedNow(e) /\ ~InReversedSnapshot(e)

\* One writer runs per update. Both select the posting at the same stages, JobSelects(e) being
\* BridgeSelects(e) at every stage, and book it alike below.
Selected(e) == BridgeSelects(e)

\* SavingsInterestPostingLegs.legsFor(true, 7, overdraftAmount), used by
\* CashBasedAccountingProcessorForSavings and by the JDBC writer: per nonzero portion a pair debiting
\* interest on savings, crediting overdraft control with the overdraft repaid and savings control with
\* the rest.
OverdraftLeg(e)     == Repaid(e) > 0
SavingsLegAmount(e) == Interest - Repaid(e)
SavingsLeg(e)       == SavingsLegAmount(e) > 0

\* A posting that is not reversed is booked from its legs. A reversed one gets the opposite of every
\* unreversed system row stored for it (AccountingProcessorHelperImpl
\* .createJournalEntriesForReversedSavingsTransaction, or the JDBC writer
\* addJournalEntryReversalsForInterest); the rows stored for it are those of its legs, so it gets
\* their mirror pairs. The declaration counts mirror pairs at stages 2 and 3, pairs as booked otherwise.
WritesMirrors(e) == ReversedNow(e)
CountsMirrors(e) == e.stage \in {2, 3}
Counted(e)       == Selected(e) /\ (WritesMirrors(e) = CountsMirrors(e))

\* Rows written that no field counts.
ReconcileOther(e) ==
  /\ Selected(e)
  /\ \/ ~Counted(e)
     \/ SavingsLeg(e) /\ SavingsLegAmount(e) \notin {2, 7}
     \/ OverdraftLeg(e) /\ Repaid(e) # 5

ReconcileEffect(e) ==
  [regular   |-> B2N(Counted(e) /\ SavingsLeg(e) /\ SavingsLegAmount(e) = 7),
   debt      |-> B2N(Counted(e) /\ OverdraftLeg(e) /\ Repaid(e) = 5),
   remainder |-> B2N(Counted(e) /\ SavingsLeg(e) /\ SavingsLegAmount(e) = 2),
   other     |-> ReconcileOther(e)]

\* close: handleFDAccountPreMatureClosure; reconcile: the bridge or the JDBC writer.
Effect(s, e) ==
  IF e.event = "close" THEN CloseEffect(e) ELSE ReconcileEffect(e)

\* The rule: savings-journal-3, clause by clause.

\* savings-journal-3, When: a fee-free early fixed deposit closure paying out a positive balance in cash
\* (close), or a savings interest update (reconcile), completes successfully.
When(e) == e.event = "close" \/ e.event = "reconcile"

\* savings-journal-3, Where: savings use cash accounting, as every fixture does.
While(s, e) == TRUE

\* savings-journal-1, positive interest: one pair per nonzero portion, crediting overdraft control for
\* the amount that repays overdraft and savings control for the remainder, each counted in the field
\* its pair falls in.
NewInterestSet(e) ==
  [regular   |-> B2N(Interest - Repaid(e) = 7),
   debt      |-> B2N(Repaid(e) = 5),
   remainder |-> B2N(Interest - Repaid(e) = 2)]

\* savings-journal-2: relative to the opening snapshot, the opposite of every stored original row for a
\* newly reversed movement, which for the booked interest are the rows of its set, counted as mirror
\* pairs in the same fields; no rows for an unchanged or already reversed movement.
NoRows == [regular |-> 0, debt |-> 0, remainder |-> 0]
DueForBooked(e) == IF e.stage = 2 THEN NewInterestSet(e) ELSE NoRows

\* savings-journal-3 at an interest update: one set for the new movement (stage 0),
\* the rows due for the previously booked one (stages 1, 2 and 3).
DueAtUpdate(e) == IF e.stage = 0 THEN NewInterestSet(e) ELSE DueForBooked(e)

\* savings-journal-3: exactly one set per new payout or positive interest movement, precisely the rows
\* due for each previously booked movement, and no other row, every earlier row kept.
Shall(s, e, f) ==
  IF e.event = "close"
  THEN \* savings-journal-1, payout: one pair for the new cash payout of the positive closing balance.
       /\ f.payout = 1
       \* savings-journal-1, interest: one pair for new interest of 7, all of it to savings control at
       \* a positive balance; none without new interest.
       /\ f.credit = B2N(e.interest)
       \* savings-journal-2: no rows for the booked, unchanged deposit; nothing else, nothing altered.
       /\ ~f.other
  ELSE /\ f.regular = DueAtUpdate(e).regular
       /\ f.debt = DueAtUpdate(e).debt
       /\ f.remainder = DueAtUpdate(e).remainder
       /\ ~f.other
====
