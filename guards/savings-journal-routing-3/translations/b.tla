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
EXTENDS Declaration, Integers

\* The rule judges each movement on its own, and the code books each
\* transaction from its own type, amount, overdrawn part and transfer flag,
\* with nothing carried from one transaction to the next. So the model keeps
\* no state that any event depends on.
Start == [booked |-> 0]

\* savings-journal-routing-1: the overdrawn part is a part of the movement,
\* so it is never more than the movement's amount. A transaction that records
\* more cannot arise.
Legal(s, e) == e.overdrawn <= e.amount

\* Nothing carries over between movements.
After(s, e) == s

\* The GL account the entries book besides overdraft portfolio control and
\* savings control, coded as the declaration codes the effect field `contra`.
SavingsReference == 1
LiabilityTransfer == 2
InterestOnSavings == 3
InterestPayable == 4
IncomeFromInterest == 5

\* The part of the amount above the overdrawn part.
Rest(e) == e.amount - e.overdrawn

Effect(s, e) ==
  CASE e.event = "postInterest" ->
         \* SavingsInterestPostingLegs.legsFor: debit interest on savings
         \* (cash) or interest payable (accrual); credit overdraft portfolio
         \* control with the overdrawn part, and savings control with the rest.
         [overdraftControl |-> 0 - e.overdrawn,
          savingsControl   |-> 0 - Rest(e),
          contra           |-> IF e.accrual THEN InterestPayable ELSE InterestOnSavings,
          contraAmount     |-> e.amount]
    [] e.event = "chargeOverdraftInterest" ->
         \* Both processors, isOverdraftInterest: debit overdraft portfolio
         \* control with the overdrawn part and savings control with the rest;
         \* credit income from interest.
         [overdraftControl |-> e.overdrawn,
          savingsControl   |-> Rest(e),
          contra           |-> IncomeFromInterest,
          contraAmount     |-> 0 - e.amount]
    [] e.event = "deposit" ->
         \* Both processors, isDeposit with or without isOverdraftTransaction:
         \* debit the liability transfer account (transfer) or savings
         \* reference; credit overdraft portfolio control with the overdrawn
         \* part and savings control with the rest.
         [overdraftControl |-> 0 - e.overdrawn,
          savingsControl   |-> 0 - Rest(e),
          contra           |-> IF e.transfer THEN LiabilityTransfer ELSE SavingsReference,
          contraAmount     |-> e.amount]
    [] OTHER ->
         \* withdraw. Both processors, isWithdrawal with or without
         \* isOverdraftTransaction: debit overdraft portfolio control with the
         \* overdrawn part and savings control with the rest; credit the
         \* liability transfer account (transfer) or savings reference.
         [overdraftControl |-> e.overdrawn,
          savingsControl   |-> Rest(e),
          contra           |-> IF e.transfer THEN LiabilityTransfer ELSE SavingsReference,
          contraAmount     |-> 0 - e.amount]

\* savings-journal-routing-2, clause by clause.

\* When the product's accounting books an interest posting, a deposit, a
\* withdrawal or an overdraft interest charge.
When(e) ==
  e.event \in {"postInterest", "deposit", "withdraw", "chargeOverdraftInterest"}

\* Where the savings product has cash or accrual accounting: every declared
\* event is under one of the two (accrual, or else cash).
While(s, e) == TRUE

\* savings-journal-routing-2, the table: whether the movement's two parts go
\* on the credit side (TRUE) or the debit side (FALSE).
CreditSide(e) == e.event \in {"postInterest", "deposit"}

\* savings-journal-routing-2, the table: the one account on the opposite side.
OppositeAccount(e) ==
  CASE e.event = "postInterest" ->
         IF e.accrual THEN InterestPayable ELSE InterestOnSavings
    [] e.event = "deposit" ->
         IF e.transfer THEN LiabilityTransfer ELSE SavingsReference
    [] e.event = "withdraw" ->
         IF e.transfer THEN LiabilityTransfer ELSE SavingsReference
    [] OTHER -> IncomeFromInterest

Shall(s, e, f) ==
  \* the overdrawn part to overdraft portfolio control and the rest to
  \* savings control, both on the side the table gives
  /\ f.overdraftControl = (IF CreditSide(e) THEN 0 - e.overdrawn ELSE e.overdrawn)
  /\ f.savingsControl = (IF CreditSide(e) THEN 0 - Rest(e) ELSE Rest(e))
  \* the whole amount on the opposite side to the one account the table
  \* gives, and to no other account
  /\ f.contra = OppositeAccount(e)
  /\ f.contraAmount = (IF CreditSide(e) THEN e.amount ELSE 0 - e.amount)
====
