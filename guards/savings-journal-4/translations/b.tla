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

\* ===== The model: what the code does at each event =====

\* Each event is an independent operation on a fresh cash account fixture.
\* No later event depends on anything an earlier one leaves behind.
Start == [fixture |-> "fresh"]
Legal(s, e) == TRUE
After(s, e) == s

\* The declared counts saturate at two.
Sat(n) == IF n > 2 THEN 2 ELSE n

\* close: DepositAccountDomainServiceJpa.handleFDAccountPreMatureClosure,
\* paying out in cash (not TRANSFER_TO_SAVINGS) on a balance of 100.
\* The account then holds three transactions: the deposit, the unflushed
\* interest credit of 7 from postPreMaturityInterest (only when interest is
\* TRUE), and the withdrawal of the whole balance.
CloseTxns(e) ==
  {"deposit", "withdrawal"} \cup (IF e.interest THEN {"interest"} ELSE {})
\* updateExistingTransactionsDetails, called before interest is posted.
OuterOpening == {"deposit"}
\* handleClosureWithdrawal: saveAndFlush gives the interest credit its id
\* before idsBeforeWithdrawal is taken.
IdsBeforeWithdrawal(e) ==
  {"deposit"} \cup (IF e.interest THEN {"interest"} ELSE {})
\* SavingsAccountDomainServiceJpa.handleWithdrawal takes the same snapshot.
\* Its postJournalEntries books every transaction not in that snapshot.
InnerBooked(e) == CloseTxns(e) \ IdsBeforeWithdrawal(e)
\* handleClosureWithdrawal adds the ids created during the withdrawal to the
\* outer snapshot. The closing postJournalEntries then books every
\* transaction not in the outer snapshot.
OuterExisting(e) == OuterOpening \cup (CloseTxns(e) \ IdsBeforeWithdrawal(e))
OuterBooked(e) == CloseTxns(e) \ OuterExisting(e)
\* How many times the two writers together book a transaction.
\* Booking the withdrawal adds one payout pair (CashBasedAccountingProcessorForSavings,
\* plain withdrawal: debit savings control, credit savings reference).
\* Booking the interest adds one regular pair (legsFor, no overdraft).
\* Booking the deposit again would add rows that match no count.
TimesBooked(e, t) ==
  (IF t \in InnerBooked(e) THEN 1 ELSE 0) + (IF t \in OuterBooked(e) THEN 1 ELSE 0)

\* reconcile: the opening snapshot and the current transaction, by stage.
InOpening(e) == e.stage # 0
ReversedInOpening(e) == e.stage = 3
ReversedNow(e) == e.stage = 2 \/ e.stage = 3
\* SavingsAccount.deriveAccountingBridgeData passes on a reversed transaction
\* unless the snapshot already had it reversed. It passes on any other
\* transaction only if the snapshot did not have it.
BridgePasses(e) ==
  IF ReversedNow(e) /\ ~ReversedInOpening(e) THEN TRUE ELSE ~InOpening(e)
\* CashBasedAccountingProcessorForSavings: for a reversed transaction it books
\* the opposite of each stored row (createJournalEntriesForReversedSavingsTransaction).
\* Otherwise it books the interest legs.
BridgeBooksLegs(e) == BridgePasses(e) /\ ~ReversedNow(e)
BridgeMirrors(e) == BridgePasses(e) /\ ReversedNow(e)
\* SavingsSchedularInterestPoster: isNewPosting (no id yet) books the legs.
\* isNewlyReversedInterest books the opposite of each stored row
\* (addJournalEntryReversalsForInterest). Both act at the same stages as the bridge.
JobBooksLegs(e) == ~InOpening(e)
JobMirrors(e) == ReversedNow(e) /\ InOpening(e) /\ ~ReversedInOpening(e)
\* Whichever writer runs books the set, or its mirror, at most once.
SetBooked(e) == BridgeBooksLegs(e) \/ BridgeMirrors(e)
\* SavingsInterestPostingLegs.legsFor(cash, 7, overdraft). The stored rows
\* that a reversal mirrors were booked from these same legs.
Overdraft(e) == IF e.split THEN 5 ELSE 0
SavingsLegAmount(e) == IF Overdraft(e) > 0 THEN 7 - Overdraft(e) ELSE 7
LegCounts(e) ==
  [regular   |-> IF SavingsLegAmount(e) = 7 THEN 1 ELSE 0,
   debt      |-> IF Overdraft(e) = 5 THEN 1 ELSE 0,
   remainder |-> IF SavingsLegAmount(e) = 2 THEN 1 ELSE 0]

Effect(s, e) ==
  IF e.event = "close"
  \* handleFDAccountPreMatureClosure: no stored row is altered.
  THEN [payout |-> Sat(TimesBooked(e, "withdrawal")),
        credit |-> Sat(TimesBooked(e, "interest")),
        other  |-> TimesBooked(e, "deposit") > 0]
  \* reconcile, either writer: no stored row is altered or removed.
  ELSE [regular   |-> Sat(IF SetBooked(e) THEN LegCounts(e).regular ELSE 0),
        debt      |-> Sat(IF SetBooked(e) THEN LegCounts(e).debt ELSE 0),
        remainder |-> Sat(IF SetBooked(e) THEN LegCounts(e).remainder ELSE 0),
        other     |-> FALSE]

\* ===== The rule: savings-journal-3, clause by clause =====

\* savings-journal-3, When: a fee-free early fixed deposit closure paying out
\* a positive balance in cash, or a savings interest update, completes
\* successfully. Every declared event is such a completed operation.
When(e) == e.event = "close" \/ e.event = "reconcile"

\* savings-journal-3, Where: savings use cash accounting. Every fixture is cash.
While(s, e) == TRUE

\* savings-journal-1, positive interest: one pair for each nonzero portion of
\* the 7. The portion that repays overdraft goes to overdraft control; the
\* remainder goes to savings control. In the declared counts, regular is a
\* pair of 7 to savings, debt a pair of 5 to overdraft, remainder a pair of 2
\* to savings.
InterestSet(repaid) ==
  [regular   |-> IF 7 - repaid = 7 THEN 1 ELSE 0,
   debt      |-> IF repaid = 5 THEN 1 ELSE 0,
   remainder |-> IF 7 - repaid = 2 THEN 1 ELSE 0]
Repaid(e) == IF e.split THEN 5 ELSE 0

\* savings-journal-3 with savings-journal-2: a new movement (stage 0) gets
\* one posting set. A newly reversed one (stage 2) gets the opposite of its
\* stored rows. An unchanged one (stage 1) or an already reversed one
\* (stage 3) gets no rows.
DueSets(e) == IF e.stage = 0 \/ e.stage = 2 THEN 1 ELSE 0

Shall(s, e, f) ==
  IF e.event = "close"
  \* savings-journal-3 with savings-journal-1: one payout pair, and one
  \* regular pair if there is new interest (a balance of 100 repays no
  \* overdraft). No other row; earlier rows kept.
  THEN /\ f.payout = 1
       /\ f.credit = (IF e.interest THEN InterestSet(0).regular ELSE 0)
       /\ ~f.other
  \* savings-journal-3 with savings-journal-1 and savings-journal-2: the set
  \* or its mirror, as often as due. No other row; earlier rows kept.
  ELSE /\ f.regular = DueSets(e) * InterestSet(Repaid(e)).regular
       /\ f.debt = DueSets(e) * InterestSet(Repaid(e)).debt
       /\ f.remainder = DueSets(e) * InterestSet(Repaid(e)).remainder
       /\ ~f.other
====
