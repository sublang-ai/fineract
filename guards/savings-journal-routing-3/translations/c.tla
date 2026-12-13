---- MODULE c ----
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

\* Each movement is booked on its own, from the transaction's own amount,
\* overdraft amount, type, accounting rule and transfer flag. Nothing booked
\* for one transaction is read when the next is booked, so the model keeps
\* no state.
Start == "idle"

\* The overdrawn part is part of the movement's amount
\* (savings-journal-routing-1): it never exceeds the amount. Any movement
\* of any amount can otherwise happen in any state.
Legal(s, e) == e.overdrawn <= e.amount

After(s, e) == Start

\* ---------------------------------------------------------------------
\* The model: the journal entries the supplied code books.
\* ---------------------------------------------------------------------

\* Codes of the GL accounts besides the two control accounts, as the
\* declaration numbers them.
SavingsReference   == 1
LiabilityTransfer  == 2
InterestOnSavings  == 3
InterestPayable    == 4
IncomeFromInterest == 5

\* SavingsTransactionDTO.isOverdraftTransaction: overdraftAmount > 0.
CodeOverdrawn(e) == IF e.overdrawn > 0 THEN e.overdrawn ELSE 0

Effect(s, e) ==
  CASE e.event = "postInterest" ->
         \* SavingsInterestPostingLegs.legsFor: debit interest on savings
         \* (cash) or interest payable (accrual); credit overdraft portfolio
         \* control the overdraft amount, then savings control the remainder
         \* where it is above zero.
         [overdraftControl |-> 0 - CodeOverdrawn(e),
          savingsControl   |-> 0 - (e.amount - CodeOverdrawn(e)),
          contra           |-> IF e.accrual THEN InterestPayable ELSE InterestOnSavings,
          contraAmount     |-> e.amount]
    [] e.event = "chargeOverdraftInterest" ->
         \* isOverdraftInterest branch of both processors: debit overdraft
         \* portfolio control the overdrawn part and savings control the rest,
         \* each against a credit to income from interest.
         [overdraftControl |-> CodeOverdrawn(e),
          savingsControl   |-> e.amount - CodeOverdrawn(e),
          contra           |-> IncomeFromInterest,
          contraAmount     |-> 0 - e.amount]
    [] e.event = "deposit" ->
         \* isDeposit && isOverdraftTransaction, else plain isDeposit: debit the
         \* liability transfer account (account transfer) or savings reference;
         \* credit overdraft portfolio control the overdraft amount and savings
         \* control the rest (all of it where nothing is overdrawn).
         [overdraftControl |-> 0 - CodeOverdrawn(e),
          savingsControl   |-> 0 - (e.amount - CodeOverdrawn(e)),
          contra           |-> IF e.transfer THEN LiabilityTransfer ELSE SavingsReference,
          contraAmount     |-> e.amount]
    [] OTHER ->
         \* withdraw: isWithdrawal && isOverdraftTransaction, else plain
         \* isWithdrawal: debit overdraft portfolio control the overdraft
         \* amount and savings control the rest; credit the liability transfer
         \* account (account transfer) or savings reference.
         [overdraftControl |-> CodeOverdrawn(e),
          savingsControl   |-> e.amount - CodeOverdrawn(e),
          contra           |-> IF e.transfer THEN LiabilityTransfer ELSE SavingsReference,
          contraAmount     |-> 0 - e.amount]

\* ---------------------------------------------------------------------
\* The rule: savings-journal-routing-2, clause by clause.
\* ---------------------------------------------------------------------

\* savings-journal-routing-2: "when the product's accounting books an
\* interest posting, a deposit, a withdrawal or an overdraft interest
\* charge on one of its savings accounts"
When(e) ==
  e.event \in {"postInterest", "chargeOverdraftInterest", "deposit", "withdraw"}

\* savings-journal-routing-2: "Where a savings product has cash or accrual
\* accounting": every event names one of the two.
While(s, e) == e.accrual \in BOOLEAN

\* savings-journal-routing-2, table, middle column: +1 where both control
\* accounts are debited, -1 where they are credited.
RuleSide(e) ==
  CASE e.event = "postInterest"            -> -1
    [] e.event = "deposit"                 -> -1
    [] e.event = "withdraw"                -> 1
    [] e.event = "chargeOverdraftInterest" -> 1

\* savings-journal-routing-2, table, last column: the one account that takes
\* the whole amount on the opposite side.
RuleContra(e) ==
  CASE e.event = "postInterest" ->
         IF e.accrual THEN InterestPayable ELSE InterestOnSavings
    [] e.event = "deposit" ->
         IF e.transfer THEN LiabilityTransfer ELSE SavingsReference
    [] e.event = "withdraw" ->
         IF e.transfer THEN LiabilityTransfer ELSE SavingsReference
    [] e.event = "chargeOverdraftInterest" -> IncomeFromInterest

\* savings-journal-routing-2: the overdrawn part
\* [savings-journal-routing-1] to overdraft portfolio control, the rest to
\* savings control, both on the table's side; the whole amount on the
\* opposite side to the one account the table gives; no other account.
Shall(s, e, f) ==
  /\ f.overdraftControl = RuleSide(e) * e.overdrawn
  /\ f.savingsControl = RuleSide(e) * (e.amount - e.overdrawn)
  /\ f.contra = RuleContra(e)
  /\ f.contraAmount = (0 - RuleSide(e)) * e.amount
====
