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
EXTENDS Declaration, Naturals, Integers

\* The live interest postings of the account, as the code leaves them:
\*   early  - the regular credit of 24 for March 1-24, dated March 24, posted by hand;
\*   late   - the regular credit of 7 for March 25-31, dated March 31;
\*   credit - the amount of the regular credit for March 1-31, 0 where there is none;
\*   charge - the amount of the overdraft charge for March 1-31, 0 where there is none.
NoRows == [early |-> FALSE, late |-> FALSE, credit |-> 0, charge |-> 0]

\* The state:
\*   product - the product the first call selected, or "none" before it;
\*   april   - whether an event of April 1 has happened;
\*   reading - whether a job has read the account and not yet stored;
\*   seen    - the postings that job read;
\*   raised  - whether the version of the account was raised after that job read it;
\*   rows    - the live postings now.
Start == [product |-> "none", april |-> FALSE, reading |-> FALSE,
          seen |-> NoRows, raised |-> FALSE, rows |-> NoRows]

\* The declaration: which calls can follow which.
Legal(s, e) ==
  CASE e.event = "manual" -> s.product = "none"
    [] e.event = "monthly" -> s.product \in {"none", "ordinary"} /\ ~s.april
    [] e.event = "net" -> s.product \in {"none", "net"}
    [] e.event = "split" -> s.product \in {"none", "split"}
    [] e.event = "jobRead" -> s.product \in {"none", "ordinary"} /\ ~s.reading
    [] e.event = "postByHand" -> s.product \in {"none", "ordinary"}
    [] e.event = "jobStore" -> s.reading
    [] OTHER -> FALSE

\* SavingsInterestCalculationUtil.determineInterestPostingPeriods with
\* getManualPostingDates: a live manual credit of March 24 divides the month into
\* March 1-24 and March 25-31. Then postInterest, of
\* SavingsAccountInterestPostingServiceImpl for the job and of
\* SavingsAccountPostInterestServiceImpl for a posting by hand: for each period due,
\* findInterestPostingTransactionFor finds the live posting of its date, which is
\* kept at an equal amount, and a missing one is added. The period of April ends
\* on April 30, after the cutoff, and is not posted.
OrdinaryRows(r) ==
  IF r.early
  THEN [early |-> TRUE, late |-> TRUE, credit |-> r.credit, charge |-> r.charge]
  ELSE [early |-> FALSE, late |-> r.late, credit |-> 31, charge |-> r.charge]

\* SavingsAccountInterestPostingServiceImpl.postInterest, not postsTypedPeriods:
\* the one posting of the date is found whatever its type, kept at an equal signed
\* amount, else reversed and replaced by a regular credit or an overdraft charge.
NetRows(negative) ==
  IF negative
  THEN [early |-> FALSE, late |-> FALSE, credit |-> 0, charge |-> 5]
  ELSE [early |-> FALSE, late |-> FALSE, credit |-> 7, charge |-> 0]

\* SavingsAccountInterestPostingServiceImpl.postInterest, postsTypedPeriods:
\* findInterestPostingTransactionForInterest finds the posting of each type apart.
\* It is kept at an equal amount, else reversed, and only an amount that is not
\* zero is posted (hasInterestToPost).
SplitRows(earns, owes) ==
  [early |-> FALSE, late |-> FALSE,
   credit |-> IF earns THEN 7 ELSE 0,
   charge |-> IF owes THEN 5 ELSE 0]

\* SavingsSchedularInterestPoster.batchUpdate: the job works from the postings it
\* read. With nothing new to post the account is left out and nothing is written.
\* Otherwise the account row is updated only where its version is still the one
\* read, and where 0 rows changed the postings of the account are skipped.
StoredRows(s) ==
  IF OrdinaryRows(s.seen) = s.seen
  THEN s.rows
  ELSE IF s.raised
       THEN s.rows
       ELSE OrdinaryRows(s.seen)

After(s, e) ==
       \* calculateInterestUsing with postInterestOnDate March 25: March 1-24 is
       \* due and posted as a manual credit, March 25-31 ends after the cutoff.
  CASE e.event = "manual" ->
         [product |-> "ordinary", april |-> FALSE, reading |-> FALSE,
          seen |-> NoRows, raised |-> FALSE,
          rows |-> [early |-> TRUE, late |-> FALSE, credit |-> 0, charge |-> 0]]
       \* SavingsAccountInterestPostingServiceImpl.postInterest, one period per date
    [] e.event = "monthly" ->
         [product |-> "ordinary", april |-> FALSE, reading |-> FALSE,
          seen |-> NoRows, raised |-> FALSE, rows |-> OrdinaryRows(s.rows)]
       \* the same, overdraft allowed without a receivable mapping
    [] e.event = "net" ->
         [product |-> "net", april |-> FALSE, reading |-> FALSE,
          seen |-> NoRows, raised |-> FALSE, rows |-> NetRows(e.negative)]
       \* the same, overdraft allowed with a receivable mapping
    [] e.event = "split" ->
         [product |-> "split", april |-> FALSE, reading |-> FALSE,
          seen |-> NoRows, raised |-> FALSE, rows |-> SplitRows(e.earns, e.owes)]
       \* SavingsAccountInterestPostingReadServiceImpl.retrieveAllSavingsDataForInterestPosting:
       \* the transactions and the version are read, nothing is stored
    [] e.event = "jobRead" ->
         [product |-> "ordinary", april |-> TRUE, reading |-> TRUE,
          seen |-> s.rows, raised |-> FALSE, rows |-> s.rows]
       \* SavingsAccountPostInterestServiceImpl.postInterest; SavingsAccount.version
       \* rises where a posting was added
    [] e.event = "postByHand" ->
         [product |-> "ordinary", april |-> TRUE, reading |-> s.reading,
          seen |-> s.seen,
          raised |-> s.raised \/ (s.reading /\ OrdinaryRows(s.rows) # s.rows),
          rows |-> OrdinaryRows(s.rows)]
       \* SavingsSchedularInterestPoster.postInterest and batchUpdate
    [] e.event = "jobStore" ->
         [product |-> "ordinary", april |-> TRUE, reading |-> FALSE,
          seen |-> NoRows, raised |-> FALSE, rows |-> StoredRows(s)]
    [] OTHER -> s

OneIf(b) == IF b THEN 1 ELSE 0

\* The live postings as the effect counts them. newPostingTransaction stores every
\* posting at the amount its period earned, and one that is found at another amount
\* is reversed, so no live amount differs from the earnings it came from.
Counted(r) ==
  [creditDays1to24 |-> OneIf(r.early),
   creditDays25to31 |-> OneIf(r.late),
   creditDays1to31 |-> OneIf(r.credit > 0),
   debitDays1to31 |-> OneIf(r.charge > 0),
   other |-> 0,
   balance |-> (24 * OneIf(r.early)) + (7 * OneIf(r.late)) + r.credit - r.charge,
   amountChanged |-> FALSE]

Effect(s, e) ==
  IF e.event = "jobRead"
  THEN <<>>
  ELSE Counted(After(s, e).rows)

\* interest-3: a manual credit or month-end savings interest run completes
\* successfully. A job that has only read the account has not completed.
When(e) == e.event \in {"manual", "monthly", "net", "split", "postByHand", "jobStore"}

\* interest-3 has no Where and no While clause.
While(s, e) == TRUE

\* interest-1: the month is divided at a live manual credit cutoff, the cutoff day
\* in the preceding period. March 1-24 is a period of its own at the manual credit
\* itself, and in later runs of the ordinary account while that credit is live.
Divided(s, e) ==
  \/ e.event = "manual"
  \/ e.event \in {"monthly", "postByHand", "jobStore"} /\ s.rows.early

\* interest-1, interest-3: March 25-31 is due only through a cutoff at month end.
RestDue(s, e) == Divided(s, e) /\ e.event # "manual"

\* interest-2: the current credit component of the whole month, 0 where none applies.
\* Net interest is one component of either sign; with overdraft and a receivable
\* mapping the credit is a component of its own, applicable only where not zero.
CreditDue(s, e) ==
  CASE e.event = "net" -> IF e.negative THEN 0 ELSE 7
    [] e.event = "split" -> IF e.earns THEN 7 ELSE 0
    [] OTHER -> IF Divided(s, e) THEN 0 ELSE 31

\* interest-2: the current charge component of the whole month, 0 where none applies.
ChargeDue(e) ==
  CASE e.event = "net" -> IF e.negative THEN 5 ELSE 0
    [] e.event = "split" -> IF e.owes THEN 5 ELSE 0
    [] OTHER -> 0

\* interest-3
Shall(s, e, f) ==
  \* exactly one live posting for each applicable component of each period due
  /\ f.creditDays1to24 = OneIf(Divided(s, e))
  /\ f.creditDays25to31 = OneIf(RestDue(s, e))
  /\ f.creditDays1to31 = OneIf(CreditDue(s, e) > 0)
  /\ f.debitDays1to31 = OneIf(ChargeDue(e) > 0)
  \* and no others, each dated at period end
  /\ f.other = 0
  \* for the current signed amount
  /\ f.amountChanged = FALSE
  /\ f.balance = (24 * OneIf(Divided(s, e))) + (7 * OneIf(RestDue(s, e)))
                 + CreditDue(s, e) - ChargeDue(e)
====
