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

\* ---------------------------------------------------------------------------
\* The model.
\*
\* A ledger says which interest postings are live, by their coverage:
\*   c24  a credit for March 1-24, dated March 24 and marked manual
\*   c25  a credit for March 25-31, dated March 31
\*   c31  a credit for March 1-31, dated March 31
\*   d31  an overdraft charge for March 1-31, dated March 31
\* The code never leaves two live rows in one of these, so a flag is enough.
\* ---------------------------------------------------------------------------
NoPostings == [c24 |-> FALSE, c25 |-> FALSE, c31 |-> FALSE, d31 |-> FALSE]

\* kind    the product the first call chose: "none", "ordinary", "net", "split"
\* april   an event of April 1 has happened
\* ledger  the stored live postings
\* job     "none", or a job that has read and not stored: "current" while the
\*         stored version is the one it read, "stale" once it was raised
\* seen    the postings that job read
Start == [kind |-> "none", april |-> FALSE, ledger |-> NoPostings,
          job |-> "none", seen |-> NoPostings]

\* What can come after what, as the declaration tells each event.
Legal(s, e) ==
  CASE e.event = "manual" -> s.kind = "none"
    [] e.event = "monthly" -> s.kind \in {"none", "ordinary"} /\ ~s.april
    [] e.event = "net" -> s.kind \in {"none", "net"}
    [] e.event = "split" -> s.kind \in {"none", "split"}
    [] e.event = "jobRead" -> s.kind \in {"none", "ordinary"} /\ s.job = "none"
    [] e.event = "postByHand" -> s.kind \in {"none", "ordinary"}
    [] e.event = "jobStore" -> s.job # "none"
    [] OTHER -> FALSE

\* The postings an ordinary run through March 31 leaves, worked out from the
\* postings l it was given.
\* SavingsInterestCalculationUtil.determineInterestPostingPeriods with the
\* manual posting dates, each moved one day on: a live manual credit dated
\* March 24 splits March into 1-24 and 25-31, else March is one period.
\* postInterest of both posting services: a period whose posting is found on
\* its end date at the same amount is left alone, one without gets a posting.
PostedThroughMarch(l) ==
  IF l.c24
  THEN [l EXCEPT !.c25 = TRUE]
  ELSE [l EXCEPT !.c31 = TRUE]

\* SavingsAccountInterestPostingServiceImpl.postInterest, not typed: one period
\* for the date. findInterestPostingTransactionFor matches either type, a
\* posting of another signed amount is reversed and replaced, an equal one is
\* left, so one posting of the present sign is live.
PostedNet(negative) ==
  IF negative
  THEN [NoPostings EXCEPT !.d31 = TRUE]
  ELSE [NoPostings EXCEPT !.c31 = TRUE]

\* SavingsAccountInterestPostingServiceImpl.postInterest, postsTypedPeriods:
\* each of the two periods looks only for a posting of its own type. A nonzero
\* one is posted if missing. For zero nothing is posted, and a posting found is
\* reversed, which SavingsSchedularInterestPoster.batchUpdate stores even when
\* the run adds no row (isNewlyReversedInterest).
PostedSplit(earns, owes) ==
  [NoPostings EXCEPT !.c31 = earns, !.d31 = owes]

\* SavingsSchedularInterestPoster.batchUpdate. The job decides from what it
\* read. With nothing to add or reverse the account is filtered out before any
\* statement. Otherwise the account row is updated only where its version is
\* the one read: 0 changed rows skips every row of the account, and else the
\* stored postings are still those read and the decided ones are stored.
StoredByJob(s) ==
  IF PostedThroughMarch(s.seen) = s.seen
  THEN s.ledger
  ELSE IF s.job = "stale"
       THEN s.ledger
       ELSE PostedThroughMarch(s.seen)

After(s, e) ==
  \* SavingsAccountPostInterestServiceImpl.postInterest as of March 25: the
  \* period March 1-24 is posted as a user posting. The one that starts on
  \* March 25 is dated after the cutoff and is not posted.
  CASE e.event = "manual" ->
         [s EXCEPT !.kind = "ordinary", !.ledger = [s.ledger EXCEPT !.c24 = TRUE]]
    \* The whole job, read and stored with nothing in between.
    [] e.event = "monthly" ->
         [s EXCEPT !.kind = "ordinary", !.ledger = PostedThroughMarch(s.ledger)]
    [] e.event = "net" ->
         [s EXCEPT !.kind = "net", !.ledger = PostedNet(e.negative)]
    [] e.event = "split" ->
         [s EXCEPT !.kind = "split", !.ledger = PostedSplit(e.earns, e.owes)]
    \* SavingsAccountInterestPostingReadServiceImpl and
    \* SavingAccountMapperForInterestPosting: transactions and version are read.
    [] e.event = "jobRead" ->
         [s EXCEPT !.kind = "ordinary", !.april = TRUE,
                   !.job = "current", !.seen = s.ledger]
    \* SavingsAccountPostInterestServiceImpl.postInterest as of April 1. An
    \* added posting raises the version of the account (SavingsAccount.version).
    \* A request that adds none needs no answer here: then the ledger holds all
    \* that is due, and so does what a job still current has read.
    [] e.event = "postByHand" ->
         [s EXCEPT !.kind = "ordinary", !.april = TRUE,
                   !.ledger = PostedThroughMarch(s.ledger),
                   !.job = IF s.job = "current" /\ PostedThroughMarch(s.ledger) # s.ledger
                           THEN "stale"
                           ELSE s.job]
    [] e.event = "jobStore" ->
         [s EXCEPT !.kind = "ordinary", !.april = TRUE,
                   !.ledger = StoredByJob(s),
                   !.job = "none", !.seen = NoPostings]
    [] OTHER -> s

One(b) == IF b THEN 1 ELSE 0

\* The signed total of the live postings: one unit a day on the ordinary
\* account, a credit of 7 and a charge of 5 on the two overdraft products.
BalanceOf(kind, l) ==
  IF kind = "ordinary"
  THEN 24 * One(l.c24) + 7 * One(l.c25) + 31 * One(l.c31)
  ELSE 7 * One(l.c31) - 5 * One(l.d31)

\* newPostingTransaction in the job, and the same branches in
\* SavingsAccountPostInterestServiceImpl, post the period's earnings as they
\* are, a negative one negated as a charge, so no signed amount is changed.
\* Every posting is dated at its period end, so there is no other row.
Effect(s, e) ==
  IF e.event = "jobRead"
  THEN <<>>
  ELSE [creditDays1to24 |-> One(After(s, e).ledger.c24),
        creditDays25to31 |-> One(After(s, e).ledger.c25),
        creditDays1to31 |-> One(After(s, e).ledger.c31),
        debitDays1to31 |-> One(After(s, e).ledger.d31),
        other |-> 0,
        balance |-> BalanceOf(After(s, e).kind, After(s, e).ledger),
        amountChanged |-> FALSE]

\* ---------------------------------------------------------------------------
\* The rule, interest-3.
\* ---------------------------------------------------------------------------

\* interest-3: "When a manual credit or month-end savings interest run
\* completes successfully". A job that has only read has not completed.
When(e) == e.event # "jobRead"

\* interest-3 has no Where and no While clause.
While(s, e) == TRUE

\* The live postings due: how many of each coverage and their signed total.
Due(c24, c25, c31, d31, total) ==
  [c24 |-> c24, c25 |-> c25, c31 |-> c31, d31 |-> d31, total |-> total]

DueAfter(s, e) ==
  \* interest-1: the cutoff day March 24 ends the preceding period, the only
  \* one due through that cutoff.
  CASE e.event = "manual" -> Due(1, 0, 0, 0, 24)
    \* interest-2: without a receivable mapping net interest of either sign is
    \* one component.
    [] e.event = "net" ->
         IF e.negative THEN Due(0, 0, 0, 1, -5) ELSE Due(0, 0, 1, 0, 7)
    \* interest-2: with overdraft and a receivable mapping credit and overdraft
    \* interest are separate components, and only nonzero ones apply.
    [] e.event = "split" ->
         Due(0, 0, One(e.earns), One(e.owes), 7 * One(e.earns) - 5 * One(e.owes))
    \* interest-1: every period through March 31, divided at the live manual
    \* credit cutoff of March 24 where there is one.
    [] OTHER ->
         IF s.ledger.c24 THEN Due(1, 1, 0, 0, 31) ELSE Due(0, 0, 1, 0, 31)

Shall(s, e, f) ==
  \* interest-3: "exactly one live posting for each applicable component of
  \* each period due through that cutoff"
  /\ f.creditDays1to24 = DueAfter(s, e).c24
  /\ f.creditDays25to31 = DueAfter(s, e).c25
  /\ f.creditDays1to31 = DueAfter(s, e).c31
  /\ f.debitDays1to31 = DueAfter(s, e).d31
  \* interest-3: "and no others, each dated at period end"
  /\ f.other = 0
  \* interest-3: "for the current signed amount"
  /\ f.balance = DueAfter(s, e).total
  /\ f.amountChanged = FALSE
====
