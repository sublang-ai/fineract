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
EXTENDS Declaration, Integers, FiniteSets

\* ------------------------------------------------------------------
\* Model state
\*
\* product : "none" before the first call, then the product that call
\*           selected for the whole sequence: "ordinary" (manual and
\*           monthly), "net" or "split".
\* manual  : whether the manual credit of March 1-24 was posted.
\* slots   : the live posting rows of March, one slot per bucket a row
\*           can fall in. Every row the code posts here is dated at the
\*           end of its interval: a 1-24 row on March 24, 25-31 and
\*           1-31 rows on March 31. In every reachable state each slot
\*           holds at most one live row.
\*             "c24" regular row covering March 1-24
\*             "c25" regular row covering March 25-31
\*             "c31" regular row covering March 1-31 (zero is regular)
\*             "d31" overdraft row covering March 1-31
\*           A row keeps its signed amount: an overdraft row of 5 is -5.
\* ------------------------------------------------------------------

Slots == {"c24", "c25", "c31", "d31"}

NoRow == [live |-> FALSE, amt |-> 0]
LiveRow(a) == [live |-> TRUE, amt |-> a]

Start == [product |-> "none",
          manual  |-> FALSE,
          slots   |-> [k \in Slots |-> NoRow]]

\* SavingsAccountInterestPostingServiceImpl.newPostingTransaction:
\* zero or more is a regular interest posting, less than zero an
\* overdraft interest posting, whatever the period type.
SlotOf(span, a) ==
  IF span = "1to24" THEN "c24"
  ELSE IF span = "25to31" THEN "c25"
  ELSE IF a >= 0 THEN "c31"
  ELSE "d31"

\* findInterestPostingTransactionFor: the first live regular or
\* overdraft row on the posting date, either type.
UntypedFound(t, span) ==
  IF span = "1to24"
  THEN (IF t["c24"].live THEN "c24" ELSE "none")
  ELSE IF t["c25"].live THEN "c25"
  ELSE IF t["c31"].live THEN "c31"
  ELSE IF t["d31"].live THEN "d31"
  ELSE "none"

\* postInterest loop for a product that does not post typed periods
\* (hasInterestToPost is always TRUE there). correctionRequired compares
\* the regular row's amount with the earnings, or the overdraft row's
\* amount with the negated earnings: on signed amounts, equality.
PostUntyped(t, span, a) ==
  LET f == UntypedFound(t, span)
      n == SlotOf(span, a)
  IN IF f = "none" THEN [t EXCEPT ![n] = LiveRow(a)]
     ELSE IF t[f].amt = a THEN t
     ELSE [[t EXCEPT ![f] = NoRow] EXCEPT ![n] = LiveRow(a)]

\* findInterestPostingTransactionForInterest: on March 31, an overdraft
\* row for the overdraft period, a regular row for the credit period.
TypedFound(t, ovd) ==
  IF ovd
  THEN (IF t["d31"].live THEN "d31" ELSE "none")
  ELSE IF t["c25"].live THEN "c25"
  ELSE IF t["c31"].live THEN "c31"
  ELSE "none"

\* postInterest loop for a product that posts typed periods:
\* hasInterestToPost is FALSE for a zero earning, so nothing new is
\* posted for it, and a found row that differs is only reversed.
PostTyped(t, ovd, a) ==
  LET f == TypedFound(t, ovd)
      n == SlotOf("1to31", a)
      t1 == IF f = "none" THEN t ELSE [t EXCEPT ![f] = NoRow]
  IN IF f # "none" /\ t[f].amt = a THEN t
     ELSE IF a # 0 THEN [t1 EXCEPT ![n] = LiveRow(a)]
     ELSE t1

\* Only the very first call can be manual; the first call selects the
\* product, and later calls stay on it.
Legal(s, e) ==
  CASE e.event = "manual"  -> s.product = "none"
    [] e.event = "monthly" -> s.product \in {"none", "ordinary"}
    [] e.event = "net"     -> s.product \in {"none", "net"}
    [] e.event = "split"   -> s.product \in {"none", "split"}

After(s, e) ==
  CASE
    \* Manual posting as of March 25, up to March 25:
    \* determineInterestPostingPeriods ends the first period on March 24
    \* (posted, 24 units) and the period March 25-31 is dated after the
    \* cutoff, so it is not posted.
    e.event = "manual" ->
      [product |-> "ordinary", manual |-> TRUE,
       slots |-> PostUntyped(s.slots, "1to24", 24)]
    \* calculateInterestUsing: a live manual posting dated March 24 is
    \* moved to March 25 (period-end dating), dividing March into
    \* 1-24 (24 units) and 25-31 (7 units); without one, March is one
    \* period of 31 units.
    [] e.event = "monthly" ->
      [product |-> "ordinary", manual |-> s.manual,
       slots |-> IF s.manual
                 THEN PostUntyped(PostUntyped(s.slots, "1to24", 24), "25to31", 7)
                 ELSE PostUntyped(s.slots, "1to31", 31)]
    \* Overdraft allowed without receivable mapping: one period per
    \* interval (the else branch of calculateInterestUsing), untyped
    \* lookup.
    [] e.event = "net" ->
      [product |-> "net", manual |-> s.manual,
       slots |-> PostUntyped(s.slots, "1to31", IF e.negative THEN -5 ELSE 7)]
    \* Overdraft allowed with receivable mapping: postsTypedPeriods,
    \* credit period first, then overdraft period, both dated March 31.
    [] e.event = "split" ->
      [product |-> "split", manual |-> s.manual,
       slots |-> PostTyped(PostTyped(s.slots, FALSE, IF e.earns THEN 7 ELSE 0),
                           TRUE, IF e.owes THEN -5 ELSE 0)]

CountOf(r) == IF r.live THEN 1 ELSE 0
AmtOf(r) == IF r.live THEN r.amt ELSE 0

\* Every live row is counted after the call returns; every row posted
\* carries exactly the earnings of its PostingPeriod, and every row sits
\* in one of the four buckets, so none is other.
Effect(s, e) ==
  LET t == After(s, e).slots
  IN [creditDays1to24  |-> CountOf(t["c24"]),
      creditDays25to31 |-> CountOf(t["c25"]),
      creditDays1to31  |-> CountOf(t["c31"]),
      debitDays1to31   |-> CountOf(t["d31"]),
      other            |-> 0,
      balance          |-> AmtOf(t["c24"]) + AmtOf(t["c25"])
                           + AmtOf(t["c31"]) + AmtOf(t["d31"]),
      amountChanged    |-> FALSE]

\* ------------------------------------------------------------------
\* The rule, interest-3
\* ------------------------------------------------------------------

\* interest-3: "When a manual credit or month-end savings interest run
\* completes successfully": every declared call is such a run.
When(e) == e.event \in {"manual", "monthly", "net", "split"}

\* interest-3 has no Where or While clause; every call completes.
While(s, e) == TRUE

\* interest-1: a live manual credit cutoff divides the month.
Cutoff(s) == s.manual /\ s.slots["c24"].live

\* interest-3 with interest-1 and interest-2: the postings each period
\* due through the cutoff and each applicable component must leave,
\* by bucket, and their total signed amount.
Expected(s, e) ==
  CASE
    \* interest-1: the manual cutoff of March 25 closes March 1-24 on the
    \* 24th; only that period is due through the cutoff. interest-2: one
    \* net component of +24 at one unit per day.
    e.event = "manual" ->
      [c24 |-> 1, c25 |-> 0, c31 |-> 0, d31 |-> 0, bal |-> 24]
    \* interest-1: with a live manual cutoff, periods 1-24 and 25-31;
    \* without one, the whole month. interest-2: one net component each.
    [] e.event = "monthly" ->
      IF Cutoff(s)
      THEN [c24 |-> 1, c25 |-> 1, c31 |-> 0, d31 |-> 0, bal |-> 31]
      ELSE [c24 |-> 0, c25 |-> 0, c31 |-> 1, d31 |-> 0, bal |-> 31]
    \* interest-2: no receivable mapping, so net interest of either sign
    \* is one component; a debit is an overdraft posting.
    [] e.event = "net" ->
      IF e.negative
      THEN [c24 |-> 0, c25 |-> 0, c31 |-> 0, d31 |-> 1, bal |-> -5]
      ELSE [c24 |-> 0, c25 |-> 0, c31 |-> 1, d31 |-> 0, bal |-> 7]
    \* interest-2: overdraft allowed with receivable mapping, so credit
    \* and overdraft interest are separate components and only nonzero
    \* ones apply.
    [] e.event = "split" ->
      [c24 |-> 0, c25 |-> 0,
       c31 |-> IF e.earns THEN 1 ELSE 0,
       d31 |-> IF e.owes THEN 1 ELSE 0,
       bal |-> (IF e.earns THEN 7 ELSE 0) + (IF e.owes THEN -5 ELSE 0)]

\* interest-3: exactly one live posting per applicable component of each
\* due period, and no others; each dated at period end (a misdated row
\* is other); each for the current signed amount (amountChanged, and the
\* balance contribution).
Shall(s, e, f) ==
  LET x == Expected(s, e)
  IN /\ f.creditDays1to24 = x.c24
     /\ f.creditDays25to31 = x.c25
     /\ f.creditDays1to31 = x.c31
     /\ f.debitDays1to31 = x.d31
     /\ f.other = 0
     /\ f.balance = x.bal
     /\ f.amountChanged = FALSE
====
