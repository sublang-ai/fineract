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
EXTENDS Declaration, Naturals, Integers, FiniteSets

\* ---------------------------------------------------------------------
\* Helpers
\* ---------------------------------------------------------------------

\* A truth value as a count of rows: 1 for TRUE, 0 for FALSE.
B(b) == IF b THEN 1 ELSE 0

\* Amount of the full March regular credit row the code posts for a
\* product: 31 days at one unit per day for ordinary savings, +7 for the
\* supplied earnings of the overdraft products.
CAmt(p) == IF p = "ord" THEN 31 ELSE 7

\* ---------------------------------------------------------------------
\* The model
\* ---------------------------------------------------------------------
\* The state: the product the first call selected ("none" before any
\* call), and which live posting rows the ledger holds. Each row kind
\* holds at most one live row in the code, and its amount is fixed by
\* the product:
\*   c124  - regular credit for March 1-24, 24 (the manual posting)
\*   c2531 - regular credit for March 25-31, 7
\*   c131  - regular credit for March 1-31, CAmt(prod)
\*   d131  - overdraft interest charge for March 1-31, 5 (signed -5)
Start == [prod |-> "none", c124 |-> FALSE, c2531 |-> FALSE,
          c131 |-> FALSE, d131 |-> FALSE]

\* The first call selects the product for the whole sequence; manual
\* only as the very first call; a job may repeat on the same product.
Legal(s, e) ==
  CASE e.event = "manual"  -> s.prod = "none"
    [] e.event = "monthly" -> s.prod \in {"none", "ord"}
    [] e.event = "net"     -> s.prod \in {"none", "net"}
    [] e.event = "split"   -> s.prod \in {"none", "split"}

After(s, e) ==
  \* SavingsAccountInterestPostingServiceImpl.postInterest with
  \* postInterestOnDate March 25, upTo March 25:
  \* determineInterestPostingPeriods cuts March at 25, giving 1-24
  \* (posted on 24 at period end) and 25-31 (dated 31, after the upTo
  \* date, so not posted).
  CASE e.event = "manual" ->
         [prod |-> "ord", c124 |-> TRUE, c2531 |-> FALSE,
          c131 |-> FALSE, d131 |-> FALSE]
    \* postInterest on March 31, ordinary product: getManualPostingDates
    \* gives the live manual posting date 24, shifted to 25, so periods
    \* are 1-24 and 25-31; the 1-24 posting is found by date with the
    \* same amount and kept, 25-31 is posted once and kept on rerun.
    \* Without a manual posting one period 1-31 is posted once and kept.
    [] e.event = "monthly" ->
         IF s.c124
         THEN [prod |-> "ord", c124 |-> TRUE, c2531 |-> TRUE,
               c131 |-> FALSE, d131 |-> FALSE]
         ELSE [prod |-> "ord", c124 |-> FALSE, c2531 |-> FALSE,
               c131 |-> TRUE, d131 |-> FALSE]
    \* postInterest, overdraft allowed without receivable mapping:
    \* postsTypedPeriods is false, findInterestPostingTransactionFor
    \* matches either type on the date; an equal amount is kept, a
    \* differing one (including a sign change) is reversed and replaced
    \* by newPostingTransaction: credit for >= 0, overdraft charge else.
    [] e.event = "net" ->
         [prod |-> "net", c124 |-> FALSE, c2531 |-> FALSE,
          c131 |-> ~e.negative, d131 |-> e.negative]
    \* postInterest, overdraft allowed with receivable mapping:
    \* postsTypedPeriods is true; the credit period looks up only a live
    \* regular posting and the overdraft period only a live overdraft
    \* posting; a zero earning posts nothing and reverses any live row
    \* of its type, a nonzero earning posts or keeps its own row.
    [] e.event = "split" ->
         [prod |-> "split", c124 |-> FALSE, c2531 |-> FALSE,
          c131 |-> e.earns, d131 |-> e.owes]

\* Every live row counted by its exact span and sign; every row the code
\* posts carries the amount of its originating PostingPeriod, so no
\* amount differs and no row is misdated.
Effect(s, e) ==
  LET a == After(s, e) IN
  [creditDays1to24  |-> B(a.c124),
   creditDays25to31 |-> B(a.c2531),
   creditDays1to31  |-> B(a.c131),
   debitDays1to31   |-> B(a.d131),
   other            |-> 0,
   balance          |-> 24 * B(a.c124) + 7 * B(a.c2531)
                        + CAmt(a.prod) * B(a.c131) - 5 * B(a.d131),
   amountChanged    |-> FALSE]

\* ---------------------------------------------------------------------
\* The rule: interest-3
\* ---------------------------------------------------------------------

\* interest-3: "When a manual credit or month-end savings interest run
\* completes successfully" - every declared event is such a run.
When(e) == e.event \in {"manual", "monthly", "net", "split"}

\* interest-3 has no Where or While clause.
While(s, e) == TRUE

\* The postings interest-3 requires: one per applicable component of
\* each period due through the cutoff, at the current signed amount.
Want(s, e) ==
  \* interest-1: the manual credit cutoff March 25 ends the period 1-24,
  \* the only one due through that cutoff; one unit per day gives 24.
  CASE e.event = "manual" ->
         [c124 |-> 1, c2531 |-> 0, c131 |-> 0, d131 |-> 0, bal |-> 24]
    \* interest-1: a live manual credit divides March into 1-24 and
    \* 25-31, both due through March 31; otherwise March is one period.
    \* interest-2: ordinary savings have one net component.
    [] e.event = "monthly" ->
         IF s.c124
         THEN [c124 |-> 1, c2531 |-> 1, c131 |-> 0, d131 |-> 0, bal |-> 31]
         ELSE [c124 |-> 0, c2531 |-> 0, c131 |-> 1, d131 |-> 0, bal |-> 31]
    \* interest-2: without a receivable mapping net interest of either
    \* sign is one component: a credit of 7 or a charge of 5.
    [] e.event = "net" ->
         IF e.negative
         THEN [c124 |-> 0, c2531 |-> 0, c131 |-> 0, d131 |-> 1, bal |-> -5]
         ELSE [c124 |-> 0, c2531 |-> 0, c131 |-> 1, d131 |-> 0, bal |-> 7]
    \* interest-2: overdraft allowed with a receivable mapping: credit
    \* and overdraft interest are separate components, and only nonzero
    \* components apply.
    [] e.event = "split" ->
         [c124 |-> 0, c2531 |-> 0, c131 |-> B(e.earns), d131 |-> B(e.owes),
          bal |-> 7 * B(e.earns) - 5 * B(e.owes)]

\* interest-3: exactly one live posting for each applicable component of
\* each due period and no others, each dated at period end (nothing in
\* `other`), for the current signed amount (no amount changed, and the
\* balance contribution is the sum of the current amounts).
Shall(s, e, f) ==
  LET w == Want(s, e) IN
  /\ f.creditDays1to24 = w.c124
  /\ f.creditDays25to31 = w.c2531
  /\ f.creditDays1to31 = w.c131
  /\ f.debitDays1to31 = w.d131
  /\ f.other = 0
  /\ f.balance = w.bal
  /\ ~f.amountChanged
====
