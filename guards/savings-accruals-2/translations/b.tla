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

\* Days 1, 2 and 3 of the declaration. Money in units: a balance of one
\* unit (500) earns one unit of interest (0.50) in one day.
Days == 1..3
NoDays == [d \in Days |-> 0]

\* ------------------------------------------------------------------
\* The model.
\* State:
\*   opened  - the account has been opened (the first call is open);
\*   date    - the business date;
\*   bal     - the closing balance of each day, in units, from the
\*             deposits and withdrawals entered so far;
\*   live    - the amount, in units of interest, of the one live accrual
\*             on each day, 0 where none is live (the code never books a
\*             zero accrual: SavingsAccrualWritePlatformServiceImpl,
\*             MathUtil.isZero check);
\*   moves   - how many deposits and withdrawals were entered.
\* ------------------------------------------------------------------

Start == [opened |-> FALSE, date |-> 1, bal |-> NoDays, live |-> NoDays, moves |-> 0]

\* The business date at which the event runs: the date moves first.
RunDate(s, e) == IF e.nextDay THEN s.date + 1 ELSE s.date

\* The balance history after a deposit or withdrawal of units effective
\* on day e.effective: it changes every day from that day on.
\* (SavingsAccount.recalculateDailyBalances, PostingPeriod.createFrom)
MovedBalance(s, e) ==
  [d \in Days |->
     IF d >= e.effective
     THEN IF e.event = "deposit" THEN s.bal[d] + e.units ELSE s.bal[d] - e.units
     ELSE s.bal[d]]

Legal(s, e) ==
  CASE e.event = "open" ->
         \* declaration: the first call of every sequence, and only the first
         ~s.opened
    [] e.event = "deposit" ->
         \* declaration: after open; the date moves one day at a time within
         \* days 1..3; effective never after the business date; at most two
         \* deposits and withdrawals in one sequence
         /\ s.opened
         /\ s.moves < 2
         /\ RunDate(s, e) \in Days
         /\ e.effective <= RunDate(s, e)
    [] e.event = "withdraw" ->
         \* declaration: as a deposit, and only where the balance on its
         \* effective day and every later day covers it
         /\ s.opened
         /\ s.moves < 2
         /\ RunDate(s, e) \in Days
         /\ e.effective <= RunDate(s, e)
         /\ \A d \in Days : d >= e.effective => s.bal[d] >= e.units
    [] e.event = "accrue" ->
         /\ s.opened
         /\ RunDate(s, e) \in Days
    [] OTHER -> FALSE

\* The live accruals after a deposit or withdrawal: every accrual dated on
\* or after its effective date is reversed, and none is booked.
\* (SavingsAccount.deposit / withdraw -> accrualsForSavingsReverse ->
\*  reverseAccrualsFrom; the same for restricted, which walks the pivot
\*  list; no interest is posted, so isBeforeLastPostingPeriod is false and
\*  calculateInterestUsing books no accrual)
LiveAfterMove(s, e) ==
  [d \in Days |-> IF d >= e.effective THEN 0 ELSE s.live[d]]

\* The live accruals after an accrual run up to the business date: one
\* daily posting period per day from the activation date (accruedTillDate
\* stays the activation date) through the date; a day with no live accrual
\* (none, or all reversed) gets one for its interest, unless it is zero;
\* a day with a live accrual is left as it is.
\* (SavingsAccrualWritePlatformServiceImpl.addAccrualTransactions; a day
\*  with no balance entry carries the previous closing balance,
\*  PostingPeriod.createFrom; one-day periods make the average daily
\*  balance the day's balance, so average changes nothing)
LiveAfterRun(s, e) ==
  [d \in Days |->
     IF d <= RunDate(s, e) /\ s.live[d] = 0 THEN s.bal[d] ELSE s.live[d]]

After(s, e) ==
  CASE e.event = "open" ->
         [opened |-> TRUE, date |-> 1, bal |-> NoDays, live |-> NoDays, moves |-> 0]
    [] e.event = "deposit" \/ e.event = "withdraw" ->
         [opened |-> TRUE, date |-> RunDate(s, e), bal |-> MovedBalance(s, e),
          live |-> LiveAfterMove(s, e), moves |-> s.moves + 1]
    [] e.event = "accrue" ->
         [opened |-> TRUE, date |-> RunDate(s, e), bal |-> s.bal,
          live |-> LiveAfterRun(s, e), moves |-> s.moves]
    [] OTHER -> s

\* The account read after the call: at most one live accrual per day
\* (the run books a day only where none is live), each a whole number of
\* units, none on other days.
Effect(s, e) ==
  CASE e.event = "open" -> <<>>
    [] e.event \in {"deposit", "withdraw", "accrue"} ->
         [day1 |-> After(s, e).live[1], day2 |-> After(s, e).live[2],
          day3 |-> After(s, e).live[3], extra |-> 0, odd |-> FALSE]
    [] OTHER -> <<>>

\* ------------------------------------------------------------------
\* The rule: savings-accruals-1, clause by clause.
\* ------------------------------------------------------------------

\* savings-accruals-1: the balance history as it stands after the event.
HistoryAfter(s, e) ==
  IF e.event \in {"deposit", "withdraw"}
  THEN [d \in Days |->
          IF d >= e.effective
          THEN IF e.event = "deposit" THEN s.bal[d] + e.units ELSE s.bal[d] - e.units
          ELSE s.bal[d]]
  ELSE s.bal

\* savings-accruals-1: the day's interest is what its closing balance
\* earns; one unit of balance earns one unit of interest a day.
DayInterest(s, e, d) == HistoryAfter(s, e)[d]

\* savings-accruals-1: the run's date (the business date, moved first).
RuleDate(s, e) == IF e.nextDay THEN s.date + 1 ELSE s.date

\* savings-accruals-1: the amount the one live accrual of day d must have,
\* 0 where no accrual may be live.
Required(s, e, d) ==
  IF e.event = "accrue"
  \* savings-accruals-1: after an accrual run, every day through its date
  THEN IF d <= RuleDate(s, e) THEN DayInterest(s, e, d) ELSE 0
  \* savings-accruals-1: after a deposit or withdrawal, only the days before
  \* its effective date that were live before it
  ELSE IF d < e.effective /\ s.live[d] # 0 THEN DayInterest(s, e, d) ELSE 0

\* savings-accruals-1: when a deposit, a withdrawal or an accrual run
\* completes successfully
When(e) == e.event \in {"deposit", "withdraw", "accrue"}

\* savings-accruals-1: on a savings account with periodic accruals (the
\* declared product; the account exists once opened)
While(s, e) == s.opened

\* savings-accruals-1: exactly one live accrual per earning day, for that
\* day's interest, and no other live accrual
Shall(s, e, f) ==
  /\ f.day1 = Required(s, e, 1)
  /\ f.day2 = Required(s, e, 2)
  /\ f.day3 = Required(s, e, 3)
  /\ f.extra = 0
  /\ ~f.odd
====
