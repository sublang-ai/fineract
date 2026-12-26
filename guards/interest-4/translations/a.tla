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

\* SavingsAccount.transactions and SavingsAccount.version.
\* The declaration starts with an empty March posting ledger.
\* early is the live manual credit dated March 24.
\* credit and debit are signed amounts dated March 31.
\* Zero denotes absence in these slots, since no reachable stored row is zero.
\* read records whether a pending job read the March 31 credit.
Start ==
  [product |-> "fresh",
   april |-> FALSE,
   early |-> FALSE,
   credit |-> 0,
   debit |-> 0,
   read |-> "idle"]

\* interest-4 and the declaration: one product for the entire sequence.
OrdinaryAvailable(s) ==
  s.product \in {"fresh", "ordinary"}

Legal(s, e) ==
  \* interest-4: manual is the first call only.
  CASE e.event = "manual" ->
         s.product = "fresh"
    \* interest-4: ordinary March jobs can repeat before April.
    [] e.event = "monthly" ->
         OrdinaryAvailable(s) /\ ~s.april
    \* interest-2, interest-4: one unmapped overdraft product.
    [] e.event = "net" ->
         s.product \in {"fresh", "net"}
    \* interest-2, interest-4: one mapped overdraft product.
    [] e.event = "split" ->
         s.product \in {"fresh", "split"}
    \* SavingsAccountInterestPostingReadServiceImpl.retrieveAllSavingsDataForInterestPosting
    [] e.event = "jobRead" ->
         OrdinaryAvailable(s) /\ s.read = "idle"
    \* SavingsAccountPostInterestServiceImpl.postInterest
    [] e.event = "postByHand" ->
         OrdinaryAvailable(s)
    \* SavingsSchedularInterestPoster.postInterest and batchUpdate
    [] e.event = "jobStore" ->
         s.read # "idle"
    [] OTHER -> FALSE

\* SavingsAccountInterestCalculator.calculatePostingPeriods and
\* SavingsAccountInterestPostingServiceImpl.calculateInterestUsing:
\* period-end manual dates are advanced one day before interval construction.
\* SavingsInterestCalculationUtil.determineInterestPostingPeriods:
\* March 25 starts the remaining interval after the March 24 credit.
OrdinaryEarnings(s) ==
  IF s.early THEN 7 ELSE 31

\* SavingsAccountPostInterestServiceImpl.postInterest and
\* SavingsAccountInterestPostingServiceImpl.postInterest:
\* a matching live posting with the same amount is retained.
\* Otherwise the old row is reversed if present and the new amount posted.
\* For a typed period earning zero, reversal alone removes the old row.
Reconcile(oldAmount, earned) ==
  IF oldAmount = earned THEN oldAmount ELSE earned

\* SavingsAccountInterestPostingServiceImpl.findInterestPostingTransactionFor
\* finds either sign at the posting date for an untyped period.
\* newPostingTransaction stores negative earnings as an overdraft charge.
NetRows(s, e) ==
  LET earned == IF e.negative THEN -5 ELSE 7
      oldAmount == s.credit + s.debit
      amount == Reconcile(oldAmount, earned)
  IN
    \* SavingsAccountInterestPostingServiceImpl.newPostingTransaction
    IF amount >= 0
    THEN [credit |-> amount, debit |-> 0]
    ELSE [credit |-> 0, debit |-> amount]

\* SavingsAccountInterestPostingServiceImpl.calculateInterestUsing,
\* findInterestPostingTransactionForInterest and postInterest:
\* the two active periods have distinct typed lookups on March 31.
\* SavingsSchedularInterestPoster.batchUpdate includes reversal-only work.
SplitRows(s, e) ==
  [credit |-> Reconcile(s.credit, IF e.earns THEN 7 ELSE 0),
   debit |-> Reconcile(s.debit, IF e.owes THEN -5 ELSE 0)]

\* SavingAccountMapperForInterestPosting.extractData reads transactions
\* and version together. The early credit cannot change during April.
\* Only the presence of the March 31 credit can differ at store time.
ReadStatus(s) ==
  IF s.credit = 0 THEN "absent" ELSE "present"

\* SavingsSchedularInterestPoster.batchUpdate and
\* batchQueryForSavingsSummaryUpdate:
\* a read with an existing matching credit has no new posting to store.
\* If the credit appeared after the read, the manual save raised version.
\* The conditional summary update then changes zero rows and the job
\* skips the transaction insert. Otherwise the computed credit is stored.
StoredCredit(s) ==
  IF s.read = "present"
  THEN s.credit
  ELSE
    \* SavingsSchedularInterestPoster.batchUpdate: updateCounts[i] == 0
    IF s.credit # 0
    THEN s.credit
    ELSE OrdinaryEarnings(s)

After(s, e) ==
  \* SavingsAccountInterestCalculator.calculatePostingPeriods,
  \* SavingsAccountPostInterestServiceImpl.postInterest:
  \* the exclusive March 25 boundary produces a March 24 manual row.
  CASE e.event = "manual" ->
         [s EXCEPT !.product = "ordinary", !.early = TRUE]
    \* SavingsAccountInterestPostingServiceImpl.postInterest:
    \* the earlier manual period, if present, still earns 24.
    [] e.event = "monthly" ->
         [s EXCEPT !.product = "ordinary",
                   !.credit = Reconcile(s.credit, OrdinaryEarnings(s))]
    \* SavingsAccountInterestPostingServiceImpl.postInterest:
    \* an untyped correction replaces the posting across either sign.
    [] e.event = "net" ->
         LET rows == NetRows(s, e)
         IN [s EXCEPT !.product = "net",
                      !.credit = rows.credit,
                      !.debit = rows.debit]
    \* SavingsAccountInterestPostingServiceImpl.postInterest:
    \* correct the regular and overdraft periods independently.
    [] e.event = "split" ->
         LET rows == SplitRows(s, e)
         IN [s EXCEPT !.product = "split",
                      !.credit = rows.credit,
                      !.debit = rows.debit]
    \* SavingsAccountInterestPostingReadServiceImpl.retrieveAllSavingsDataForInterestPosting
    \* and SavingAccountMapperForInterestPosting.extractData
    [] e.event = "jobRead" ->
         [s EXCEPT !.product = "ordinary",
                   !.april = TRUE,
                   !.read = ReadStatus(s)]
    \* SavingsAccountPostInterestServiceImpl.postInterest and
    \* SavingsAccount.findInterestPostingTransactionFor:
    \* the April 1 request completes March without changing the job snapshot.
    [] e.event = "postByHand" ->
         [s EXCEPT !.product = "ordinary",
                   !.april = TRUE,
                   !.credit = Reconcile(s.credit, OrdinaryEarnings(s))]
    \* SavingsSchedularInterestPoster.batchUpdate:
    \* even a skipped account completes this pending job.
    [] e.event = "jobStore" ->
         [s EXCEPT !.credit = StoredCredit(s),
                   !.read = "idle"]
    [] OTHER -> s

\* SavingsAccountPostInterestServiceImpl.postInterest,
\* SavingsAccountInterestPostingServiceImpl.newPostingTransaction and
\* SavingsSchedularInterestPoster.batchUpdate:
\* count the stored live rows by coverage and sign.
\* The overdraft factory takes a positive magnitude for a debit.
\* Neither posting path changes the signed earnings in this domain.
LedgerEffect(t) ==
  [creditDays1to24 |-> IF t.early THEN 1 ELSE 0,
   creditDays25to31 |-> IF t.early /\ t.credit > 0 THEN 1 ELSE 0,
   creditDays1to31 |-> IF ~t.early /\ t.credit > 0 THEN 1 ELSE 0,
   debitDays1to31 |-> IF t.debit < 0 THEN 1 ELSE 0,
   other |-> 0,
   balance |-> (IF t.early THEN 24 ELSE 0) + t.credit + t.debit,
   amountChanged |-> FALSE]

Effect(s, e) ==
  \* SavingsAccountInterestPostingReadServiceImpl: reading stores nothing.
  IF e.event = "jobRead"
  THEN <<>>
  \* Both posting services and SavingsSchedularInterestPoster.batchUpdate:
  \* report the ledger after the call has returned.
  ELSE LedgerEffect(After(s, e))

\* interest-3: successful manual credits and completed month-end runs.
\* interest-4: the scheduled read alone is not a completion.
When(e) ==
  e.event \in {"manual", "monthly", "net", "split",
               "postByHand", "jobStore"}

\* interest-3: no additional Where or While condition.
While(s, e) == TRUE

\* interest-3: every due component occurs exactly once, with no other
\* or misdated row, with its own signed earnings and the required total.
\* interest-4: offsetting amount errors are forbidden even at the right net.
RequiredRows(f, earlyCount, lateCount, creditCount, debitCount, total) ==
  /\ f.creditDays1to24 = earlyCount
  /\ f.creditDays25to31 = lateCount
  /\ f.creditDays1to31 = creditCount
  /\ f.debitDays1to31 = debitCount
  /\ f.other = 0
  /\ f.balance = total
  /\ ~f.amountChanged

Shall(s, e, f) ==
  \* interest-1, interest-3, interest-4: only March 1 through 24 is due.
  CASE e.event = "manual" ->
         RequiredRows(f, 1, 0, 0, 0, 24)
    \* interest-1, interest-3, interest-4: retain the live manual cutoff.
    \* A manual credit through March 31 adds no interior boundary.
    [] e.event \in {"monthly", "postByHand", "jobStore"} ->
         IF s.early
         THEN RequiredRows(f, 1, 1, 0, 0, 31)
         ELSE RequiredRows(f, 0, 0, 1, 0, 31)
    \* interest-2, interest-3, interest-4: one current net component.
    [] e.event = "net" ->
         IF e.negative
         THEN RequiredRows(f, 0, 0, 0, 1, -5)
         ELSE RequiredRows(f, 0, 0, 1, 0, 7)
    \* interest-2, interest-3, interest-4: only nonzero components apply.
    [] e.event = "split" ->
         LET credits == IF e.earns THEN 1 ELSE 0
             debits == IF e.owes THEN 1 ELSE 0
         IN RequiredRows(f, 0, 0, credits, debits,
                         7 * credits - 5 * debits)
    [] OTHER -> TRUE
====
