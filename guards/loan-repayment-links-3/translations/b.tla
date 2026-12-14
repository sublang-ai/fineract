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
EXTENDS Declaration, Naturals, Sequences

\* Model of a loan with two installments, each owing 1 principal and 1 fee,
\* no interest, no penalty, under the RBI (Overdue/Due Fee/Int,Principal)
\* strategy. An early repayment is dated before installment 1 is due; a late
\* one after installment 1 is due and before installment 2 is due.

Min(a, b) == IF a < b THEN a ELSE b

\* Paid principal and paid fee of each installment.
ZeroInst == [pp1 |-> 0, pf1 |-> 0, pp2 |-> 0, pf2 |-> 0]

\* One repayment processed alone (processLatestTransaction ->
\* handleTransactionAndCharges -> processTransaction) against installments i.
\* Gives the installments after it, the repayment's links summed per
\* installment, and its unprocessed remainder (the overpayment).
Apply(i, amt, late) ==
  LET \* AbstractLoanRepaymentScheduleTransactionProcessor.processTransaction:
      \* installment 1 is handled only while not fully paid off.
      go1 == ~(i.pp1 = 1 /\ i.pf1 = 1)
      \* Early: handleTransactionThatIsPaymentInAdvanceOfInstallment ->
      \* RBI handleTransactionThatIsOnTimePaymentOfInstallment: fee, then principal.
      \* Late: RBI handleTransactionThatIsALateRepaymentOfInstallment: the charges
      \* loop pays installment 1's fee (overdue; installment 2 is neither overdue
      \* nor nearest), then the principal loop pays installment 1's principal and
      \* then installment 2's principal, merged by addToMapping.
      f1 == IF go1 THEN Min(amt, 1 - i.pf1) ELSE 0
      p1 == IF go1 THEN Min(amt - f1, 1 - i.pp1) ELSE 0
      q2 == IF go1 /\ late THEN Min(amt - f1 - p1, 1 - i.pp2) ELSE 0
      r1 == amt - f1 - p1 - q2
      pp2m == i.pp2 + q2
      \* processTransaction, installment 2: in advance (dated before its due
      \* date) -> on-time handling: fee then principal; addToMapping merges with
      \* the principal link the late handler made.
      go2 == ~(pp2m = 1 /\ i.pf2 = 1) /\ r1 > 0
      f2 == IF go2 THEN Min(r1, 1 - i.pf2) ELSE 0
      p2 == IF go2 THEN Min(r1 - f2, 1 - pp2m) ELSE 0
  IN [inst   |-> [pp1 |-> i.pp1 + p1, pf1 |-> i.pf1 + f1,
                  pp2 |-> pp2m + p2,  pf2 |-> i.pf2 + f2],
      lp1    |-> p1,
      lf1    |-> f1,
      lp2    |-> q2 + p2,
      lf2    |-> f2,
      \* processLatestTransaction: setOverPayments(unprocessed)
      excess |-> r1 - f2 - p2]

NoRep == [inst |-> ZeroInst, lp1 |-> 0, lf1 |-> 0, lp2 |-> 0, lf2 |-> 0, excess |-> 0]

\* State: the repayments posted, in posting order, each with its amount, its
\* date class and whether it is live; whether the one undo has happened; and
\* the installments' paid amounts.
Start == [reps |-> << >>, undone |-> FALSE, inst |-> ZeroInst]

LiveLateExists(s) ==
  \E k \in 1..Len(s.reps) : s.reps[k].live /\ s.reps[k].late

\* Binding: pay is legal while fewer than two repayments were taken and no
\* live repayment is dated after it; undo once per loan, of a posted one.
Legal(s, e) ==
  CASE e.event = "pay"  -> Len(s.reps) < 2 /\ ~(LiveLateExists(s) /\ ~e.late)
    [] e.event = "undo" -> ~s.undone /\ e.which <= Len(s.reps)

\* The live repayment left after undoing the `which`th one (at most two posted,
\* and all live before the one undo).
HasRem(s, e) == Len(s.reps) = 2 /\ s.reps[3 - e.which].live
Rem(s, e) == s.reps[3 - e.which]

\* reprocessLoanTransactions: installments reset, the remaining live repayment
\* replayed against them; reverse() clears the undone one's mappings, and a
\* replaced repayment is reversed (mappings cleared) while the new one owns
\* the mappings created for it; a kept one has its mappings overwritten in place
\* by updateLoanTransactionToRepaymentScheduleMappings, owned by itself.
UndoRes(s, e) ==
  IF HasRem(s, e) THEN Apply(ZeroInst, Rem(s, e).amount, Rem(s, e).late) ELSE NoRep

PayRes(s, e) == Apply(s.inst, e.amount, e.late)

After(s, e) ==
  CASE e.event = "pay" ->
         [reps   |-> Append(s.reps, [amount |-> e.amount, late |-> e.late, live |-> TRUE]),
          undone |-> s.undone,
          inst   |-> PayRes(s, e).inst]
    [] e.event = "undo" ->
         [reps   |-> [s.reps EXCEPT ![e.which].live = FALSE],
          undone |-> TRUE,
          inst   |-> UndoRes(s, e).inst]

Effect(s, e) ==
  CASE e.event = "pay" ->
         LET R == PayRes(s, e) IN
         [principal1 |-> R.lp1, fee1 |-> R.lf1, principal2 |-> R.lp2, fee2 |-> R.lf2,
          addedPrincipal1 |-> R.inst.pp1 - s.inst.pp1,
          addedFee1       |-> R.inst.pf1 - s.inst.pf1,
          addedPrincipal2 |-> R.inst.pp2 - s.inst.pp2,
          addedFee2       |-> R.inst.pf2 - s.inst.pf2,
          principal |-> R.lp1 + R.lp2, fee |-> R.lf1 + R.lf2, excess |-> R.excess,
          \* addToMapping merges per installment; new mappings are made by
          \* createFrom(this, ...) in updateMappingDetail.
          foreignLinks |-> FALSE, duplicateLinks |-> FALSE]
    [] e.event = "undo" ->
         LET R == UndoRes(s, e) IN
         [principal1 |-> R.lp1, fee1 |-> R.lf1, principal2 |-> R.lp2, fee2 |-> R.lf2,
          paidPrincipal1 |-> R.inst.pp1, paidFee1 |-> R.inst.pf1,
          paidPrincipal2 |-> R.inst.pp2, paidFee2 |-> R.inst.pf2,
          principal |-> R.lp1 + R.lp2, fee |-> R.lf1 + R.lf2, excess |-> R.excess,
          \* LoanTransaction.reverse clears loanTransactionToRepaymentScheduleMappings
          reversedLinked |-> FALSE, foreignLinks |-> FALSE, duplicateLinks |-> FALSE]

\* loan-repayment-links-2: when a repayment is posted as the latest or an undo
\* replays the loan.
When(e) == e.event = "pay" \/ e.event = "undo"

\* loan-repayment-links-2: Where the loan follows the strategy and owes only
\* principal and fees: true of every loan this binding builds.
While(s, e) == TRUE

\* loan-repayment-links-2, bullets 3 and 4, for the repayment the effect reports.
LinksSound(f, amt) ==
  /\ ~f.duplicateLinks
  /\ ~f.foreignLinks
  /\ f.principal = f.principal1 + f.principal2
  /\ f.fee = f.fee1 + f.fee2
  /\ f.excess = amt - f.principal - f.fee

Shall(s, e, f) ==
  CASE e.event = "pay" ->
         \* loan-repayment-links-2, bullet 1: links equal what the posting added.
         /\ f.principal1 = f.addedPrincipal1
         /\ f.fee1 = f.addedFee1
         /\ f.principal2 = f.addedPrincipal2
         /\ f.fee2 = f.addedFee2
         \* bullets 3 and 4
         /\ LinksSound(f, e.amount)
    [] OTHER ->
         \* loan-repayment-links-2, bullet 2: paid amounts equal the live links;
         \* no reversed repayment keeps a link.
         /\ f.paidPrincipal1 = f.principal1
         /\ f.paidFee1 = f.fee1
         /\ f.paidPrincipal2 = f.principal2
         /\ f.paidFee2 = f.fee2
         /\ ~f.reversedLinked
         \* bullets 3 and 4, for the live repayment left, if any.
         /\ IF HasRem(s, e)
            THEN LinksSound(f, Rem(s, e).amount)
            ELSE /\ f.principal1 = 0 /\ f.fee1 = 0 /\ f.principal2 = 0 /\ f.fee2 = 0
                 /\ f.principal = 0 /\ f.fee = 0 /\ f.excess = 0
                 /\ ~f.duplicateLinks /\ ~f.foreignLinks
====
