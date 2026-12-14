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

\* Codes of the effect field contra, as the declaration gives them:
\* 0 none; 1 savings reference; 2 the account mapped to the liability
\* transfer activity; 3 interest on savings; 4 interest payable; 5 income
\* from interest; 6 one other GL account; 7 two or more GL accounts;
\* 8 interest receivable (overdraft interest charges only).

\* THE MODEL: what the supplied code books for one movement.

\* savings-journal-routing-3 checks one movement at a time. What the code
\* books for a movement rests only on the movement itself: its transaction
\* type, the product accounting, whether it is an account transfer or
\* settles accrued interest, its amount and the overdraft amount its
\* transaction records. The event carries all of that, so the model keeps
\* nothing between movements.
Start == "books"

\* savings-journal-routing-1: the overdrawn part is a part of the amount,
\* so it never exceeds it. The param settlement is true only for a charge
\* settling interest already accrued on an accrual product: a cash product
\* has no prior accrual (savings-journal-routing-2).
Legal(s, e) ==
  /\ e.overdrawn <= e.amount
  /\ IF e.event = "chargeOverdraftInterest"
     THEN (e.settlement => e.accrual)
     ELSE TRUE

After(s, e) == s

\* The side on which the code books the two control accounts, as a net
\* debit: 1 where it debits them, -1 where it credits them.
\* Accrual/CashBasedAccountingProcessorForSavings: a deposit credits
\* OVERDRAFT_PORTFOLIO_CONTROL and SAVINGS_CONTROL; a withdrawal and an
\* overdraft interest charge debit them, as does
\* SavingsSchedularInterestPoster.addOverdraftInterestJournalEntries.
\* SavingsInterestPostingLegs.legsFor, used by the processors and by the
\* Post Interest job alike: an interest posting credits them.
CodeSide(e) ==
  IF e.event \in {"withdraw", "chargeOverdraftInterest"} THEN 1 ELSE -1

\* The leg the code books to overdraft portfolio control: the overdraft
\* amount, only where it is above zero (the isOverdraftTransaction branches
\* and "overdrawn > 0" of the processors, "isGreaterThanZero(overdraftAmount)"
\* of legsFor and of addOverdraftInterestJournalEntries).
CodeOverdraftLeg(e) == IF e.overdrawn > 0 THEN e.overdrawn ELSE 0

\* The leg the code books to savings control: the rest of the amount, only
\* where it is above zero (isPositive in the processors, remainder in
\* legsFor, covered in addOverdraftInterestJournalEntries). A movement with
\* no overdraft amount takes the plain branches, which book the whole amount
\* there.
CodeRestLeg(e) ==
  IF e.amount - e.overdrawn > 0 THEN e.amount - e.overdrawn ELSE 0

\* The account every leg of the movement books on the opposite side.
\* AccountingProcessorHelperImpl.findLinkedGLAccountForSavingsProduct takes
\* LIABILITY_TRANSFER, a financial activity, from the organization mapping,
\* and every other type from the product mapping, SAVINGS_REFERENCE by the
\* payment type where the product maps one.
CodeContra(e) ==
  CASE e.event = "postInterest" ->
         \* SavingsInterestPostingLegs.legsFor: debit INTEREST_ON_SAVINGS on a
         \* cash product, INTEREST_PAYABLE on an accrual one. The cash processor
         \* passes true, the accrual processor false, and the job the product.
         IF e.accrual THEN 4 ELSE 3
    [] e.event = "deposit" ->
         \* Processors, deposit branches: debit LIABILITY_TRANSFER for an
         \* account transfer, SAVINGS_REFERENCE otherwise.
         IF e.transfer THEN 2 ELSE 1
    [] e.event = "withdraw" ->
         \* Processors, withdrawal branches: credit LIABILITY_TRANSFER for an
         \* account transfer, SAVINGS_REFERENCE otherwise.
         IF e.transfer THEN 2 ELSE 1
    [] e.event = "chargeOverdraftInterest" ->
         \* A charge settling interest accrued in full is the scheduled
         \* settlement of the Post Interest job, which credits the account
         \* selectAccountId chose: interest receivable on an accrual product.
         \* Any other charge is a direct posting, and the processors credit
         \* INCOME_FROM_INTEREST, as selectAccountId does on a cash product.
         IF e.accrual /\ e.settlement THEN 8 ELSE 5
    [] OTHER -> 0

Effect(s, e) ==
  LET total == CodeOverdraftLeg(e) + CodeRestLeg(e)
  IN [overdraftControl |-> CodeSide(e) * CodeOverdraftLeg(e),
      savingsControl   |-> CodeSide(e) * CodeRestLeg(e),
      \* no leg would book no account; every leg books CodeContra(e)
      contra           |-> IF total = 0 THEN 0 ELSE CodeContra(e),
      contraAmount     |-> -(CodeSide(e) * total)]

\* THE RULE: savings-journal-routing-2, clause by clause.

\* When the product accounting books an interest posting, a deposit, a
\* withdrawal or an overdraft interest charge on one of its savings accounts.
When(e) ==
  e.event \in {"postInterest", "deposit", "withdraw", "chargeOverdraftInterest"}

\* Where the savings product has cash or accrual accounting: the param
\* accrual says which, TRUE for accrual and FALSE for cash.
While(s, e) == e.accrual \in BOOLEAN

\* The middle column of the table: the side of overdraft portfolio control
\* and savings control, as a net debit, 1 for Debit and -1 for Credit.
RuleSide(e) ==
  CASE e.event = "postInterest" -> -1
    [] e.event = "deposit" -> -1
    [] e.event = "withdraw" -> 1
    [] e.event = "chargeOverdraftInterest" -> 1
    [] OTHER -> 0

\* The last column of the table: the account that takes the whole amount on
\* the opposite side.
RuleContra(e) ==
  CASE e.event = "postInterest" ->
         \* Interest posting: interest payable under accrual accounting,
         \* interest on savings under cash accounting.
         IF e.accrual THEN 4 ELSE 3
    [] e.event = "deposit" ->
         \* A deposit made by an account transfer: the liability transfer
         \* account; any other deposit: savings reference.
         IF e.transfer THEN 2 ELSE 1
    [] e.event = "withdraw" ->
         \* A withdrawal made by an account transfer: the liability transfer
         \* account; any other withdrawal: savings reference.
         IF e.transfer THEN 2 ELSE 1
    [] e.event = "chargeOverdraftInterest" ->
         \* Settling interest already accrued in full: interest receivable.
         \* Recognized for the first time: income from interest. A cash
         \* product has no prior accrual, so its charge is always the latter.
         IF e.accrual /\ e.settlement THEN 8 ELSE 5
    [] OTHER -> 0

\* The overdrawn part [savings-journal-routing-1] to overdraft portfolio
\* control and the rest to savings control, both on the side the table
\* gives; the whole amount on the opposite side, to the account the table
\* prescribes; no other account; a part of zero to no account.
Shall(s, e, f) ==
  /\ f.overdraftControl = RuleSide(e) * e.overdrawn
  /\ f.savingsControl = RuleSide(e) * (e.amount - e.overdrawn)
  /\ f.contra = RuleContra(e)
  /\ f.contraAmount = -(RuleSide(e) * e.amount)
====
