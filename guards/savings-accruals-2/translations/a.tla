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
EXTENDS Declaration, Naturals, Integers

\* Days of the declaration: day 1 (activation) to day 3.
Days == 1..3

\* Units of balance a deposit adds to, or a withdrawal takes from, each day
\* from its effective date on.
Delta(e) == IF e.event = "deposit" THEN e.units ELSE 0 - e.units

\* The business date an event runs on: the date moves first when nextDay.
RunDate(s, e) == IF e.nextDay THEN s.today + 1 ELSE s.today

\* The closing balance, in units, of every day once a deposit or withdrawal
\* is entered.
BalAfter(s, e) ==
  [d \in Days |-> IF d >= e.effective THEN s.bal[d] + Delta(e) ELSE s.bal[d]]

\* ---------------------------------------------------------------- model
\* State: whether the account is open, the business date, how many deposits
\* and withdrawals were entered, the closing balance of each day (units of
\* 500) and the amount of the live accrual on each day (units of 0.50; 0 is
\* none: SavingsAccrualWritePlatformServiceImpl never adds a zero accrual).
Start ==
  [opened |-> FALSE, today |-> 1, n |-> 0,
   bal |-> [d \in Days |-> 0], acc |-> [d \in Days |-> 0]]

Legal(s, e) ==
  \* declaration: open is the first call and only the first
  CASE e.event = "open" -> ~s.opened
    \* declaration: at most two deposits and withdrawals, effective never
    \* after the business date, which never passes day 3; a withdrawal only
    \* where the balance on its effective day and every later day covers it
    [] e.event \in {"deposit", "withdraw"} ->
         /\ s.opened
         /\ s.n < 2
         /\ (~e.nextDay \/ s.today < 3)
         /\ e.effective <= RunDate(s, e)
         /\ (e.event = "withdraw" =>
               \A d \in e.effective..3 : s.bal[d] >= e.units)
    [] e.event = "accrue" ->
         s.opened /\ (~e.nextDay \/ s.today < 3)
    [] OTHER -> FALSE

\* The live accrual amount of each day after the event.
AccAfter(s, e) ==
  \* SavingsAccount.deposit / withdraw -> accrualsForSavingsReverse ->
  \* reverseAccrualsFrom: every accrual dated on or after the effective date
  \* is reversed, on either transaction list (restricted or not); nothing
  \* else touches accruals there (no interest posting ever happened, so
  \* isBeforeLastPostingPeriod is false and only calculateInterestUsing runs).
  IF e.event \in {"deposit", "withdraw"}
  THEN [d \in Days |-> IF d >= e.effective THEN 0 ELSE s.acc[d]]
  \* SavingsAccrualWritePlatformServiceImpl.addAccrualTransactions: daily
  \* periods from the activation date (accruedTill is set back to fromDate)
  \* through tillDate inclusive; an accrual for a period end date is added
  \* only where no live accrual is dated on it, for the interest of that
  \* day's closing balance (PostingPeriod carries the closing balance
  \* forward), and only when not zero.
  ELSE [d \in Days |->
          IF d <= RunDate(s, e) /\ s.acc[d] = 0
          THEN (IF s.bal[d] > 0 THEN s.bal[d] ELSE 0)
          ELSE s.acc[d]]

After(s, e) ==
  CASE e.event = "open" -> [s EXCEPT !.opened = TRUE]
    [] e.event \in {"deposit", "withdraw"} ->
         [s EXCEPT !.today = RunDate(s, e), !.n = s.n + 1,
                   !.bal = BalAfter(s, e), !.acc = AccAfter(s, e)]
    [] e.event = "accrue" ->
         [s EXCEPT !.today = RunDate(s, e), !.acc = AccAfter(s, e)]
    [] OTHER -> s

\* The code keeps at most one live accrual per day, dated on days 1..3,
\* each a whole number of units.
Effect(s, e) ==
  IF e.event = "open"
  THEN <<>>
  ELSE LET a == AccAfter(s, e)
       IN [day1 |-> a[1], day2 |-> a[2], day3 |-> a[3],
           extra |-> 0, odd |-> FALSE]

\* ---------------------------------------------------------------- rule
\* savings-accruals-1: "When a deposit, a withdrawal or an accrual run
\* completes successfully"
When(e) == e.event \in {"deposit", "withdraw", "accrue"}

\* savings-accruals-1: "on a savings account with periodic accruals" (the
\* declared product); the account exists once opened.
While(s, e) == s.opened

\* savings-accruals-1: "shall leave as live accruals exactly one per earning
\* day for that day's interest on the balance history as it then stands, for
\* every day through the run's date after an accrual run, and after a
\* deposit or withdrawal for only the days before its effective date that
\* were live before it."
Shall(s, e, f) ==
  LET \* the balance history as it then stands
      hist == IF e.event = "accrue" THEN s.bal ELSE BalAfter(s, e)
      \* a day's interest, in units, is what its closing balance earns
      earned(d) == IF hist[d] > 0 THEN hist[d] ELSE 0
      \* the interest each day must hold in live accruals
      req(d) ==
        IF e.event = "accrue"
        \* savings-accruals-1: every day through the run's date
        THEN IF d <= RunDate(s, e) THEN earned(d) ELSE 0
        \* savings-accruals-1: only days before the effective date that
        \* were live before it
        ELSE IF d < e.effective /\ s.acc[d] > 0 THEN earned(d) ELSE 0
  IN /\ f.day1 = req(1)
     /\ f.day2 = req(2)
     /\ f.day3 = req(3)
     \* savings-accruals-1: exactly one per day, and none on other days
     /\ f.extra = 0
     \* savings-accruals-1: that day's interest (a whole number of units)
     /\ ~f.odd
====
