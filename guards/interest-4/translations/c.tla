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

\* ---------------------------------------------------------------------
\* Model state.
\*   prod  : the product the first call selected: "none" before any call,
\*           then "ord" (ordinary), "net" (overdraft, no receivable
\*           mapping) or "split" (overdraft with receivable mapping).
\*   man   : the first call was a manual credit.
\*   c124, c2531, c131, d131 : whether a live posting exists in that
\*           bucket. The code posts at most one row per bucket. Each row's
\*           amount is fixed by its bucket and the product (see RowAmt).
\* ---------------------------------------------------------------------

B2I(b) == IF b THEN 1 ELSE 0

\* Signed amount of a live full-month regular row: 31 for the ordinary
\* product at one unit per day, +7 for the net and split products.
C131Amt(p) == IF p = "ord" THEN 31 ELSE 7

Start == [prod |-> "none", man |-> FALSE,
          c124 |-> FALSE, c2531 |-> FALSE, c131 |-> FALSE, d131 |-> FALSE]

\* The first call selects the product for the whole sequence; manual only
\* as the very first call; no switch between products.
Legal(s, e) ==
  CASE e.event = "manual"  -> s.prod = "none"
    [] e.event = "monthly" -> s.prod \in {"none", "ord"}
    [] e.event = "net"     -> s.prod \in {"none", "net"}
    [] e.event = "split"   -> s.prod \in {"none", "split"}
    [] OTHER -> FALSE

After(s, e) ==
  \* SavingsInterestCalculationUtil.determineInterestPostingPeriods: the
  \* manual date March 25 cuts the month into [1,24] and [25,31]; only
  \* [1,24] (dated March 24) is due through March 25, and it is new.
  CASE e.event = "manual" ->
         [prod |-> "ord", man |-> TRUE,
          c124 |-> TRUE, c2531 |-> FALSE, c131 |-> FALSE, d131 |-> FALSE]
    \* postInterest, single-period lookup findInterestPostingTransactionFor:
    \* with a live manual posting (date shifted +1 to March 25) the periods
    \* are [1,24], found with the same amount and kept, and [25,31], posted
    \* once and kept on rerun; without one, March is one period posted once.
    [] e.event = "monthly" ->
         IF s.man /\ s.c124
         THEN [s EXCEPT !.prod = "ord", !.c2531 = TRUE]
         ELSE [s EXCEPT !.prod = "ord", !.c131 = TRUE]
    \* postInterest, postsTypedPeriods FALSE: the lookup matches either type
    \* on March 31; same amount keeps it, a changed sign reverses it and
    \* newPostingTransaction posts a credit (>= 0) or an overdraft row.
    [] e.event = "net" ->
         [s EXCEPT !.prod = "net", !.c131 = ~e.negative, !.d131 = e.negative]
    \* postInterest, postsTypedPeriods TRUE: each period is looked up by its
    \* own type; a zero earning posts nothing and reverses any old row
    \* (hasInterestToPost FALSE), a nonzero earning posts or keeps one row.
    [] OTHER ->
         [s EXCEPT !.prod = "split", !.c131 = e.earns, !.d131 = e.owes]

Effect(s, e) ==
  LET t == After(s, e)
  IN [creditDays1to24  |-> B2I(t.c124),
      creditDays25to31 |-> B2I(t.c2531),
      creditDays1to31  |-> B2I(t.c131),
      debitDays1to31   |-> B2I(t.d131),
      other            |-> 0,
      balance          |-> B2I(t.c124) * 24 + B2I(t.c2531) * 7
                           + B2I(t.c131) * C131Amt(t.prod) - B2I(t.d131) * 5,
      \* newPostingTransaction posts the period's own earnings.
      amountChanged    |-> FALSE]

\* ---------------------------------------------------------------------
\* interest-3, clause by clause.
\* ---------------------------------------------------------------------

\* interest-3: when a manual credit or a month-end savings interest run
\* completes successfully.
When(e) == e.event \in {"manual", "monthly", "net", "split"}

\* interest-3 has no Where or While clause.
While(s, e) == TRUE

\* The expected bucket counts and balance: one live posting per applicable
\* component of each due period, at its current signed amount.
Expect(s, e, f, a124, a2531, a131, ad131, bal) ==
  /\ f.creditDays1to24 = a124
  /\ f.creditDays25to31 = a2531
  /\ f.creditDays1to31 = a131
  /\ f.debitDays1to31 = ad131
  /\ f.balance = bal

Shall(s, e, f) ==
  \* interest-3: "and no others" (no misdated or extra rows) and "for the
  \* current signed amount" (each posting at its own earnings).
  /\ f.other = 0
  /\ ~f.amountChanged
  /\ CASE e.event = "manual" ->
            \* interest-1: the cutoff March 25 (exclusive) ends the first
            \* period on March 24; only that period is due.
            Expect(s, e, f, 1, 0, 0, 0, 24)
       [] e.event = "monthly" ->
            \* interest-1: a live manual credit cutoff divides March.
            IF s.man /\ s.c124
            THEN Expect(s, e, f, 1, 1, 0, 0, 31)
            ELSE Expect(s, e, f, 0, 0, 1, 0, 31)
       [] e.event = "net" ->
            \* interest-2: net interest of either sign is one component.
            IF e.negative
            THEN Expect(s, e, f, 0, 0, 0, 1, -5)
            ELSE Expect(s, e, f, 0, 0, 1, 0, 7)
       [] OTHER ->
            \* interest-2: separate credit and overdraft components, only
            \* the nonzero ones apply.
            Expect(s, e, f, 0, 0, B2I(e.earns), B2I(e.owes),
                   B2I(e.earns) * 7 - B2I(e.owes) * 5)
====
