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
EXTENDS Declaration, Integers, Sequences

\* ------------------------------------------------------------------
\* The model: what the supplied code does at a replay.
\* ------------------------------------------------------------------

\* Each observation replays a fresh account, so no event depends on an
\* earlier one and the state never changes.
Start == [account |-> "fresh"]

\* A replay of a fresh account can always happen.
Legal(s, e) == e.event = "replay"

\* One stored transaction: its type, its amount, whether it is in this
\* history at all, whether it is reversed (is_reversed), whether it is a
\* reversal record (is_reversal), and whether it carries a paid-by link
\* to a non-penalty savings charge.
Rec(type, amt, present, rev, rvsl, paidBy) ==
  [type |-> type, amt |-> amt, present |-> present,
   rev |-> rev, rvsl |-> rvsl, paidBy |-> paidBy]

\* The history in the order SavingsAccountTransactionComparator sorts it
\* (date, then created date, then id).
\* SavingsAccountTransaction.reversal: copyTransaction does not copy the
\* charges-paid links, sets reversed = false and reversalTransaction = true.
Records(e) ==
  << Rec("DEPOSIT", 60, TRUE, FALSE, FALSE, FALSE),
     Rec("DEPOSIT", IF e.extra THEN 45 ELSE 40, TRUE, FALSE, FALSE, FALSE),
     Rec("WITHDRAWAL", 30, TRUE, FALSE, FALSE, FALSE),
     \* the reversed original fee of 15, present only in a corrected history
     Rec("PAY_CHARGE", 15, e.corrected, TRUE, FALSE, TRUE),
     \* its reversal record
     Rec("PAY_CHARGE", 15, e.corrected, FALSE, TRUE, FALSE),
     \* the live fee
     Rec("PAY_CHARGE", 5 * e.fee, TRUE, FALSE, FALSE, TRUE),
     \* the savings hold of 10
     Rec("AMOUNT_HOLD", 10, TRUE, FALSE, FALSE, FALSE) >>

\* SavingsAccountTransaction.isCredit / isDebit: not reversed and not a
\* reversal record.
CodeLive(t) == t.present /\ ~t.rev /\ ~t.rvsl

\* SavingsAccountTransactionType.isCredit: DEPOSIT has a CREDIT entry type.
CodeIsCredit(t) == t.type = "DEPOSIT" /\ CodeLive(t)

\* SavingsAccountTransactionType.isDebit: WITHDRAWAL and PAY_CHARGE have a
\* DEBIT entry type; AMOUNT_HOLD is excluded, as it does not change the
\* balance.
CodeIsDebit(t) == t.type \in {"WITHDRAWAL", "PAY_CHARGE"} /\ CodeLive(t)

\* SavingsAccount.recalculateDailyBalances, loop body: a reversed row or a
\* reversal record only has its balance fields zeroed; any other row adds
\* a credit, subtracts a debit, and otherwise leaves the balance unchanged.
CodeDelta(t) ==
  IF CodeIsCredit(t) THEN t.amt
  ELSE IF CodeIsDebit(t) THEN 0 - t.amt
  ELSE 0

\* The opening balance passed to recalculateDailyBalances: zero for a full
\* replay, the running balance on the pivot date for the pivot path.
CodeOpening(e) == IF e.pivot THEN 10 ELSE 0

\* The running balance after each stored transaction, in sorted order.
CodeRunning(e) ==
  LET R  == Records(e)
      b0 == CodeOpening(e)
      b1 == b0 + CodeDelta(R[1])
      b2 == b1 + CodeDelta(R[2])
      b3 == b2 + CodeDelta(R[3])
      b4 == b3 + CodeDelta(R[4])
      b5 == b4 + CodeDelta(R[5])
      b6 == b5 + CodeDelta(R[6])
      b7 == b6 + CodeDelta(R[7])
  IN << b1, b2, b3, b4, b5, b6, b7 >>

\* The live rows: rows 4 and 5 (the reversed original and its reversal
\* record) are never live, and their running balance is zeroed.
LiveIndex == << 1, 2, 3, 6, 7 >>

\* SavingsAccountTransactionSummaryWrapper.calculateTotalDeposits
DepositPart(t) == IF t.type = "DEPOSIT" /\ CodeLive(t) THEN t.amt ELSE 0
\* calculateTotalWithdrawals
WithdrawalPart(t) == IF t.type = "WITHDRAWAL" /\ CodeLive(t) THEN t.amt ELSE 0
\* calculateTotalFeesCharge: isFeeChargeAndNotReversed needs the paid-by link
FeePart(t) == IF t.type = "PAY_CHARGE" /\ t.paidBy /\ CodeLive(t) THEN t.amt ELSE 0

SumOver(e, P(_)) ==
  LET R == Records(e)
  IN P(R[1]) + P(R[2]) + P(R[3]) + P(R[4]) + P(R[5]) + P(R[6]) + P(R[7])

\* calculateSummaryTotals (full replay): deposits - withdrawals - fee
\* charges; every other total is zero here.
\* calculatePivotSummaryTotals (pivot path): runningBalanceOnPivotDate +
\* deposits - withdrawals - charges paid.
CodeSummary(e) ==
  LET d == SumOver(e, DepositPart)
      w == SumOver(e, WithdrawalPart)
      c == SumOver(e, FeePart)
  IN IF e.pivot THEN CodeOpening(e) + d - w - c ELSE d - w - c

\* SavingsAccount.getWithdrawableBalanceWithoutMinimumBalance:
\* accountBalance - onHoldFunds - savingsOnHoldAmount. holdFunds is never
\* called (onHoldFunds = 0); holdAmount(10) sets savingsOnHoldAmount = 10.
CodeOnHoldFunds == 0
CodeSavingsHold == 10
CodeWithdrawable(e) == CodeSummary(e) - CodeOnHoldFunds - CodeSavingsHold

Effect(s, e) ==
  [balance |->
     IF e.view \in 1..5 THEN CodeRunning(e)[LiveIndex[e.view]]
     ELSE IF e.view = 6 THEN CodeSummary(e)
     ELSE CodeWithdrawable(e)]

After(s, e) == Start

\* ------------------------------------------------------------------
\* The rule: savings-replay-1, as savings-replay-2 checks it.
\* ------------------------------------------------------------------

\* savings-replay-1: "when the system completes a full replay from zero
\* or a replay from the saved pivot balance and refreshes the summary"
When(e) == e.event = "replay"

\* savings-replay-1: "Where an ordinary savings account has no interest or
\* minimum balance and its dated history consists of deposits,
\* withdrawals, paid fees and savings holds" - every replay the
\* declaration allows is of such an account.
While(s, e) == TRUE

\* savings-replay-1: "that opening balance": zero for a full replay, the
\* saved pivot balance (10) for a pivot replay.
RuleOpening(e) == IF e.pivot THEN 10 ELSE 0

\* savings-replay-1: "the movements in date order, adding deposits and
\* subtracting withdrawals and fees", "ignoring reversed originals and
\* reversal records, counting live replacements once". A hold is no
\* movement of the book balance.
\* Live rows: deposit 60, second deposit, withdrawal 30, live fee, hold.
RuleMoves(e) ==
  << 60, IF e.extra THEN 45 ELSE 40, 0 - 30, 0 - (5 * e.fee), 0 >>

\* savings-replay-1: "reconcile every live row ... to that opening balance
\* plus the movements ... through each row"
RuleRows(e) ==
  LET m  == RuleMoves(e)
      r1 == RuleOpening(e) + m[1]
      r2 == r1 + m[2]
      r3 == r2 + m[3]
      r4 == r3 + m[4]
      r5 == r4 + m[5]
  IN << r1, r2, r3, r4, r5 >>

\* savings-replay-1: "using the final book balance for the summary"
RuleBook(e) == RuleRows(e)[5]

\* savings-replay-1: "deducting outstanding holds only from the amount
\* available to withdraw"; the outstanding hold is 10.
RuleHold == 10

Shall(s, e, f) ==
  f.balance =
    IF e.view \in 1..5 THEN RuleRows(e)[e.view]
    ELSE IF e.view = 6 THEN RuleBook(e)
    ELSE RuleBook(e) - RuleHold
====
