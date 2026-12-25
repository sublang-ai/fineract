---- MODULE b_proofs ----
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
\* The proofs of translation b: its model keeps the rule, and it agrees with a.
EXTENDS SpexStatements_b, TLAPS

\* The live postings an ordinary account can have.
RowsEarly == [early |-> TRUE, late |-> FALSE, credit |-> 0, charge |-> 0]
RowsBoth == [early |-> TRUE, late |-> TRUE, credit |-> 0, charge |-> 0]
RowsWhole == [early |-> FALSE, late |-> FALSE, credit |-> 31, charge |-> 0]
FullRows == {RowsBoth, RowsWhole}
OrdinaryKinds == {T!NoRows, RowsEarly} \cup FullRows

\* The states translation b reaches, by what each one is made of.
Idle(p, m, r) ==
  [product |-> p, april |-> m, reading |-> FALSE,
   seen |-> T!NoRows, raised |-> FALSE, rows |-> r]
Busy(n, g, r) ==
  [product |-> "ordinary", april |-> TRUE, reading |-> TRUE,
   seen |-> n, raised |-> g, rows |-> r]

\* Before the first call there is no posting. On an ordinary account a job that
\* has read either still sees the stored postings, or a posting by hand has since
\* stored all that is due. On the two overdraft products no job ever reads.
Reached(y) ==
  \/ y = Idle("none", FALSE, T!NoRows)
  \/ \E m \in BOOLEAN, r \in OrdinaryKinds : y = Idle("ordinary", m, r)
  \/ \E r \in OrdinaryKinds : y = Busy(r, FALSE, r)
  \/ \E n \in OrdinaryKinds, r \in FullRows : y = Busy(n, TRUE, r)
  \/ \E g \in BOOLEAN : y = Idle("net", FALSE, T!NetRows(g))
  \/ \E c, d \in BOOLEAN : y = Idle("split", FALSE, T!SplitRows(c, d))

\* The state of translation a that says the same as the state y of b.
Ledger(r) ==
  [c24 |-> r.early, c25 |-> r.late, c31 |-> r.credit > 0, d31 |-> r.charge > 0]
Partner(y) ==
  [kind |-> y.product, april |-> y.april, ledger |-> Ledger(y.rows),
   job |-> IF y.reading THEN (IF y.raised THEN "stale" ELSE "current") ELSE "none",
   seen |-> Ledger(y.seen)]

\* An ordinary run through March 31 leaves all that is due, and changes nothing
\* where all is there already.
LEMMA OrdinaryRun ==
  /\ T!OrdinaryRows(T!NoRows) = RowsWhole
  /\ T!OrdinaryRows(RowsEarly) = RowsBoth
  /\ T!OrdinaryRows(RowsBoth) = RowsBoth
  /\ T!OrdinaryRows(RowsWhole) = RowsWhole
  /\ T!NoRows # RowsWhole
  /\ RowsEarly # RowsBoth
BY DEF T!OrdinaryRows, T!NoRows, RowsEarly, RowsBoth, RowsWhole

\* The start is a reached state, and each legal event leads to another.
LEMMA StartReached == Reached(T!Start)
BY DEF Reached, T!Start, Idle

LEMMA StepReached ==
  ASSUME NEW y, NEW e \in Events, Reached(y), T!Legal(y, e)
  PROVE  Reached(T!After(y, e))
<1>1. CASE e.event = "manual"
  <2>1. T!After(y, e) = Idle("ordinary", FALSE, RowsEarly)
    BY <1>1 DEF T!After, Idle, RowsEarly
  <2> QED BY <2>1 DEF Reached, OrdinaryKinds
<1>2. CASE e.event = "monthly"
  <2>1. y.rows \in OrdinaryKinds
    BY <1>2 DEF Reached, T!Legal, Idle, Busy, OrdinaryKinds, FullRows
  <2>2. T!OrdinaryRows(y.rows) \in OrdinaryKinds
    BY <2>1, OrdinaryRun DEF OrdinaryKinds, FullRows
  <2>3. T!After(y, e) = Idle("ordinary", FALSE, T!OrdinaryRows(y.rows))
    BY <1>2 DEF T!After, Idle
  <2> QED BY <2>2, <2>3 DEF Reached
<1>3. CASE e.event = "net"
  <2>1. e.negative \in BOOLEAN BY <1>3 DEF Events
  <2>2. T!After(y, e) = Idle("net", FALSE, T!NetRows(e.negative))
    BY <1>3 DEF T!After, Idle
  <2> QED BY <2>1, <2>2 DEF Reached
<1>4. CASE e.event = "split"
  <2>1. e.earns \in BOOLEAN /\ e.owes \in BOOLEAN BY <1>4 DEF Events
  <2>2. T!After(y, e) = Idle("split", FALSE, T!SplitRows(e.earns, e.owes))
    BY <1>4 DEF T!After, Idle
  <2> QED BY <2>1, <2>2 DEF Reached
<1>5. CASE e.event = "jobRead"
  <2>1. y.rows \in OrdinaryKinds
    BY <1>5 DEF Reached, T!Legal, Idle, Busy, OrdinaryKinds, FullRows
  <2>2. T!After(y, e) = Busy(y.rows, FALSE, y.rows)
    BY <1>5 DEF T!After, Busy
  <2> QED BY <2>1, <2>2 DEF Reached
<1>6. CASE e.event = "postByHand"
  <2>1. CASE y = Idle("none", FALSE, T!NoRows) \/ \E m \in BOOLEAN, r \in OrdinaryKinds : y = Idle("ordinary", m, r)
    <3>1. y.rows \in OrdinaryKinds BY <2>1 DEF Idle, OrdinaryKinds
    <3>2. T!OrdinaryRows(y.rows) \in OrdinaryKinds
      BY <3>1, OrdinaryRun DEF OrdinaryKinds, FullRows
    <3>3. T!After(y, e) = Idle("ordinary", TRUE, T!OrdinaryRows(y.rows))
      BY <1>6, <2>1 DEF T!After, Idle
    <3> QED BY <3>2, <3>3 DEF Reached
  <2>2. ASSUME NEW r \in OrdinaryKinds, y = Busy(r, FALSE, r)
        PROVE  Reached(T!After(y, e))
    <3>1. T!OrdinaryRows(r) \in FullRows
      BY OrdinaryRun DEF OrdinaryKinds, FullRows
    <3>2. T!After(y, e) = Busy(r, T!OrdinaryRows(r) # r, T!OrdinaryRows(r))
      BY <1>6, <2>2 DEF T!After, Busy
    <3>3. CASE T!OrdinaryRows(r) = r BY <3>2, <3>3 DEF Reached
    <3>4. CASE T!OrdinaryRows(r) # r BY <3>1, <3>2, <3>4 DEF Reached
    <3> QED BY <3>3, <3>4
  <2>3. ASSUME NEW n \in OrdinaryKinds, NEW r \in FullRows, y = Busy(n, TRUE, r)
        PROVE  Reached(T!After(y, e))
    <3>1. T!OrdinaryRows(r) = r BY OrdinaryRun DEF FullRows
    <3>2. T!After(y, e) = Busy(n, TRUE, r)
      BY <1>6, <2>3, <3>1 DEF T!After, Busy
    <3> QED BY <3>2 DEF Reached
  <2>4. y.product \in {"none", "ordinary"} BY <1>6 DEF T!Legal
  <2> QED BY <2>1, <2>2, <2>3, <2>4 DEF Reached, Idle
<1>7. CASE e.event = "jobStore"
  <2>1. y.reading BY <1>7 DEF T!Legal
  <2>2. y.rows \in OrdinaryKinds /\ y.seen \in OrdinaryKinds
    BY <2>1 DEF Reached, Idle, Busy, OrdinaryKinds, FullRows
  <2>3. T!StoredRows(y) \in OrdinaryKinds
    BY <2>2, OrdinaryRun DEF T!StoredRows, OrdinaryKinds, FullRows
  <2>4. T!After(y, e) = Idle("ordinary", TRUE, T!StoredRows(y))
    BY <1>7 DEF T!After, Idle
  <2> QED BY <2>3, <2>4 DEF Reached
<1> QED BY <1>1, <1>2, <1>3, <1>4, <1>5, <1>6, <1>7 DEF Events

\* What a job stores is all that is due from the postings stored now.
LEMMA StoredIsDue ==
  ASSUME NEW y, Reached(y), y.reading
  PROVE  y.rows \in OrdinaryKinds /\ T!StoredRows(y) = T!OrdinaryRows(y.rows)
<1>1. ASSUME NEW r \in OrdinaryKinds, y = Busy(r, FALSE, r)
      PROVE  y.rows \in OrdinaryKinds /\ T!StoredRows(y) = T!OrdinaryRows(y.rows)
  BY <1>1 DEF Busy, T!StoredRows
<1>2. ASSUME NEW n \in OrdinaryKinds, NEW r \in FullRows, y = Busy(n, TRUE, r)
      PROVE  y.rows \in OrdinaryKinds /\ T!StoredRows(y) = T!OrdinaryRows(y.rows)
  <2>1. T!OrdinaryRows(r) = r BY OrdinaryRun DEF FullRows
  <2> QED BY <1>2, <2>1 DEF Busy, T!StoredRows, OrdinaryKinds
<1> QED BY <1>1, <1>2 DEF Reached, Idle

\* What b's rule asks for, worked out for each kind of call.
LEMMA DueNet ==
  ASSUME NEW y, NEW e, e.event = "net"
  PROVE  /\ T!Divided(y, e) = FALSE /\ T!RestDue(y, e) = FALSE
         /\ T!CreditDue(y, e) = IF e.negative THEN 0 ELSE 7
         /\ T!ChargeDue(e) = IF e.negative THEN 5 ELSE 0
BY DEF T!Divided, T!RestDue, T!CreditDue, T!ChargeDue

LEMMA DueSplit ==
  ASSUME NEW y, NEW e, e.event = "split"
  PROVE  /\ T!Divided(y, e) = FALSE /\ T!RestDue(y, e) = FALSE
         /\ T!CreditDue(y, e) = IF e.earns THEN 7 ELSE 0
         /\ T!ChargeDue(e) = IF e.owes THEN 5 ELSE 0
BY DEF T!Divided, T!RestDue, T!CreditDue, T!ChargeDue

LEMMA DueWhole ==
  ASSUME NEW y, NEW e, e.event \in {"monthly", "postByHand", "jobStore"}, y.rows.early = FALSE
  PROVE  /\ T!Divided(y, e) = FALSE /\ T!RestDue(y, e) = FALSE
         /\ T!CreditDue(y, e) = 31 /\ T!ChargeDue(e) = 0
BY DEF T!Divided, T!RestDue, T!CreditDue, T!ChargeDue

\* The rule of b as plain numbers, once the four parts it asks for are known.
Asks(f, m, n, c, d, t) ==
  /\ f.creditDays1to24 = m
  /\ f.creditDays25to31 = n
  /\ f.creditDays1to31 = c
  /\ f.debitDays1to31 = d
  /\ f.other = 0
  /\ f.balance = t
  /\ f.amountChanged = FALSE

LEMMA ShallAsks ==
  ASSUME NEW y, NEW e, NEW f, NEW c \in {0, 7, 31}, NEW h \in {0, 5},
         T!Divided(y, e) = FALSE, T!RestDue(y, e) = FALSE,
         T!CreditDue(y, e) = c, T!ChargeDue(e) = h
  PROVE  T!Shall(y, e, f) = Asks(f, 0, 0, IF c = 0 THEN 0 ELSE 1, IF h = 0 THEN 0 ELSE 1, c - h)
<1>1. T!OneIf(T!Divided(y, e)) = 0 /\ T!OneIf(T!RestDue(y, e)) = 0 BY DEF T!OneIf
<1>2. T!OneIf(T!CreditDue(y, e) > 0) = IF c = 0 THEN 0 ELSE 1 BY DEF T!OneIf
<1>3. T!OneIf(T!ChargeDue(e) > 0) = IF h = 0 THEN 0 ELSE 1 BY DEF T!OneIf
<1>4. (24 * 0) + (7 * 0) + c - h = c - h OBVIOUS
<1>5. (24 * T!OneIf(T!Divided(y, e))) + (7 * T!OneIf(T!RestDue(y, e)))
        + T!CreditDue(y, e) - T!ChargeDue(e) = c - h
  BY <1>1, <1>4
<1> QED BY <1>1, <1>2, <1>3, <1>5 DEF T!Shall, Asks

LEMMA NetAsks ==
  ASSUME NEW y, NEW e, NEW f, e.event = "net"
  PROVE  /\ e.negative = TRUE => T!Shall(y, e, f) = Asks(f, 0, 0, 0, 1, -5)
         /\ e.negative = FALSE => T!Shall(y, e, f) = Asks(f, 0, 0, 1, 0, 7)
<1>1. ASSUME e.negative = TRUE PROVE T!Shall(y, e, f) = Asks(f, 0, 0, 0, 1, -5)
  <2>1. T!CreditDue(y, e) = 0 /\ T!ChargeDue(e) = 5 BY <1>1, DueNet
  <2>2. T!Shall(y, e, f) = Asks(f, 0, 0, 0, 1, 0 - 5) BY <2>1, DueNet, ShallAsks
  <2>3. 0 - 5 = -5 OBVIOUS
  <2> QED BY <2>2, <2>3
<1>2. ASSUME e.negative = FALSE PROVE T!Shall(y, e, f) = Asks(f, 0, 0, 1, 0, 7)
  <2>1. T!CreditDue(y, e) = 7 /\ T!ChargeDue(e) = 0 BY <1>2, DueNet
  <2>2. T!Shall(y, e, f) = Asks(f, 0, 0, 1, 0, 7 - 0) BY <2>1, DueNet, ShallAsks
  <2>3. 7 - 0 = 7 OBVIOUS
  <2> QED BY <2>2, <2>3
<1> QED BY <1>1, <1>2

LEMMA SplitAsks ==
  ASSUME NEW y, NEW e, NEW f, e.event = "split"
  PROVE  /\ e.earns = TRUE /\ e.owes = TRUE => T!Shall(y, e, f) = Asks(f, 0, 0, 1, 1, 2)
         /\ e.earns = TRUE /\ e.owes = FALSE => T!Shall(y, e, f) = Asks(f, 0, 0, 1, 0, 7)
         /\ e.earns = FALSE /\ e.owes = TRUE => T!Shall(y, e, f) = Asks(f, 0, 0, 0, 1, -5)
         /\ e.earns = FALSE /\ e.owes = FALSE => T!Shall(y, e, f) = Asks(f, 0, 0, 0, 0, 0)
<1>1. ASSUME e.earns = TRUE, e.owes = TRUE PROVE T!Shall(y, e, f) = Asks(f, 0, 0, 1, 1, 2)
  <2>1. T!CreditDue(y, e) = 7 /\ T!ChargeDue(e) = 5 BY <1>1, DueSplit
  <2>2. T!Shall(y, e, f) = Asks(f, 0, 0, 1, 1, 7 - 5) BY <2>1, DueSplit, ShallAsks
  <2>3. 7 - 5 = 2 OBVIOUS
  <2> QED BY <2>2, <2>3
<1>2. ASSUME e.earns = TRUE, e.owes = FALSE PROVE T!Shall(y, e, f) = Asks(f, 0, 0, 1, 0, 7)
  <2>1. T!CreditDue(y, e) = 7 /\ T!ChargeDue(e) = 0 BY <1>2, DueSplit
  <2>2. T!Shall(y, e, f) = Asks(f, 0, 0, 1, 0, 7 - 0) BY <2>1, DueSplit, ShallAsks
  <2>3. 7 - 0 = 7 OBVIOUS
  <2> QED BY <2>2, <2>3
<1>3. ASSUME e.earns = FALSE, e.owes = TRUE PROVE T!Shall(y, e, f) = Asks(f, 0, 0, 0, 1, -5)
  <2>1. T!CreditDue(y, e) = 0 /\ T!ChargeDue(e) = 5 BY <1>3, DueSplit
  <2>2. T!Shall(y, e, f) = Asks(f, 0, 0, 0, 1, 0 - 5) BY <2>1, DueSplit, ShallAsks
  <2>3. 0 - 5 = -5 OBVIOUS
  <2> QED BY <2>2, <2>3
<1>4. ASSUME e.earns = FALSE, e.owes = FALSE PROVE T!Shall(y, e, f) = Asks(f, 0, 0, 0, 0, 0)
  <2>1. T!CreditDue(y, e) = 0 /\ T!ChargeDue(e) = 0 BY <1>4, DueSplit
  <2>2. T!Shall(y, e, f) = Asks(f, 0, 0, 0, 0, 0 - 0) BY <2>1, DueSplit, ShallAsks
  <2>3. 0 - 0 = 0 OBVIOUS
  <2> QED BY <2>2, <2>3
<1> QED BY <1>1, <1>2, <1>3, <1>4

LEMMA WholeAsks ==
  ASSUME NEW y, NEW e, NEW f, e.event \in {"monthly", "postByHand", "jobStore"}, y.rows.early = FALSE
  PROVE  T!Shall(y, e, f) = Asks(f, 0, 0, 1, 0, 31)
<1>1. T!Shall(y, e, f) = Asks(f, 0, 0, 1, 0, 31 - 0) BY DueWhole, ShallAsks
<1>2. 31 - 0 = 31 OBVIOUS
<1> QED BY <1>1, <1>2

\* The numbers b counts for each set of live postings.
Counts(m, n, c, d, t) ==
  [creditDays1to24 |-> m, creditDays25to31 |-> n, creditDays1to31 |-> c,
   debitDays1to31 |-> d, other |-> 0, balance |-> t, amountChanged |-> FALSE]

LEMMA OneIfEach ==
  /\ T!OneIf(TRUE) = 1 /\ T!OneIf(FALSE) = 0
  /\ T!OneIf(0 > 0) = 0 /\ T!OneIf(5 > 0) = 1 /\ T!OneIf(7 > 0) = 1 /\ T!OneIf(31 > 0) = 1
BY DEF T!OneIf

LEMMA CountEach ==
  /\ T!Counted(T!NoRows) = Counts(0, 0, 0, 0, 0)
  /\ T!Counted(RowsEarly) = Counts(1, 0, 0, 0, 24)
  /\ T!Counted(RowsBoth) = Counts(1, 1, 0, 0, 31)
  /\ T!Counted(RowsWhole) = Counts(0, 0, 1, 0, 31)
  /\ T!Counted(T!NetRows(TRUE)) = Counts(0, 0, 0, 1, -5)
  /\ T!Counted(T!NetRows(FALSE)) = Counts(0, 0, 1, 0, 7)
  /\ T!Counted(T!SplitRows(TRUE, TRUE)) = Counts(0, 0, 1, 1, 2)
  /\ T!Counted(T!SplitRows(TRUE, FALSE)) = Counts(0, 0, 1, 0, 7)
  /\ T!Counted(T!SplitRows(FALSE, TRUE)) = Counts(0, 0, 0, 1, -5)
  /\ T!Counted(T!SplitRows(FALSE, FALSE)) = Counts(0, 0, 0, 0, 0)
<1>1. T!Counted(T!NoRows) = Counts(0, 0, 0, 0, 0)
  <2>1. /\ T!NoRows.early = FALSE /\ T!NoRows.late = FALSE
        /\ T!NoRows.credit = 0 /\ T!NoRows.charge = 0
    BY DEF T!NoRows
  <2>2. (24 * 0) + (7 * 0) + 0 - 0 = 0 OBVIOUS
  <2> QED BY <2>1, <2>2, OneIfEach DEF T!Counted, Counts
<1>2. T!Counted(RowsEarly) = Counts(1, 0, 0, 0, 24)
  <2>1. /\ RowsEarly.early = TRUE /\ RowsEarly.late = FALSE
        /\ RowsEarly.credit = 0 /\ RowsEarly.charge = 0
    BY DEF RowsEarly
  <2>2. (24 * 1) + (7 * 0) + 0 - 0 = 24 OBVIOUS
  <2> QED BY <2>1, <2>2, OneIfEach DEF T!Counted, Counts
<1>3. T!Counted(RowsBoth) = Counts(1, 1, 0, 0, 31)
  <2>1. /\ RowsBoth.early = TRUE /\ RowsBoth.late = TRUE
        /\ RowsBoth.credit = 0 /\ RowsBoth.charge = 0
    BY DEF RowsBoth
  <2>2. (24 * 1) + (7 * 1) + 0 - 0 = 31 OBVIOUS
  <2> QED BY <2>1, <2>2, OneIfEach DEF T!Counted, Counts
<1>4. T!Counted(RowsWhole) = Counts(0, 0, 1, 0, 31)
  <2>1. /\ RowsWhole.early = FALSE /\ RowsWhole.late = FALSE
        /\ RowsWhole.credit = 31 /\ RowsWhole.charge = 0
    BY DEF RowsWhole
  <2>2. (24 * 0) + (7 * 0) + 31 - 0 = 31 OBVIOUS
  <2> QED BY <2>1, <2>2, OneIfEach DEF T!Counted, Counts
<1>5. T!Counted(T!NetRows(TRUE)) = Counts(0, 0, 0, 1, -5)
  <2>1. /\ T!NetRows(TRUE).early = FALSE /\ T!NetRows(TRUE).late = FALSE
        /\ T!NetRows(TRUE).credit = 0 /\ T!NetRows(TRUE).charge = 5
    BY DEF T!NetRows
  <2>2. (24 * 0) + (7 * 0) + 0 - 5 = -5 OBVIOUS
  <2> QED BY <2>1, <2>2, OneIfEach DEF T!Counted, Counts
<1>6. T!Counted(T!NetRows(FALSE)) = Counts(0, 0, 1, 0, 7)
  <2>1. /\ T!NetRows(FALSE).early = FALSE /\ T!NetRows(FALSE).late = FALSE
        /\ T!NetRows(FALSE).credit = 7 /\ T!NetRows(FALSE).charge = 0
    BY DEF T!NetRows
  <2>2. (24 * 0) + (7 * 0) + 7 - 0 = 7 OBVIOUS
  <2> QED BY <2>1, <2>2, OneIfEach DEF T!Counted, Counts
<1>7. T!Counted(T!SplitRows(TRUE, TRUE)) = Counts(0, 0, 1, 1, 2)
  <2>1. /\ T!SplitRows(TRUE, TRUE).early = FALSE /\ T!SplitRows(TRUE, TRUE).late = FALSE
        /\ T!SplitRows(TRUE, TRUE).credit = 7 /\ T!SplitRows(TRUE, TRUE).charge = 5
    BY DEF T!SplitRows
  <2>2. (24 * 0) + (7 * 0) + 7 - 5 = 2 OBVIOUS
  <2> QED BY <2>1, <2>2, OneIfEach DEF T!Counted, Counts
<1>8. T!Counted(T!SplitRows(TRUE, FALSE)) = Counts(0, 0, 1, 0, 7)
  <2>1. /\ T!SplitRows(TRUE, FALSE).early = FALSE /\ T!SplitRows(TRUE, FALSE).late = FALSE
        /\ T!SplitRows(TRUE, FALSE).credit = 7 /\ T!SplitRows(TRUE, FALSE).charge = 0
    BY DEF T!SplitRows
  <2>2. (24 * 0) + (7 * 0) + 7 - 0 = 7 OBVIOUS
  <2> QED BY <2>1, <2>2, OneIfEach DEF T!Counted, Counts
<1>9. T!Counted(T!SplitRows(FALSE, TRUE)) = Counts(0, 0, 0, 1, -5)
  <2>1. /\ T!SplitRows(FALSE, TRUE).early = FALSE /\ T!SplitRows(FALSE, TRUE).late = FALSE
        /\ T!SplitRows(FALSE, TRUE).credit = 0 /\ T!SplitRows(FALSE, TRUE).charge = 5
    BY DEF T!SplitRows
  <2>2. (24 * 0) + (7 * 0) + 0 - 5 = -5 OBVIOUS
  <2> QED BY <2>1, <2>2, OneIfEach DEF T!Counted, Counts
<1>10. T!Counted(T!SplitRows(FALSE, FALSE)) = Counts(0, 0, 0, 0, 0)
  <2>1. /\ T!SplitRows(FALSE, FALSE).early = FALSE /\ T!SplitRows(FALSE, FALSE).late = FALSE
        /\ T!SplitRows(FALSE, FALSE).credit = 0 /\ T!SplitRows(FALSE, FALSE).charge = 0
    BY DEF T!SplitRows
  <2>2. (24 * 0) + (7 * 0) + 0 - 0 = 0 OBVIOUS
  <2> QED BY <2>1, <2>2, OneIfEach DEF T!Counted, Counts
<1> QED BY <1>1, <1>2, <1>3, <1>4, <1>5, <1>6, <1>7, <1>8, <1>9, <1>10

LEMMA CountsAsks ==
  ASSUME NEW m, NEW n, NEW c, NEW d, NEW t
  PROVE  Asks(Counts(m, n, c, d, t), m, n, c, d, t)
BY DEF Asks, Counts

\* In every reached state the rule holds of the model's effect.
LEMMA RuleReached ==
  ASSUME NEW y, Reached(y)
  PROVE  RuleAt(y)
<1> SUFFICES ASSUME NEW e \in Events, T!Legal(y, e), T!When(e)
             PROVE  T!Shall(y, e, T!Effect(y, e))
  BY DEF RuleAt
<1>1. CASE e.event = "manual"
  <2>1. T!Effect(y, e) = T!Counted(RowsEarly)
    BY <1>1 DEF T!Effect, T!After, RowsEarly
  <2>2. /\ T!Divided(y, e) = TRUE /\ T!RestDue(y, e) = FALSE
        /\ T!CreditDue(y, e) = 0 /\ T!ChargeDue(e) = 0
    BY <1>1 DEF T!Divided, T!RestDue, T!CreditDue, T!ChargeDue
  <2>3. (24 * 1) + (7 * 0) + 0 - 0 = 24 OBVIOUS
  <2> QED BY <2>1, <2>2, <2>3, OneIfEach, CountEach DEF Counts, T!Shall
<1>2. CASE e.event = "net"
  <2>1. T!Effect(y, e) = T!Counted(T!NetRows(e.negative))
    BY <1>2 DEF T!Effect, T!After
  <2>2. e.negative \in BOOLEAN BY <1>2 DEF Events
  <2>3. CASE e.negative = TRUE
    BY <1>2, <2>1, <2>3, NetAsks, CountEach, CountsAsks
  <2>4. CASE e.negative = FALSE
    BY <1>2, <2>1, <2>4, NetAsks, CountEach, CountsAsks
  <2> QED BY <2>2, <2>3, <2>4
<1>3. CASE e.event = "split"
  <2>1. T!Effect(y, e) = T!Counted(T!SplitRows(e.earns, e.owes))
    BY <1>3 DEF T!Effect, T!After
  <2>2. e.earns \in BOOLEAN /\ e.owes \in BOOLEAN BY <1>3 DEF Events
  <2>3. CASE e.earns = TRUE /\ e.owes = TRUE
    BY <1>3, <2>1, <2>3, SplitAsks, CountEach, CountsAsks
  <2>4. CASE e.earns = TRUE /\ e.owes = FALSE
    BY <1>3, <2>1, <2>4, SplitAsks, CountEach, CountsAsks
  <2>5. CASE e.earns = FALSE /\ e.owes = TRUE
    BY <1>3, <2>1, <2>5, SplitAsks, CountEach, CountsAsks
  <2>6. CASE e.earns = FALSE /\ e.owes = FALSE
    BY <1>3, <2>1, <2>6, SplitAsks, CountEach, CountsAsks
  <2> QED BY <2>2, <2>3, <2>4, <2>5, <2>6
<1>4. CASE e.event \in {"monthly", "postByHand", "jobStore"}
  <2>1. y.rows \in OrdinaryKinds /\ T!Effect(y, e) = T!Counted(T!OrdinaryRows(y.rows))
    <3>1. CASE e.event = "jobStore"
      <4>1. y.reading BY <3>1 DEF T!Legal
      <4>2. T!Effect(y, e) = T!Counted(T!StoredRows(y)) BY <3>1 DEF T!Effect, T!After
      <4> QED BY <4>1, <4>2, StoredIsDue
    <3>2. CASE e.event \in {"monthly", "postByHand"}
      <4>1. y.product \in {"none", "ordinary"} BY <3>2 DEF T!Legal
      <4>2. y.rows \in OrdinaryKinds
        BY <4>1 DEF Reached, Idle, Busy, OrdinaryKinds, FullRows
      <4>3. T!Effect(y, e) = T!Counted(T!OrdinaryRows(y.rows)) BY <3>2 DEF T!Effect, T!After
      <4> QED BY <4>2, <4>3
    <3> QED BY <1>4, <3>1, <3>2
  <2>2. CASE y.rows = T!NoRows \/ y.rows = RowsWhole
    <3>1. T!Effect(y, e) = T!Counted(RowsWhole) BY <2>1, <2>2, OrdinaryRun
    <3>2. y.rows.early = FALSE BY <2>2 DEF T!NoRows, RowsWhole
    <3> QED BY <1>4, <3>1, <3>2, WholeAsks, CountEach, CountsAsks
  <2>3. CASE y.rows = RowsEarly \/ y.rows = RowsBoth
    <3>1. T!Effect(y, e) = T!Counted(RowsBoth) BY <2>1, <2>3, OrdinaryRun
    <3>2. y.rows.early = TRUE BY <2>3 DEF RowsEarly, RowsBoth
    <3> QED BY <1>4, <3>1, <3>2 DEF T!Counted, T!OneIf, RowsBoth, T!Shall, T!Divided, T!RestDue, T!CreditDue, T!ChargeDue
  <2> QED BY <2>1, <2>2, <2>3 DEF OrdinaryKinds, FullRows
<1> QED BY <1>1, <1>2, <1>3, <1>4 DEF T!When

THEOREM RuleProved == KeepsRule
<1>1. RuleInit => Reached(state) BY StartReached DEF RuleInit
<1>2. Reached(state) /\ [RuleNext]_state => Reached(state)'
  BY StepReached DEF RuleNext
<1>3. Reached(state) => RuleAt(state) BY RuleReached
<1> QED BY <1>1, <1>2, <1>3, PTL DEF KeepsRule, RuleSpec

\* Translation a's ledger of what b's operators leave.
LEMMA LedgerFacts ==
  /\ Ledger(T!NoRows) = F!NoPostings
  /\ Ledger(RowsEarly) = [F!NoPostings EXCEPT !.c24 = TRUE]
  /\ \A g \in BOOLEAN : Ledger(T!NetRows(g)) = F!PostedNet(g)
  /\ \A c, d \in BOOLEAN : Ledger(T!SplitRows(c, d)) = F!PostedSplit(c, d)
BY DEF Ledger, T!NoRows, RowsEarly, F!NoPostings, T!NetRows, T!SplitRows, F!PostedNet, F!PostedSplit

LEMMA LedgerRun ==
  ASSUME NEW r \in OrdinaryKinds
  PROVE  /\ F!PostedThroughMarch(Ledger(r)) = Ledger(T!OrdinaryRows(r))
         /\ (F!PostedThroughMarch(Ledger(r)) = Ledger(r)) = (T!OrdinaryRows(r) = r)
<1>1. CASE r = T!NoRows
  BY <1>1, OrdinaryRun DEF F!PostedThroughMarch, Ledger, T!NoRows, RowsWhole
<1>2. CASE r = RowsEarly
  BY <1>2, OrdinaryRun DEF F!PostedThroughMarch, Ledger, RowsEarly, RowsBoth
<1>3. CASE r = RowsBoth
  BY <1>3, OrdinaryRun DEF F!PostedThroughMarch, Ledger, RowsBoth
<1>4. CASE r = RowsWhole
  BY <1>4, OrdinaryRun DEF F!PostedThroughMarch, Ledger, RowsWhole
<1> QED BY <1>1, <1>2, <1>3, <1>4 DEF OrdinaryKinds, FullRows

\* From a reached state and its partner, each legal event leads to partners.
LEMMA StepPartner ==
  ASSUME NEW y, NEW e \in Events, Reached(y), T!Legal(y, e)
  PROVE  F!After(Partner(y), e) = Partner(T!After(y, e))
<1>1. CASE e.event = "manual"
  <2>1. y = Idle("none", FALSE, T!NoRows) BY <1>1 DEF Reached, T!Legal, Idle, Busy
  <2>2. T!After(y, e) = Idle("ordinary", FALSE, RowsEarly)
    BY <1>1 DEF T!After, Idle, RowsEarly
  <2> QED BY <1>1, <2>1, <2>2, LedgerFacts DEF Partner, Idle, F!After
<1>2. CASE e.event = "monthly"
  <2>1. \E p \in {"none", "ordinary"}, r \in OrdinaryKinds : y = Idle(p, FALSE, r)
    BY <1>2 DEF Reached, T!Legal, Idle, Busy, OrdinaryKinds
  <2>2. PICK p \in {"none", "ordinary"}, r \in OrdinaryKinds : y = Idle(p, FALSE, r)
    BY <2>1
  <2>3. T!After(y, e) = Idle("ordinary", FALSE, T!OrdinaryRows(r))
    BY <1>2, <2>2 DEF T!After, Idle
  <2> QED BY <1>2, <2>2, <2>3, LedgerRun DEF Partner, Idle, F!After
<1>3. CASE e.event = "net"
  <2>1. e.negative \in BOOLEAN BY <1>3 DEF Events
  <2>2. PICK p, r : y = Idle(p, FALSE, r)
    BY <1>3 DEF Reached, T!Legal, Idle, Busy
  <2>3. T!After(y, e) = Idle("net", FALSE, T!NetRows(e.negative))
    BY <1>3 DEF T!After, Idle
  <2> QED BY <1>3, <2>1, <2>2, <2>3, LedgerFacts DEF Partner, Idle, F!After
<1>4. CASE e.event = "split"
  <2>1. e.earns \in BOOLEAN /\ e.owes \in BOOLEAN BY <1>4 DEF Events
  <2>2. PICK p, r : y = Idle(p, FALSE, r)
    BY <1>4 DEF Reached, T!Legal, Idle, Busy
  <2>3. T!After(y, e) = Idle("split", FALSE, T!SplitRows(e.earns, e.owes))
    BY <1>4 DEF T!After, Idle
  <2> QED BY <1>4, <2>1, <2>2, <2>3, LedgerFacts DEF Partner, Idle, F!After
<1>5. CASE e.event = "jobRead"
  <2>1. T!After(y, e) = Busy(y.rows, FALSE, y.rows)
    BY <1>5 DEF T!After, Busy
  <2> QED BY <1>5, <2>1 DEF Partner, Busy, F!After
<1>6. CASE e.event = "postByHand"
  <2>1. y.product \in {"none", "ordinary"} BY <1>6 DEF T!Legal
  <2>2. y.rows \in OrdinaryKinds
    BY <2>1 DEF Reached, Idle, Busy, OrdinaryKinds, FullRows
  <2>3. y.reading \in BOOLEAN /\ y.raised \in BOOLEAN /\ (y.raised => y.reading)
    BY DEF Reached, Idle, Busy
  <2>4. T!After(y, e) =
          [product |-> "ordinary", april |-> TRUE, reading |-> y.reading,
           seen |-> y.seen,
           raised |-> y.raised \/ (y.reading /\ T!OrdinaryRows(y.rows) # y.rows),
           rows |-> T!OrdinaryRows(y.rows)]
    BY <1>6 DEF T!After
  <2>5. /\ F!PostedThroughMarch(Ledger(y.rows)) = Ledger(T!OrdinaryRows(y.rows))
        /\ (F!PostedThroughMarch(Ledger(y.rows)) = Ledger(y.rows)) = (T!OrdinaryRows(y.rows) = y.rows)
    BY <2>2, LedgerRun
  <2> DEFINE jobAfter == IF y.reading
                         THEN (IF y.raised \/ T!OrdinaryRows(y.rows) # y.rows THEN "stale" ELSE "current")
                         ELSE "none"
  <2>6. Partner(T!After(y, e)) =
          [kind |-> "ordinary", april |-> TRUE, ledger |-> Ledger(T!OrdinaryRows(y.rows)),
           job |-> jobAfter, seen |-> Ledger(y.seen)]
    <3>1. CASE y.reading = TRUE BY <2>3, <2>4, <3>1 DEF Partner
    <3>2. CASE y.reading = FALSE BY <2>3, <2>4, <3>2 DEF Partner
    <3> QED BY <2>3, <3>1, <3>2
  <2>7. /\ Partner(y).ledger = Ledger(y.rows)
        /\ Partner(y).job = IF y.reading THEN (IF y.raised THEN "stale" ELSE "current") ELSE "none"
    BY DEF Partner
  <2>8. (IF Partner(y).job = "current" /\ F!PostedThroughMarch(Partner(y).ledger) # Partner(y).ledger
         THEN "stale" ELSE Partner(y).job) = jobAfter
    BY <2>3, <2>5, <2>7
  <2>9. F!After(Partner(y), e) =
          [Partner(y) EXCEPT !.kind = "ordinary", !.april = TRUE,
             !.ledger = F!PostedThroughMarch(Partner(y).ledger),
             !.job = IF Partner(y).job = "current" /\ F!PostedThroughMarch(Partner(y).ledger) # Partner(y).ledger
                     THEN "stale" ELSE Partner(y).job]
    BY <1>6 DEF F!After
  <2>10. F!After(Partner(y), e) =
          [Partner(y) EXCEPT !.kind = "ordinary", !.april = TRUE,
             !.ledger = Ledger(T!OrdinaryRows(y.rows)), !.job = jobAfter]
    BY <2>5, <2>7, <2>8, <2>9
  <2> QED BY <2>6, <2>10 DEF Partner
<1>7. CASE e.event = "jobStore"
  <2>1. y.reading BY <1>7 DEF T!Legal
  <2>2. y.seen \in OrdinaryKinds /\ y.reading = TRUE /\ y.raised \in BOOLEAN
    BY <2>1 DEF Reached, Idle, Busy, OrdinaryKinds, FullRows
  <2>3. T!After(y, e) = Idle("ordinary", TRUE, T!StoredRows(y))
    BY <1>7 DEF T!After, Idle
  <2>4. F!StoredByJob(Partner(y)) = Ledger(T!StoredRows(y))
    BY <2>2, LedgerRun DEF F!StoredByJob, T!StoredRows, Partner
  <2>5. Partner(T!After(y, e)) =
          [kind |-> "ordinary", april |-> TRUE, ledger |-> Ledger(T!StoredRows(y)),
           job |-> "none", seen |-> F!NoPostings]
    BY <2>3, LedgerFacts DEF Partner, Idle
  <2>6. F!After(Partner(y), e) =
          [Partner(y) EXCEPT !.kind = "ordinary", !.april = TRUE,
             !.ledger = F!StoredByJob(Partner(y)), !.job = "none", !.seen = F!NoPostings]
    BY <1>7 DEF F!After
  <2>7. F!After(Partner(y), e) =
          [Partner(y) EXCEPT !.kind = "ordinary", !.april = TRUE,
             !.ledger = Ledger(T!StoredRows(y)), !.job = "none", !.seen = F!NoPostings]
    BY <2>4, <2>6
  <2> QED BY <2>5, <2>7 DEF Partner
<1> QED BY <1>1, <1>2, <1>3, <1>4, <1>5, <1>6, <1>7 DEF Events

\* At a reached state and its partner the same events are legal.
LEMMA SameLegal ==
  ASSUME NEW y, NEW e \in Events, Reached(y)
  PROVE  F!Legal(Partner(y), e) = T!Legal(y, e)
<1>1. y.reading \in BOOLEAN BY DEF Reached, Idle, Busy
<1> QED BY <1>1 DEF Events, F!Legal, T!Legal, Partner

\* The two translations count the same postings, with the same total.
TotalOf(k, l) ==
  Counts(F!One(l.c24), F!One(l.c25), F!One(l.c31), F!One(l.d31), F!BalanceOf(k, l))

LEMMA TotalEach ==
  ASSUME NEW k, NEW m \in BOOLEAN, NEW n \in BOOLEAN, NEW c \in BOOLEAN, NEW d \in BOOLEAN
  PROVE  TotalOf(k, [c24 |-> m, c25 |-> n, c31 |-> c, d31 |-> d]) =
           Counts(IF m THEN 1 ELSE 0, IF n THEN 1 ELSE 0, IF c THEN 1 ELSE 0, IF d THEN 1 ELSE 0,
                  IF k = "ordinary"
                  THEN (24 * (IF m THEN 1 ELSE 0)) + (7 * (IF n THEN 1 ELSE 0)) + (31 * (IF c THEN 1 ELSE 0))
                  ELSE (7 * (IF c THEN 1 ELSE 0)) - (5 * (IF d THEN 1 ELSE 0)))
<1>1. ASSUME NEW l, l = [c24 |-> m, c25 |-> n, c31 |-> c, d31 |-> d]
      PROVE  TotalOf(k, l) =
           Counts(IF m THEN 1 ELSE 0, IF n THEN 1 ELSE 0, IF c THEN 1 ELSE 0, IF d THEN 1 ELSE 0,
                  IF k = "ordinary"
                  THEN (24 * (IF m THEN 1 ELSE 0)) + (7 * (IF n THEN 1 ELSE 0)) + (31 * (IF c THEN 1 ELSE 0))
                  ELSE (7 * (IF c THEN 1 ELSE 0)) - (5 * (IF d THEN 1 ELSE 0)))
  <2>1. l.c24 = m /\ l.c25 = n /\ l.c31 = c /\ l.d31 = d BY <1>1
  <2> QED BY <2>1 DEF TotalOf, F!One, F!BalanceOf
<1> QED BY <1>1

LEMMA LedgerEach ==
  /\ Ledger(T!NoRows) = [c24 |-> FALSE, c25 |-> FALSE, c31 |-> FALSE, d31 |-> FALSE]
  /\ Ledger(RowsEarly) = [c24 |-> TRUE, c25 |-> FALSE, c31 |-> FALSE, d31 |-> FALSE]
  /\ Ledger(RowsBoth) = [c24 |-> TRUE, c25 |-> TRUE, c31 |-> FALSE, d31 |-> FALSE]
  /\ Ledger(RowsWhole) = [c24 |-> FALSE, c25 |-> FALSE, c31 |-> TRUE, d31 |-> FALSE]
  /\ \A g \in BOOLEAN : Ledger(T!NetRows(g)) = [c24 |-> FALSE, c25 |-> FALSE, c31 |-> ~g, d31 |-> g]
  /\ \A c, d \in BOOLEAN : Ledger(T!SplitRows(c, d)) = [c24 |-> FALSE, c25 |-> FALSE, c31 |-> c, d31 |-> d]
BY DEF Ledger, T!NoRows, RowsEarly, RowsBoth, RowsWhole, T!NetRows, T!SplitRows

LEMMA SameCount ==
  ASSUME NEW y, Reached(y)
  PROVE  T!Counted(y.rows) = TotalOf(y.product, Ledger(y.rows))
<1>1. CASE y.product = "ordinary"
  <2>1. y.rows \in OrdinaryKinds
    BY <1>1 DEF Reached, Idle, Busy, OrdinaryKinds, FullRows
  <2>2. CASE y.rows = T!NoRows
    BY <1>1, <2>2, CountEach, LedgerEach, TotalEach DEF Counts
  <2>3. CASE y.rows = RowsEarly
    BY <1>1, <2>3, CountEach, LedgerEach, TotalEach DEF Counts
  <2>4. CASE y.rows = RowsBoth
    BY <1>1, <2>4, CountEach, LedgerEach, TotalEach DEF Counts
  <2>5. CASE y.rows = RowsWhole
    BY <1>1, <2>5, CountEach, LedgerEach, TotalEach DEF Counts
  <2> QED BY <2>1, <2>2, <2>3, <2>4, <2>5 DEF OrdinaryKinds, FullRows
<1>2. CASE y = Idle("none", FALSE, T!NoRows)
  <2>1. y.product = "none" /\ y.rows = T!NoRows BY <1>2 DEF Idle
  <2> QED BY <2>1, CountEach, LedgerEach, TotalEach DEF Counts
<1>3. ASSUME NEW g \in BOOLEAN, y = Idle("net", FALSE, T!NetRows(g))
      PROVE  T!Counted(y.rows) = TotalOf(y.product, Ledger(y.rows))
  <2>1. y.product = "net" /\ y.rows = T!NetRows(g) BY <1>3 DEF Idle
  <2>2. TotalOf("net", Ledger(T!NetRows(g))) =
          IF g THEN Counts(0, 0, 0, 1, -5) ELSE Counts(0, 0, 1, 0, 7)
    BY LedgerEach, TotalEach DEF Counts
  <2>3. CASE g = TRUE BY <2>1, <2>2, <2>3, CountEach
  <2>4. CASE g = FALSE BY <2>1, <2>2, <2>4, CountEach
  <2> QED BY <2>3, <2>4
<1>4. ASSUME NEW c \in BOOLEAN, NEW d \in BOOLEAN, y = Idle("split", FALSE, T!SplitRows(c, d))
      PROVE  T!Counted(y.rows) = TotalOf(y.product, Ledger(y.rows))
  <2>1. y.product = "split" /\ y.rows = T!SplitRows(c, d) BY <1>4 DEF Idle
  <2>2. TotalOf("split", Ledger(T!SplitRows(c, d))) =
          Counts(0, 0, IF c THEN 1 ELSE 0, IF d THEN 1 ELSE 0,
                 (7 * (IF c THEN 1 ELSE 0)) - (5 * (IF d THEN 1 ELSE 0)))
    BY LedgerEach, TotalEach
  <2>3. CASE c = TRUE /\ d = TRUE BY <2>1, <2>2, <2>3, CountEach DEF Counts
  <2>4. CASE c = TRUE /\ d = FALSE BY <2>1, <2>2, <2>4, CountEach DEF Counts
  <2>5. CASE c = FALSE /\ d = TRUE BY <2>1, <2>2, <2>5, CountEach DEF Counts
  <2>6. CASE c = FALSE /\ d = FALSE BY <2>1, <2>2, <2>6, CountEach DEF Counts
  <2> QED BY <2>3, <2>4, <2>5, <2>6
<1> QED BY <1>1, <1>2, <1>3, <1>4 DEF Reached, Idle, Busy

LEMMA SameEffect ==
  ASSUME NEW y, NEW e \in Events, Reached(y), T!Legal(y, e)
  PROVE  F!Effect(Partner(y), e) = T!Effect(y, e)
<1>1. CASE e.event = "jobRead" BY <1>1 DEF F!Effect, T!Effect
<1>2. CASE e.event # "jobRead"
  <2>1. Reached(T!After(y, e)) BY StepReached
  <2>2. F!After(Partner(y), e) = Partner(T!After(y, e)) BY StepPartner
  <2>3. T!Effect(y, e) = TotalOf(T!After(y, e).product, Ledger(T!After(y, e).rows))
    BY <1>2, <2>1, SameCount DEF T!Effect
  <2>4. /\ Partner(T!After(y, e)).kind = T!After(y, e).product
        /\ Partner(T!After(y, e)).ledger = Ledger(T!After(y, e).rows)
    BY DEF Partner
  <2>5. F!Effect(Partner(y), e) =
          TotalOf(F!After(Partner(y), e).kind, F!After(Partner(y), e).ledger)
    BY <1>2 DEF F!Effect, TotalOf, Counts
  <2> QED BY <2>2, <2>3, <2>4, <2>5
<1> QED BY <1>1, <1>2

\* The two translations ask the same of any effect.
LEMMA SameShall ==
  ASSUME NEW y, NEW e \in Events, Reached(y), T!When(e), NEW f
  PROVE  F!Shall(Partner(y), e, f) = T!Shall(y, e, f)
<1>1. CASE e.event = "manual"
  BY <1>1 DEF F!Shall, F!DueAfter, F!Due, T!Shall, T!OneIf, T!Divided, T!RestDue, T!CreditDue, T!ChargeDue
<1>2. CASE e.event = "net"
  BY <1>2 DEF F!Shall, F!DueAfter, F!Due, T!Shall, T!OneIf, T!Divided, T!RestDue, T!CreditDue, T!ChargeDue
<1>3. CASE e.event = "split"
  <2>1. F!DueAfter(Partner(y), e) =
          F!Due(0, 0, F!One(e.earns), F!One(e.owes), 7 * F!One(e.earns) - 5 * F!One(e.owes))
    BY <1>3 DEF F!DueAfter
  <2>2. e.earns \in BOOLEAN /\ e.owes \in BOOLEAN BY <1>3 DEF Events
  <2>3. CASE e.earns = TRUE /\ e.owes = TRUE
    <3>1. F!DueAfter(Partner(y), e) = F!Due(0, 0, 1, 1, 7 * 1 - 5 * 1) BY <2>1, <2>3 DEF F!One
    <3>2. 7 * 1 - 5 * 1 = 2 OBVIOUS
    <3>3. F!Shall(Partner(y), e, f) = Asks(f, 0, 0, 1, 1, 2)
      BY <3>1, <3>2 DEF F!Shall, F!Due, Asks
    <3> QED BY <1>3, <2>3, <3>3, SplitAsks
  <2>4. CASE e.earns = TRUE /\ e.owes = FALSE
    <3>1. F!DueAfter(Partner(y), e) = F!Due(0, 0, 1, 0, 7 * 1 - 5 * 0) BY <2>1, <2>4 DEF F!One
    <3>2. 7 * 1 - 5 * 0 = 7 OBVIOUS
    <3>3. F!Shall(Partner(y), e, f) = Asks(f, 0, 0, 1, 0, 7)
      BY <3>1, <3>2 DEF F!Shall, F!Due, Asks
    <3> QED BY <1>3, <2>4, <3>3, SplitAsks
  <2>5. CASE e.earns = FALSE /\ e.owes = TRUE
    <3>1. F!DueAfter(Partner(y), e) = F!Due(0, 0, 0, 1, 7 * 0 - 5 * 1) BY <2>1, <2>5 DEF F!One
    <3>2. 7 * 0 - 5 * 1 = -5 OBVIOUS
    <3>3. F!Shall(Partner(y), e, f) = Asks(f, 0, 0, 0, 1, -5)
      BY <3>1, <3>2 DEF F!Shall, F!Due, Asks
    <3> QED BY <1>3, <2>5, <3>3, SplitAsks
  <2>6. CASE e.earns = FALSE /\ e.owes = FALSE
    <3>1. F!DueAfter(Partner(y), e) = F!Due(0, 0, 0, 0, 7 * 0 - 5 * 0) BY <2>1, <2>6 DEF F!One
    <3>2. 7 * 0 - 5 * 0 = 0 OBVIOUS
    <3>3. F!Shall(Partner(y), e, f) = Asks(f, 0, 0, 0, 0, 0)
      BY <3>1, <3>2 DEF F!Shall, F!Due, Asks
    <3> QED BY <1>3, <2>6, <3>3, SplitAsks
  <2> QED BY <2>2, <2>3, <2>4, <2>5, <2>6
<1>4. CASE e.event \in {"monthly", "postByHand", "jobStore"}
  <2>1. Partner(y).ledger.c24 = y.rows.early BY DEF Partner, Ledger
  <2> QED BY <1>4, <2>1 DEF F!Shall, F!DueAfter, F!Due, T!Shall, T!OneIf, T!Divided, T!RestDue, T!CreditDue, T!ChargeDue
<1> QED BY <1>1, <1>2, <1>3, <1>4 DEF T!When

\* At a reached state and its partner, the two give the same four answers.
LEMMA AgreePartner ==
  ASSUME NEW y, Reached(y)
  PROVE  AgreeAt(Partner(y), y)
<1> SUFFICES ASSUME NEW e \in Events
             PROVE  /\ F!Legal(Partner(y), e) = T!Legal(y, e)
                    /\ F!Legal(Partner(y), e) =>
                         /\ (F!When(e) /\ F!While(Partner(y), e)) = (T!When(e) /\ T!While(y, e))
                         /\ F!Effect(Partner(y), e) = T!Effect(y, e)
                         /\ (F!When(e) /\ F!While(Partner(y), e)) =>
                              \A f \in Effects(e) : F!Shall(Partner(y), e, f) = T!Shall(y, e, f)
  BY Zenon DEF AgreeAt
<1>1. F!Legal(Partner(y), e) = T!Legal(y, e) BY SameLegal
<1>2. (F!When(e) /\ F!While(Partner(y), e)) = (T!When(e) /\ T!While(y, e))
  BY DEF Events, F!When, F!While, T!When, T!While
<1>3. T!Legal(y, e) => F!Effect(Partner(y), e) = T!Effect(y, e) BY SameEffect
<1>4. T!When(e) => \A f \in Effects(e) : F!Shall(Partner(y), e, f) = T!Shall(y, e, f)
  BY SameShall
<1> QED BY <1>1, <1>2, <1>3, <1>4

Together(x, y) == Reached(y) /\ x = Partner(y)

THEOREM AgreementProved == Agrees
<1>1. AgreeInit => Together(first, other)
  <2>1. F!Start = Partner(T!Start)
    BY LedgerFacts DEF F!Start, T!Start, Partner
  <2> QED BY <2>1, StartReached DEF AgreeInit, Together
<1>2. Together(first, other) /\ [AgreeNext]_<<first, other>> => Together(first, other)'
  BY StepReached, StepPartner DEF AgreeNext, Together
<1>3. Together(first, other) => AgreeAt(first, other)
  BY AgreePartner DEF Together
<1> QED BY <1>1, <1>2, <1>3, PTL DEF Agrees, AgreeSpec
====
