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

(***************************************************************************)
(* The model: the journal entries the supplied code books for one savings  *)
(* movement, as far as savings-journal-routing-2 depends on them.          *)
(***************************************************************************)

\* The entries the code books for a movement rest only on the movement
\* itself: its type, its amount, its recorded overdraft amount, whether it
\* is an account transfer, and the accounting of its product
\* (Cash/AccrualBasedAccountingProcessorForSavings, SavingsInterestPostingLegs,
\* SavingsSchedularInterestPoster). No booking leaves anything a later one
\* reads, so the state holds nothing.
Start == <<>>

\* An event cannot happen at all where its params describe no movement:
\* - savings-journal-routing-1 and the declared param overdrawn: the
\*   overdrawn part is a part of the amount, never more than the amount;
\* - the declared param settlement and savings-journal-routing-2 ("A cash
\*   product has no prior accrual"): only a charge on an accrual product
\*   settles interest already accrued.
Legal(s, e) ==
  /\ e.overdrawn <= e.amount
  /\ IF e.event = "chargeOverdraftInterest"
     THEN e.settlement => e.accrual
     ELSE TRUE

\* The leg every booking path puts on overdraft portfolio control: the
\* recorded overdraft amount, where it is above zero.
\* SavingsInterestPostingLegs.legsFor: "isGreaterThanZero(overdraftAmount)";
\* Cash/AccrualBasedAccountingProcessorForSavings: the isOverdraftTransaction
\* branches for deposits and withdrawals, and "overdrawn > 0" in the
\* isOverdraftInterest branch;
\* SavingsSchedularInterestPoster.addOverdraftInterestJournalEntries:
\* "isGreaterThanZero(overdraft)".
OverdraftLeg(e) == IF e.overdrawn > 0 THEN e.overdrawn ELSE 0

\* The leg the same paths put on savings control: what is left of the
\* amount after that, where it is above zero ("remainder", "isPositive",
\* "amount > overdrawn", "covered"). A movement with no overdraft amount
\* books its whole amount there (the plain isDeposit and isWithdrawal
\* branches).
ControlLeg(e) ==
  IF e.amount - OverdraftLeg(e) > 0 THEN e.amount - OverdraftLeg(e) ELSE 0

\* Each path pairs every leg with an entry of the same amount on the other
\* side (createJournalEntriesForSavings, addJournalEntryPair), so the other
\* side takes both legs together.
OtherLeg(e) == OverdraftLeg(e) + ControlLeg(e)

Effect(s, e) ==
  CASE e.event = "postInterest" ->
         \* SavingsInterestPostingLegs.legsFor, which both accounting
         \* processors and SavingsSchedularInterestPoster book: each leg
         \* credits overdraft portfolio control or savings control and debits
         \* INTEREST_ON_SAVINGS on a cash-based product, INTEREST_PAYABLE on an
         \* accrual one.
         [overdraftControl |-> -OverdraftLeg(e),
          savingsControl   |-> -ControlLeg(e),
          contra           |-> IF e.accrual THEN 4 ELSE 3,
          contraAmount     |-> OtherLeg(e)]
    [] e.event = "deposit" ->
         \* Cash/AccrualBasedAccountingProcessorForSavings, isDeposit with and
         \* without isOverdraftTransaction: credits overdraft portfolio control
         \* and savings control, and debits FinancialActivity.LIABILITY_TRANSFER
         \* where isAccountTransfer, SAVINGS_REFERENCE otherwise.
         [overdraftControl |-> -OverdraftLeg(e),
          savingsControl   |-> -ControlLeg(e),
          contra           |-> IF e.transfer THEN 2 ELSE 1,
          contraAmount     |-> OtherLeg(e)]
    [] e.event = "withdraw" ->
         \* Cash/AccrualBasedAccountingProcessorForSavings, isWithdrawal with
         \* and without isOverdraftTransaction: debits overdraft portfolio
         \* control and savings control, and credits
         \* FinancialActivity.LIABILITY_TRANSFER where isAccountTransfer,
         \* SAVINGS_REFERENCE otherwise.
         [overdraftControl |-> OverdraftLeg(e),
          savingsControl   |-> ControlLeg(e),
          contra           |-> IF e.transfer THEN 2 ELSE 1,
          contraAmount     |-> -OtherLeg(e)]
    [] OTHER ->
         \* chargeOverdraftInterest: every path debits overdraft portfolio
         \* control and savings control and credits the other side. As
         \* savings-journal-routing-3 covers it, a settlement is the scheduled
         \* posting of a fully accrued charge, first recognition on an accrual
         \* product is the direct posting, and a cash charge is either.
         [overdraftControl |-> OverdraftLeg(e),
          savingsControl   |-> ControlLeg(e),
          contra           |->
            \* SavingsSchedularInterestPoster.addOverdraftInterestJournalEntries
            \* credits charge.getAccountCredit(), which selectAccountId sets to
            \* interest receivable on a product that is not cash-based.
            IF e.accrual /\ e.settlement THEN 8
            \* The isOverdraftInterest branch of
            \* AccrualBasedAccountingProcessorForSavings credits
            \* INCOME_FROM_INTEREST; a cash charge credits income from interest
            \* on either path (the same branch of
            \* CashBasedAccountingProcessorForSavings; selectAccountId on a
            \* cash-based product).
            ELSE 5,
          contraAmount     |-> -OtherLeg(e)]

\* No booking changes what a later one does.
After(s, e) == s

(***************************************************************************)
(* The rule: savings-journal-routing-2, clause by clause.                  *)
(***************************************************************************)

\* savings-journal-routing-2: when the accounting of the product books an
\* interest posting, a deposit, a withdrawal or an overdraft interest charge
\* on one of its savings accounts.
When(e) ==
  e.event \in {"postInterest", "deposit", "withdraw", "chargeOverdraftInterest"}

\* savings-journal-routing-2: "Where a savings product has cash or accrual
\* accounting". The param accrual gives the accounting of the product of
\* every movement: accrual where TRUE, cash where FALSE.
While(s, e) == e.accrual \in BOOLEAN

\* savings-journal-routing-2, the table, second column: overdraft portfolio
\* control and savings control are credited for an interest posting and a
\* deposit, and debited for a withdrawal and an overdraft interest charge.
RuleCredit(e) == e.event \in {"postInterest", "deposit"}

\* savings-journal-routing-2, the table, third column: the account the whole
\* amount goes to on the opposite side, by the number the effect field
\* contra gives it.
RuleOpposite(e) ==
  \* "Interest posting, accrual accounting: Debit interest payable" (4);
  \* "Interest posting, cash accounting: Debit interest on savings" (3).
  CASE e.event = "postInterest" -> (IF e.accrual THEN 4 ELSE 3)
    \* "Deposit made by an account transfer: Debit the liability transfer
    \* account" (2); "Any other deposit: Debit savings reference" (1).
    [] e.event = "deposit" -> (IF e.transfer THEN 2 ELSE 1)
    \* "Withdrawal made by an account transfer: Credit the liability transfer
    \* account" (2); "Any other withdrawal: Credit savings reference" (1).
    [] e.event = "withdraw" -> (IF e.transfer THEN 2 ELSE 1)
    \* chargeOverdraftInterest. "Overdraft interest charge settling interest
    \* already accrued in full: Credit interest receivable" (8); "Overdraft
    \* interest charge recognized for the first time: Credit income from
    \* interest" (5). A cash product has no prior accrual.
    [] OTHER -> (IF e.accrual /\ e.settlement THEN 8 ELSE 5)

\* savings-journal-routing-2: the overdrawn part of the movement
\* [savings-journal-routing-1], as the movement records it, to overdraft
\* portfolio control and the rest to savings control, both on the side the
\* table gives; the whole amount on the opposite side, to the account the
\* table prescribes; no other account. A part of zero is booked to no
\* account, so it nets to zero there.
Shall(s, e, f) ==
  IF RuleCredit(e)
  THEN /\ f.overdraftControl = -(e.overdrawn)
       /\ f.savingsControl = -(e.amount - e.overdrawn)
       /\ f.contra = RuleOpposite(e)
       /\ f.contraAmount = e.amount
  ELSE /\ f.overdraftControl = e.overdrawn
       /\ f.savingsControl = e.amount - e.overdrawn
       /\ f.contra = RuleOpposite(e)
       /\ f.contraAmount = -(e.amount)
====
