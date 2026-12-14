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

\* Two installments, each owing 1 principal and 1 fee, nothing else.
\* The state keeps what each installment has been paid, the repayments
\* posted (in posting order, which the legal events make date order),
\* whether each is live, and whether the one undo has happened.

Min(a, b) == IF a < b THEN a ELSE b

Fresh == [p1 |-> 0, f1 |-> 0, p2 |-> 0, f2 |-> 0]

NoRep == [amount |-> 0, late |-> FALSE, live |-> FALSE]

\* AbstractLoanRepaymentScheduleTransactionProcessor.processTransaction for a
\* payment dated before installment 1 is due: each installment not paid off is
\* paid in advance, which RBI handles as on time (handleTransactionThatIsOnTime
\* PaymentOfInstallment): fee, then principal, one link per installment
\* (addToMapping). What is left over is the overpayment (processLatestTransaction).
EarlyProc(st, amt) ==
  LET paid1 == st.p1 = 1 /\ st.f1 = 1
      a1 == IF paid1 THEN 0 ELSE Min(amt, 1 - st.f1)
      r1 == amt - a1
      b1 == IF paid1 THEN 0 ELSE Min(r1, 1 - st.p1)
      r2 == r1 - b1
      paid2 == st.p2 = 1 /\ st.f2 = 1
      go2 == ~paid2 /\ r2 > 0
      a2 == IF go2 THEN Min(r2, 1 - st.f2) ELSE 0
      r3 == r2 - a2
      b2 == IF go2 THEN Min(r3, 1 - st.p2) ELSE 0
      r4 == r3 - b2
  IN [st |-> [p1 |-> st.p1 + b1, f1 |-> st.f1 + a1,
              p2 |-> st.p2 + b2, f2 |-> st.f2 + a2],
      lp1 |-> b1, lf1 |-> a1, lp2 |-> b2, lf2 |-> a2, excess |-> r4]

\* processTransaction for a payment dated after installment 1 is due and before
\* installment 2 is due.
\* RBILoanRepaymentScheduleTransactionProcessor.handleTransactionThatIsALate
\* RepaymentOfInstallment, run for installment 1 when it is not paid off:
\*   charge loop: only installment 1 is overdue or nearest, so only its fee;
\*   principal loop: principal of installment 1, then of installment 2,
\*   merged into each installment's one link by addToMapping.
\* Then installment 2, if not paid off and money is left, is paid in advance
\* (on time): fee, then principal, merged into its link by addToMapping.
LateProc(st, amt) ==
  LET paid1 == st.p1 = 1 /\ st.f1 = 1
      a1 == IF paid1 THEN 0 ELSE Min(amt, 1 - st.f1)
      r1 == amt - a1
      b1 == IF paid1 THEN 0 ELSE Min(r1, 1 - st.p1)
      r2 == r1 - b1
      c2 == IF paid1 THEN 0 ELSE Min(r2, 1 - st.p2)
      r3 == r2 - c2
      paid2 == (st.p2 + c2) = 1 /\ st.f2 = 1
      go2 == ~paid2 /\ r3 > 0
      a2 == IF go2 THEN Min(r3, 1 - st.f2) ELSE 0
      r4 == r3 - a2
      d2 == IF go2 THEN Min(r4, 1 - (st.p2 + c2)) ELSE 0
      r5 == r4 - d2
  IN [st |-> [p1 |-> st.p1 + b1, f1 |-> st.f1 + a1,
              p2 |-> st.p2 + c2 + d2, f2 |-> st.f2 + a2],
      lp1 |-> b1, lf1 |-> a1, lp2 |-> c2 + d2, lf2 |-> a2, excess |-> r5]

Proc(st, amt, late) == IF late THEN LateProc(st, amt) ELSE EarlyProc(st, amt)

\* The repayment other than the undone one, and whether it is live.
Other(e) == 3 - e.which
HasOther(s, e) == Other(e) <= s.n /\ s.reps[Other(e)].live

\* reprocessLoanTransactions: installments reset, the live repayment replayed
\* from fresh installments.
Replay(s, e) == Proc(Fresh, s.reps[Other(e)].amount, s.reps[Other(e)].late)

Start == [n |-> 0, undone |-> FALSE,
          reps |-> [k \in 1..2 |-> NoRep], inst |-> Fresh]

\* pay: fewer than two repayments taken, and an early one never follows a
\* live late one. undo: once per loan, of a posted repayment.
Legal(s, e) ==
  CASE e.event = "pay" ->
         s.n < 2
         /\ (~e.late => ~(\E k \in 1..2 : k <= s.n /\ s.reps[k].live /\ s.reps[k].late))
    [] e.event = "undo" ->
         ~s.undone /\ e.which <= s.n /\ s.reps[e.which].live

After(s, e) ==
  CASE e.event = "pay" ->
         [n |-> s.n + 1, undone |-> s.undone,
          reps |-> [s.reps EXCEPT ![s.n + 1] =
                      [amount |-> e.amount, late |-> e.late, live |-> TRUE]],
          inst |-> Proc(s.inst, e.amount, e.late).st]
    \* LoanTransaction.reverse marks the undone repayment reversed; a replayed
    \* one whose portions change is replaced (createNewTransaction) by a live
    \* one with the same amount and date, kept in the same slot.
    [] e.event = "undo" ->
         [n |-> s.n, undone |-> TRUE,
          reps |-> [s.reps EXCEPT ![e.which] =
                      [amount |-> s.reps[e.which].amount,
                       late |-> s.reps[e.which].late, live |-> FALSE]],
          inst |-> IF HasOther(s, e) THEN Replay(s, e).st ELSE Fresh]

Effect(s, e) ==
  CASE e.event = "pay" ->
         LET r == Proc(s.inst, e.amount, e.late)
         IN [principal1 |-> r.lp1, fee1 |-> r.lf1,
             principal2 |-> r.lp2, fee2 |-> r.lf2,
             addedPrincipal1 |-> r.st.p1 - s.inst.p1,
             addedFee1 |-> r.st.f1 - s.inst.f1,
             addedPrincipal2 |-> r.st.p2 - s.inst.p2,
             addedFee2 |-> r.st.f2 - s.inst.f2,
             principal |-> r.lp1 + r.lp2,
             fee |-> r.lf1 + r.lf2,
             excess |-> r.excess,
             \* updateMappingDetail creates each link with createFrom(this, ...)
             \* and merges links by installment.
             foreignLinks |-> FALSE,
             duplicateLinks |-> FALSE]
    [] e.event = "undo" ->
         IF HasOther(s, e)
         THEN LET r == Replay(s, e)
              IN [principal1 |-> r.lp1, fee1 |-> r.lf1,
                  principal2 |-> r.lp2, fee2 |-> r.lf2,
                  paidPrincipal1 |-> r.st.p1, paidFee1 |-> r.st.f1,
                  paidPrincipal2 |-> r.st.p2, paidFee2 |-> r.st.f2,
                  principal |-> r.lp1 + r.lp2,
                  fee |-> r.lf1 + r.lf2,
                  excess |-> r.excess,
                  \* LoanTransaction.reverse clears the reversed one's links;
                  \* an unchanged repayment's links are overwritten in place by
                  \* installment (updateMappingDetail), new ones owned by it.
                  reversedLinked |-> FALSE,
                  foreignLinks |-> FALSE,
                  duplicateLinks |-> FALSE]
         ELSE [principal1 |-> 0, fee1 |-> 0, principal2 |-> 0, fee2 |-> 0,
               paidPrincipal1 |-> 0, paidFee1 |-> 0,
               paidPrincipal2 |-> 0, paidFee2 |-> 0,
               principal |-> 0, fee |-> 0, excess |-> 0,
               reversedLinked |-> FALSE,
               foreignLinks |-> FALSE,
               duplicateLinks |-> FALSE]

\* loan-repayment-links-2: when a repayment is posted as the latest, or an
\* undo replays the loan (loan-repayment-links-1).
When(e) == e.event = "pay" \/ e.event = "undo"

\* loan-repayment-links-2, Where: the Overdue/Due Fee/Int,Principal strategy,
\* owing only principal and fees: true of every loan this binding builds.
While(s, e) == TRUE

\* The amount of the live repayment left after an undo; 0 when none is left.
LiveAmount(s, e) == IF HasOther(s, e) THEN s.reps[Other(e)].amount ELSE 0

Shall(s, e, f) ==
  CASE e.event = "pay" ->
         \* loan-repayment-links-2: links equal what the posting added.
         /\ f.principal1 = f.addedPrincipal1
         /\ f.fee1 = f.addedFee1
         /\ f.principal2 = f.addedPrincipal2
         /\ f.fee2 = f.addedFee2
         \* loan-repayment-links-2: one link per installment, owned by holder.
         /\ ~f.duplicateLinks
         /\ ~f.foreignLinks
         \* loan-repayment-links-2: portions are the sums of links; excess the rest.
         /\ f.principal = f.principal1 + f.principal2
         /\ f.fee = f.fee1 + f.fee2
         /\ f.excess = e.amount - f.principal - f.fee
    [] OTHER ->
         \* loan-repayment-links-2: after an undo, paid amounts equal the live links.
         /\ f.paidPrincipal1 = f.principal1
         /\ f.paidFee1 = f.fee1
         /\ f.paidPrincipal2 = f.principal2
         /\ f.paidFee2 = f.fee2
         \* With no live repayment left there are no live links.
         /\ (~HasOther(s, e) =>
               f.principal1 = 0 /\ f.fee1 = 0 /\ f.principal2 = 0 /\ f.fee2 = 0)
         \* loan-repayment-links-2: no reversed repayment keeps a link.
         /\ ~f.reversedLinked
         \* loan-repayment-links-2: one link per installment, owned by holder.
         /\ ~f.duplicateLinks
         /\ ~f.foreignLinks
         \* loan-repayment-links-2: portions are the sums of links; excess the rest.
         /\ f.principal = f.principal1 + f.principal2
         /\ f.fee = f.fee1 + f.fee2
         /\ f.excess = LiveAmount(s, e) - f.principal - f.fee
====
