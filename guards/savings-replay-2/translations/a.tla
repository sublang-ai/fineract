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

\* ------------------------------------------------------------------
\* The model: each observation replays a fresh account, so no state
\* carries over from one replay to the next.
\* ------------------------------------------------------------------

Start == "fresh"

\* Every combination of params describes a history the binding can build.
Legal(s, e) == e.event = "replay"

\* SavingsAccount.recalculateDailyBalances: runningBalance starts at
\* openingAccountBalance, which is the running balance on the pivot date (10)
\* on the pivot path and Money.zero on a full replay.
CodeOpening(e) == IF e.pivot THEN 10 ELSE 0

\* The amount of the second deposit.
CodeSecond(e) == IF e.extra THEN 45 ELSE 40

\* The live non-penalty PAY_CHARGE linked to its charge through paid-by.
CodeFee(e) == 5 * e.fee

\* SavingsAccount.recalculateDailyBalances, loop over the sorted transactions:
\* - DEPOSIT isCredit, so it adds its amount;
\* - WITHDRAWAL and PAY_CHARGE isDebit, so they subtract theirs;
\* - the reversed fee (15) and its reversal record go to zeroBalanceFields and
\*   leave runningBalance as it was, so they hold no live row;
\* - AMOUNT_HOLD is neither isCredit nor isDebit (SavingsAccountTransactionType.isDebit
\*   excludes isAmountOnHold), so its row stores the balance unchanged.
\* No interest is calculated, so no transaction is replaced.
CodeRow(e, i) ==
  LET r1 == CodeOpening(e) + 60
      r2 == r1 + CodeSecond(e)
      r3 == r2 - 30
      r4 == r3 - CodeFee(e)
      r5 == r4
  IN CASE i = 1 -> r1
       [] i = 2 -> r2
       [] i = 3 -> r3
       [] i = 4 -> r4
       [] OTHER -> r5

\* SavingsAccountTransactionSummaryWrapper.calculateTotalDeposits: deposits that are
\* not reversed and are not reversal records.
CodeTotalDeposits(e) == 60 + CodeSecond(e)

\* SavingsAccountTransactionSummaryWrapper.calculateTotalWithdrawals.
CodeTotalWithdrawals == 30

\* SavingsAccountTransactionSummaryWrapper.calculateTotalFeesCharge:
\* isFeeChargeAndNotReversed and not a reversal record. The reversed fee is left out
\* because it is reversed. Its reversal record is left out because it is a reversal
\* record, and because copyTransaction does not copy the paid-by link.
CodeTotalFees(e) == CodeFee(e)

\* Full replay: calculateSummaryTotals gives accountBalance = deposits - withdrawals - fees.
\* Pivot: calculatePivotSummaryTotals gives runningBalanceOnPivotDate + deposits
\*        - withdrawals - totalChargesPaid.
CodeSummary(e) ==
  IF e.pivot
  THEN 10 + CodeTotalDeposits(e) - CodeTotalWithdrawals - CodeTotalFees(e)
  ELSE CodeTotalDeposits(e) - CodeTotalWithdrawals - CodeTotalFees(e)

\* SavingsAccount.getWithdrawableBalanceWithoutMinimumBalance:
\* accountBalance - onHoldFunds (never set here, so 0) - savingsOnHoldAmount (holdAmount(10)).
CodeOnHoldFunds == 0
CodeSavingsHold == 10
CodeWithdrawable(e) == CodeSummary(e) - CodeOnHoldFunds - CodeSavingsHold

Effect(s, e) ==
  [balance |->
     IF e.view <= 5 THEN CodeRow(e, e.view)
     ELSE IF e.view = 6 THEN CodeSummary(e)
     ELSE CodeWithdrawable(e)]

After(s, e) == Start

\* ------------------------------------------------------------------
\* The rule: savings-replay-1, clause by clause.
\* ------------------------------------------------------------------

\* savings-replay-1: "when the system completes a full replay from zero or a replay
\* from the saved pivot balance and refreshes the summary"
When(e) == e.event = "replay"

\* savings-replay-1: "Where an ordinary savings account has no interest or minimum
\* balance and its dated history consists of deposits, withdrawals, paid fees and
\* savings holds". Every replay the binding declares builds such an account.
While(s, e) == TRUE

\* savings-replay-1: "that opening balance": zero for a full replay, the saved pivot
\* balance (10) for a pivot replay.
RuleOpening(e) == IF e.pivot THEN 10 ELSE 0

\* savings-replay-1: "plus the movements in date order, adding deposits and subtracting
\* withdrawals and fees through each row, ignoring reversed originals and reversal
\* records, counting live replacements once". The live rows, in order, are deposit 60,
\* deposit 40 or 45, withdrawal 30, the live fee and the hold. The reversed fee 15 and
\* its reversal record are ignored. A hold is neither a deposit, a withdrawal nor a
\* fee, so it does not move the book balance.
RuleThrough(e, k) ==
  RuleOpening(e)
    + (IF k >= 1 THEN 60 ELSE 0)
    + (IF k >= 2 THEN (IF e.extra THEN 45 ELSE 40) ELSE 0)
    - (IF k >= 3 THEN 30 ELSE 0)
    - (IF k >= 4 THEN 5 * e.fee ELSE 0)

\* savings-replay-1: "using the final book balance for the summary"
RuleBook(e) == RuleThrough(e, 5)

\* savings-replay-1: "deducting outstanding holds only from the amount available to
\* withdraw". The one outstanding hold is 10.
RuleHolds == 10

\* savings-replay-1: "it shall reconcile every live row and the account totals ..."
Shall(s, e, f) ==
  f.balance =
    (IF e.view <= 5 THEN RuleThrough(e, e.view)
     ELSE IF e.view = 6 THEN RuleBook(e)
     ELSE RuleBook(e) - RuleHolds)
====
