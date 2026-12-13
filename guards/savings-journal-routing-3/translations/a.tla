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

\* The model keeps no state: the accounting processors book each savings
\* transaction from that transaction alone (its type, amount, overdraft
\* amount, account-transfer flag and the product's accounting rule).
Start == 0

\* savings-journal-routing-1: the overdrawn part is a part of the amount,
\* so a transaction whose overdraft amount exceeds its amount cannot be
\* recorded at all. Every other combination of params can happen.
Legal(s, e) == e.overdrawn <= e.amount

After(s, e) == s

\* Account codes of the declared effect field `contra`.
SavingsReference == 1
LiabilityTransfer == 2
InterestOnSavings == 3
InterestPayable == 4
IncomeFromInterest == 5

Effect(s, e) ==
  \* SavingsInterestPostingLegs.legsFor: each leg debits interest on
  \* savings (cash) or interest payable (accrual), and credits the
  \* overdrawn part to overdraft portfolio control and the remainder
  \* to savings control, a zero leg booked to no account.
  CASE e.event = "postInterest" ->
         [overdraftControl |-> 0 - e.overdrawn,
          savingsControl   |-> 0 - (e.amount - e.overdrawn),
          contra           |-> IF e.accrual THEN InterestPayable ELSE InterestOnSavings,
          contraAmount     |-> e.amount]
    \* Cash/AccrualBasedAccountingProcessorForSavings, isDeposit branches:
    \* with an overdraft amount, the overdrawn part is credited to overdraft
    \* portfolio control and the positive rest to savings control; without
    \* one, all to savings control. The debit goes to the liability transfer
    \* activity's account for an account transfer, else savings reference.
    [] e.event = "deposit" ->
         [overdraftControl |-> 0 - e.overdrawn,
          savingsControl   |-> 0 - (e.amount - e.overdrawn),
          contra           |-> IF e.transfer THEN LiabilityTransfer ELSE SavingsReference,
          contraAmount     |-> e.amount]
    \* Cash/AccrualBasedAccountingProcessorForSavings, isWithdrawal branches:
    \* the mirror of the deposit branches, debits to the control accounts.
    [] e.event = "withdraw" ->
         [overdraftControl |-> e.overdrawn,
          savingsControl   |-> e.amount - e.overdrawn,
          contra           |-> IF e.transfer THEN LiabilityTransfer ELSE SavingsReference,
          contraAmount     |-> 0 - e.amount]
    \* Cash/AccrualBasedAccountingProcessorForSavings, isOverdraftInterest:
    \* overdrawn part debited to overdraft portfolio control, the rest to
    \* savings control, the whole credited to income from interest.
    [] e.event = "chargeOverdraftInterest" ->
         [overdraftControl |-> e.overdrawn,
          savingsControl   |-> e.amount - e.overdrawn,
          contra           |-> IF e.overdrawn >= 0 THEN IncomeFromInterest ELSE IncomeFromInterest,
          contraAmount     |-> 0 - e.amount]

\* savings-journal-routing-2: When the product's accounting books an
\* interest posting, a deposit, a withdrawal or an overdraft interest
\* charge on one of its savings accounts.
When(e) ==
  e.event \in {"postInterest", "deposit", "withdraw", "chargeOverdraftInterest"}

\* savings-journal-routing-2: Where the savings product has cash or accrual
\* accounting; every product the declaration speaks of has one of the two.
While(s, e) == e.accrual \in BOOLEAN

\* The account the rule's table names for the opposite side.
RuleContra(e) ==
  CASE e.event = "postInterest" ->
         IF e.accrual THEN InterestPayable ELSE InterestOnSavings
    [] e.event = "deposit" ->
         IF e.transfer THEN LiabilityTransfer ELSE SavingsReference
    [] e.event = "withdraw" ->
         IF e.transfer THEN LiabilityTransfer ELSE SavingsReference
    [] e.event = "chargeOverdraftInterest" -> IncomeFromInterest

\* +1 where the table books the control accounts as debits, -1 as credits.
RuleSide(e) ==
  CASE e.event = "postInterest" -> -1
    [] e.event = "deposit" -> -1
    [] e.event = "withdraw" -> 1
    [] e.event = "chargeOverdraftInterest" -> 1

\* savings-journal-routing-2: the overdrawn part to overdraft portfolio
\* control and the rest to savings control, both on the table's side; the
\* whole amount on the opposite side to the one account the table gives;
\* no other account booked.
Shall(s, e, f) ==
  /\ f.overdraftControl = RuleSide(e) * e.overdrawn
  /\ f.savingsControl = RuleSide(e) * (e.amount - e.overdrawn)
  /\ f.contra = RuleContra(e)
  /\ f.contraAmount = (0 - RuleSide(e)) * e.amount
====
