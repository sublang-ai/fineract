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
EXTENDS Declaration

\* SavingsAccount.transactions and SavingsAccount.version.
\* The ledger holds signed amounts. Zero denotes an absent live row.
\* early is the March 24 manual credit. The remaining rows end March 31.
\* The pending job needs only its snapshot of the March 31 credit.
Start ==
    [ product |-> "",
      april   |-> FALSE,
      pending |-> FALSE,
      snapshot |-> 0,
      early   |-> 0,
      credit  |-> 0,
      debit   |-> 0 ]

\* SavingsAccountInterestPostingReadServiceImpl.retrieveAllSavingsDataForInterestPosting
\* and SavingsSchedularInterestPoster.postInterest.
\* The declaration fixes the product and the order of the calls.
Legal(s, e) ==
    CASE
      \* SavingsAccountPostInterestServiceImpl.postInterest, March 25.
      e.event = "manual" ->
          s.product = ""
      \* SavingsAccountInterestPostingServiceImpl.postInterest, March 31.
      [] e.event = "monthly" ->
          s.product \in {"", "monthly"} /\ ~s.april
      \* SavingsAccountInterestPostingServiceImpl.postInterest, untyped.
      [] e.event = "net" ->
          s.product \in {"", "net"}
      \* SavingsAccountInterestPostingServiceImpl.postInterest, typed.
      [] e.event = "split" ->
          s.product \in {"", "split"}
      \* SavingAccountMapperForInterestPosting.extractData.
      [] e.event = "jobRead" ->
          s.product \in {"", "monthly"} /\ ~s.pending
      \* SavingsAccountPostInterestServiceImpl.postInterest, April 1.
      [] e.event = "postByHand" ->
          s.product \in {"", "monthly"}
      \* SavingsSchedularInterestPoster.batchUpdate.
      [] e.event = "jobStore" ->
          s.pending
      [] OTHER -> FALSE

\* SavingsAccountInterestCalculator.calculatePostingPeriods and
\* SavingsAccountInterestPostingServiceImpl.calculateInterestUsing.
\* A stored manual posting date advances one day before interval calculation.
\* SavingsInterestCalculationUtil.determineInterestPostingPeriods then
\* ends the first interval one day before that boundary.
MonthCredit(s) ==
    31 - s.early

\* SavingsAccountPostInterestServiceImpl.postInterest and
\* SavingsAccountInterestPostingServiceImpl.postInterest.
\* An equal posting stays live. A different posting is reversed and
\* replaced. An absent typed component earning zero stays absent.
Reconcile(old, earned) ==
    IF old = earned THEN old ELSE earned

\* SavingsAccountInterestPostingServiceImpl.findInterestPostingTransactionFor
\* matches either sign on the posting date. The old signed amount is
\* the sum of the two slots since at most one is occupied here.
NetRows(s, e) ==
    LET earned == IF e.negative THEN -5 ELSE 7
        amount == Reconcile(s.credit + s.debit, earned)
    IN  [s EXCEPT
            !.product = "net",
            !.credit = IF amount >= 0 THEN amount ELSE 0,
            !.debit = IF amount < 0 THEN amount ELSE 0]

\* SavingsAccountInterestPostingServiceImpl.postInterest,
\* findInterestPostingTransactionForInterest and newPostingTransaction.
\* Each typed lookup is independent. A correction to zero reverses
\* the old transaction without creating a new transaction.
\* SavingsSchedularInterestPoster.batchUpdate includes reversal-only work.
SplitRows(s, e) ==
    LET earned == IF e.earns THEN 7 ELSE 0
        owed == IF e.owes THEN -5 ELSE 0
    IN  [s EXCEPT
            !.product = "split",
            !.credit = Reconcile(s.credit, earned),
            !.debit = Reconcile(s.debit, owed)]

\* SavingsSchedularInterestPoster.batchQueryForSavingsSummaryUpdate
\* and batchUpdate. A new manual credit since the read raises the
\* account version. The failed version match excludes all job writes.
StoredCredit(s) ==
    LET proposed == Reconcile(s.snapshot, MonthCredit(s))
    IN  IF proposed = s.snapshot
        THEN s.credit
        ELSE IF s.credit # s.snapshot
             THEN s.credit
             ELSE proposed

After(s, e) ==
    CASE
      \* SavingsAccountInterestCalculator.calculatePostingPeriods and
      \* SavingsAccountPostInterestServiceImpl.postInterest.
      \* March 25 is the exclusive boundary. March 31 is not yet due.
      e.event = "manual" ->
          [s EXCEPT !.product = "monthly", !.early = 24]
      \* SavingsAccountInterestPostingServiceImpl.calculateInterestUsing
      \* and postInterest. The March 24 row, if present, matches again.
      [] e.event = "monthly" ->
          [s EXCEPT
              !.product = "monthly",
              !.credit = Reconcile(s.credit, MonthCredit(s))]
      \* SavingsAccountInterestPostingServiceImpl.postInterest.
      [] e.event = "net" ->
          NetRows(s, e)
      \* SavingsAccountInterestPostingServiceImpl.postInterest.
      [] e.event = "split" ->
          SplitRows(s, e)
      \* SavingsAccountInterestPostingReadServiceImpl.retrieveAllSavingsDataForInterestPosting
      \* and SavingAccountMapperForInterestPosting.extractData.
      \* The March 24 row cannot change between this read and its store.
      [] e.event = "jobRead" ->
          [s EXCEPT
              !.product = "monthly",
              !.april = TRUE,
              !.pending = TRUE,
              !.snapshot = s.credit]
      \* SavingsAccount.getManualPostingDates and
      \* SavingsAccountPostInterestServiceImpl.postInterest.
      \* April 1 is the exclusive boundary of the manual request.
      [] e.event = "postByHand" ->
          [s EXCEPT
              !.product = "monthly",
              !.april = TRUE,
              !.credit = Reconcile(s.credit, MonthCredit(s))]
      \* SavingsSchedularInterestPoster.batchUpdate.
      [] e.event = "jobStore" ->
          [s EXCEPT
              !.credit = StoredCredit(s),
              !.pending = FALSE,
              !.snapshot = 0]
      [] OTHER -> s

\* SavingsAccountPostInterestServiceImpl.postInterest and
\* SavingsAccountInterestPostingServiceImpl.newPostingTransaction.
\* Overdraft amounts are stored as magnitudes with a debit type.
\* The signed contribution therefore equals the supplied earnings.
\* SavingsSchedularInterestPoster.batchUpdate stores the posting amounts.
Ledger(s) ==
    [ creditDays1to24 |->
          IF s.early > 0 THEN 1 ELSE 0,
      creditDays25to31 |->
          IF s.early > 0 /\ s.credit > 0 THEN 1 ELSE 0,
      creditDays1to31 |->
          IF s.early = 0 /\ s.credit > 0 THEN 1 ELSE 0,
      debitDays1to31 |->
          IF s.debit < 0 THEN 1 ELSE 0,
      other |-> 0,
      balance |-> s.early + s.credit + s.debit,
      amountChanged |-> FALSE ]

Effect(s, e) ==
    \* SavingAccountMapperForInterestPosting.extractData.
    IF e.event = "jobRead"
    THEN <<>>
    \* SavingsAccountPostInterestServiceImpl.postInterest and
    \* SavingsSchedularInterestPoster.batchUpdate, after return.
    ELSE Ledger(After(s, e))

\* interest-3: a successful manual credit or month-end run.
\* interest-4: reading the account alone does not complete the job.
When(e) ==
    e.event \in {"manual", "monthly", "net", "split",
                 "postByHand", "jobStore"}

\* interest-3: no additional condition on the prior ledger.
While(s, e) == TRUE

\* interest-3 and interest-4: exactly the indicated live rows,
\* dated at period end, with their current signed contributions.
\* The amount check also excludes offsetting errors within the total.
RequiredRows(f, first, rest, whole, charge, total) ==
    /\ f.creditDays1to24 = first
    /\ f.creditDays25to31 = rest
    /\ f.creditDays1to31 = whole
    /\ f.debitDays1to31 = charge
    /\ f.other = 0
    /\ f.balance = total
    /\ ~f.amountChanged

Shall(s, e, f) ==
    CASE
      \* interest-1, interest-3, interest-4: manual through March 24.
      e.event = "manual" ->
          RequiredRows(f, 1, 0, 0, 0, 24)
      \* interest-1, interest-3, interest-4: preserve a live manual
      \* cutoff and start the remaining period on the following day.
      [] e.event \in {"monthly", "postByHand", "jobStore"} ->
          IF s.early > 0
          THEN RequiredRows(f, 1, 1, 0, 0, 31)
          ELSE RequiredRows(f, 0, 0, 1, 0, 31)
      \* interest-2, interest-3, interest-4: one net component,
      \* including after a change of sign.
      [] e.event = "net" ->
          IF e.negative
          THEN RequiredRows(f, 0, 0, 0, 1, -5)
          ELSE RequiredRows(f, 0, 0, 1, 0, 7)
      \* interest-2, interest-3, interest-4: separate nonzero
      \* components, including removal of either obsolete component.
      [] e.event = "split" ->
          LET credits == IF e.earns THEN 1 ELSE 0
              charges == IF e.owes THEN 1 ELSE 0
          IN  RequiredRows(f, 0, 0, credits, charges,
                           7 * credits - 5 * charges)
      \* interest-3: no posting obligation at the read alone.
      [] OTHER -> TRUE
====
