---- MODULE c_proofs ----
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
\* The proofs of translation c: its model keeps the rule, and it agrees with a.
EXTENDS SpexStatements_c, TLAPS

\* ---------------------------------------------------------------------
\* The states c reaches.
\* ---------------------------------------------------------------------

Prods == {"none", "ord", "net", "split"}

TypeOK(y) ==
  y \in [prod : Prods, man : BOOLEAN, c124 : BOOLEAN, c2531 : BOOLEAN,
         c131 : BOOLEAN, d131 : BOOLEAN]

Inv(y) ==
  /\ TypeOK(y)
  /\ y.prod = "none" =>
       ~y.man /\ ~y.c124 /\ ~y.c2531 /\ ~y.c131 /\ ~y.d131
  /\ y.prod = "ord" =>
       /\ ~y.d131
       /\ y.man => (y.c124 /\ ~y.c131)
       /\ ~y.man => (~y.c124 /\ ~y.c2531 /\ y.c131)
  /\ y.prod = "net" =>
       ~y.man /\ ~y.c124 /\ ~y.c2531 /\ (y.c131 <=> ~y.d131)
  /\ y.prod = "split" =>
       ~y.man /\ ~y.c124 /\ ~y.c2531

LEMMA InitInv == Inv(T!Start)
BY DEF Inv, TypeOK, Prods, T!Start

LEMMA StepInv ==
  ASSUME NEW y, NEW e \in Events, Inv(y), T!Legal(y, e)
  PROVE  Inv(T!After(y, e))
<1>1. CASE e.event = "manual"
  BY <1>1 DEF Inv, TypeOK, Prods, T!After
<1>2. CASE e.event = "monthly"
  <2>1. y.prod \in {"none", "ord"} BY <1>2 DEF T!Legal
  <2> QED BY <1>2, <2>1 DEF Inv, TypeOK, Prods, T!After
<1>3. CASE e.event = "net"
  <2>1. y.prod \in {"none", "net"} BY <1>3 DEF T!Legal
  <2>2. e.negative \in BOOLEAN BY <1>3 DEF Events
  <2> QED BY <1>3, <2>1, <2>2 DEF Inv, TypeOK, Prods, T!After
<1>4. CASE e.event = "split"
  <2>1. y.prod \in {"none", "split"} BY <1>4 DEF T!Legal
  <2>2. e.earns \in BOOLEAN /\ e.owes \in BOOLEAN BY <1>4 DEF Events
  <2> QED BY <1>4, <2>1, <2>2 DEF Inv, TypeOK, Prods, T!After
<1> QED BY <1>1, <1>2, <1>3, <1>4 DEF Events

LEMMA RuleInv ==
  ASSUME NEW y, Inv(y)
  PROVE  RuleAt(y)
<1> SUFFICES ASSUME NEW e \in Events, T!Legal(y, e)
             PROVE  T!Shall(y, e, T!Effect(y, e))
  BY DEF RuleAt
<1>1. CASE e.event = "manual"
  <2>1. /\ T!After(y, e).prod = "ord" /\ T!After(y, e).c124 = TRUE
        /\ T!After(y, e).c2531 = FALSE /\ T!After(y, e).c131 = FALSE
        /\ T!After(y, e).d131 = FALSE
    BY <1>1 DEF T!After
  <2>2. T!Effect(y, e) = [creditDays1to24 |-> 1, creditDays25to31 |-> 0,
                          creditDays1to31 |-> 0, debitDays1to31 |-> 0, other |-> 0,
                          balance |-> 24, amountChanged |-> FALSE]
    BY <2>1 DEF T!Effect, T!B2I, T!C131Amt
  <2> QED BY <1>1, <2>2 DEF T!Shall, T!Expect
<1>2. CASE e.event = "monthly"
  <2>1. y.prod \in {"none", "ord"} BY <1>2 DEF T!Legal
  <2>2. CASE y.man
    <3>1. y.c124 = TRUE /\ y.c2531 \in BOOLEAN /\ y.c131 = FALSE /\ y.d131 = FALSE
      BY <2>1, <2>2 DEF Inv, TypeOK
    <3>2. /\ T!After(y, e).prod = "ord" /\ T!After(y, e).c124 = TRUE
          /\ T!After(y, e).c2531 = TRUE /\ T!After(y, e).c131 = FALSE
          /\ T!After(y, e).d131 = FALSE
      BY <1>2, <2>2, <3>1 DEF T!After, Inv, TypeOK
    <3>3. T!Effect(y, e) = [creditDays1to24 |-> 1, creditDays25to31 |-> 1,
                            creditDays1to31 |-> 0, debitDays1to31 |-> 0, other |-> 0,
                            balance |-> 31, amountChanged |-> FALSE]
      BY <3>2 DEF T!Effect, T!B2I, T!C131Amt
    <3> QED BY <1>2, <2>2, <3>1, <3>3 DEF T!Shall, T!Expect
  <2>3. CASE ~y.man
    <3>1. y.c124 = FALSE /\ y.c2531 = FALSE /\ y.d131 = FALSE
      BY <2>1, <2>3 DEF Inv, TypeOK
    <3>2. /\ T!After(y, e).prod = "ord" /\ T!After(y, e).c124 = FALSE
          /\ T!After(y, e).c2531 = FALSE /\ T!After(y, e).c131 = TRUE
          /\ T!After(y, e).d131 = FALSE
      BY <1>2, <2>3, <3>1 DEF T!After, Inv, TypeOK
    <3>3. T!Effect(y, e) = [creditDays1to24 |-> 0, creditDays25to31 |-> 0,
                            creditDays1to31 |-> 1, debitDays1to31 |-> 0, other |-> 0,
                            balance |-> 31, amountChanged |-> FALSE]
      BY <3>2 DEF T!Effect, T!B2I, T!C131Amt
    <3> QED BY <1>2, <2>3, <3>3 DEF T!Shall, T!Expect
  <2> QED BY <2>2, <2>3
<1>3. CASE e.event = "net"
  <2>1. y.prod \in {"none", "net"} BY <1>3 DEF T!Legal
  <2>2. y.c124 = FALSE /\ y.c2531 = FALSE BY <2>1 DEF Inv, TypeOK
  <2>3. /\ T!After(y, e).prod = "net" /\ T!After(y, e).c124 = FALSE
        /\ T!After(y, e).c2531 = FALSE /\ T!After(y, e).c131 = ~e.negative
        /\ T!After(y, e).d131 = e.negative
    BY <1>3, <2>2 DEF T!After, Inv, TypeOK
  <2>4. CASE e.negative
    <3>1. T!Effect(y, e) = [creditDays1to24 |-> 0, creditDays25to31 |-> 0,
                            creditDays1to31 |-> 0, debitDays1to31 |-> 1, other |-> 0,
                            balance |-> -5, amountChanged |-> FALSE]
      BY <2>3, <2>4 DEF T!Effect, T!B2I, T!C131Amt
    <3> QED BY <1>3, <2>4, <3>1 DEF T!Shall, T!Expect
  <2>5. CASE ~e.negative
    <3>1. T!Effect(y, e) = [creditDays1to24 |-> 0, creditDays25to31 |-> 0,
                            creditDays1to31 |-> 1, debitDays1to31 |-> 0, other |-> 0,
                            balance |-> 7, amountChanged |-> FALSE]
      BY <2>3, <2>5 DEF T!Effect, T!B2I, T!C131Amt
    <3> QED BY <1>3, <2>5, <3>1 DEF T!Shall, T!Expect
  <2> QED BY <2>4, <2>5
<1>4. CASE e.event = "split"
  <2>1. y.prod \in {"none", "split"} BY <1>4 DEF T!Legal
  <2>2. y.c124 = FALSE /\ y.c2531 = FALSE BY <2>1 DEF Inv, TypeOK
  <2>3. /\ T!After(y, e).prod = "split" /\ T!After(y, e).c124 = FALSE
        /\ T!After(y, e).c2531 = FALSE /\ T!After(y, e).c131 = e.earns
        /\ T!After(y, e).d131 = e.owes
    BY <1>4, <2>2 DEF T!After, Inv, TypeOK
  <2>4. T!Effect(y, e) = [creditDays1to24 |-> 0, creditDays25to31 |-> 0,
                          creditDays1to31 |-> T!B2I(e.earns),
                          debitDays1to31 |-> T!B2I(e.owes), other |-> 0,
                          balance |-> T!B2I(e.earns) * 7 - T!B2I(e.owes) * 5,
                          amountChanged |-> FALSE]
    BY <2>3 DEF T!Effect, T!B2I, T!C131Amt
  <2> QED BY <1>4, <2>4 DEF T!Shall, T!Expect
<1> QED BY <1>1, <1>2, <1>3, <1>4 DEF Events

THEOREM RuleProved == KeepsRule
<1>1. RuleInit => Inv(state) BY InitInv DEF RuleInit
<1>2. Inv(state) /\ [RuleNext]_state => Inv(state)'
  BY StepInv DEF RuleNext
<1>3. Inv(state) => RuleAt(state) BY RuleInv
<1> QED BY <1>1, <1>2, <1>3, PTL DEF KeepsRule, RuleSpec

\* ---------------------------------------------------------------------
\* Agreement with a.
\* ---------------------------------------------------------------------

\* a's product name for c's.
PM(p) == IF p = "ord" THEN "ordinary" ELSE p

\* a's empty slot and live row.
NR == F!NoRow
LR(amt) == F!LiveRow(amt)

\* a's row for a bucket c holds as a truth value.
Row(b, amt) == IF b THEN LR(amt) ELSE NR

\* A function on a's four slots with the four given rows.
Slots4(t, r1, r2, r3, r4) ==
  /\ DOMAIN t = F!Slots
  /\ t["c24"] = r1
  /\ t["c25"] = r2
  /\ t["c31"] = r3
  /\ t["d31"] = r4

\* a's state x and c's state y hold the same product, manual flag and rows.
Same(x, y) ==
  /\ Inv(y)
  /\ x.product = PM(y.prod)
  /\ x.manual = y.man
  /\ Slots4(x.slots, Row(y.c124, 24), Row(y.c2531, 7),
            Row(y.c131, T!C131Amt(y.prod)), Row(y.d131, -5))

LEMMA RowFacts ==
  /\ NR.live = FALSE
  /\ NR.amt = 0
  /\ \A amt : LR(amt).live = TRUE /\ LR(amt).amt = amt
  /\ \A amt : LR(amt) # NR
BY DEF NR, LR, F!NoRow, F!LiveRow

LEMMA ExSlots ==
  ASSUME NEW t, NEW r1, NEW r2, NEW r3, NEW r4, NEW v, Slots4(t, r1, r2, r3, r4)
  PROVE  /\ Slots4([t EXCEPT !["c24"] = v], v, r2, r3, r4)
         /\ Slots4([t EXCEPT !["c25"] = v], r1, v, r3, r4)
         /\ Slots4([t EXCEPT !["c31"] = v], r1, r2, v, r4)
         /\ Slots4([t EXCEPT !["d31"] = v], r1, r2, r3, v)
BY DEF Slots4, F!Slots

LEMMA InitSame == Same(F!Start, T!Start)
BY InitInv DEF Same, PM, Row, Slots4, F!Start, T!Start, F!Slots, NR, LR, F!NoRow, T!C131Amt

LEMMA LegalSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y)
  PROVE  F!Legal(x, e) = T!Legal(y, e)
BY DEF Same, Inv, TypeOK, Prods, PM, Events, F!Legal, T!Legal

\* a's untyped posting: an existing row of the same amount is kept, none
\* found posts a new row, a differing one is replaced.
LEMMA PUKeep ==
  ASSUME NEW t, NEW span, NEW amt, F!UntypedFound(t, span) # "none",
         t[F!UntypedFound(t, span)].amt = amt
  PROVE  F!PostUntyped(t, span, amt) = t
BY DEF F!PostUntyped

LEMMA PUNew ==
  ASSUME NEW t, NEW span, NEW amt, F!UntypedFound(t, span) = "none"
  PROVE  F!PostUntyped(t, span, amt) = [t EXCEPT ![F!SlotOf(span, amt)] = LR(amt)]
BY DEF F!PostUntyped, LR

LEMMA PURep ==
  ASSUME NEW t, NEW span, NEW amt, F!UntypedFound(t, span) # "none",
         t[F!UntypedFound(t, span)].amt # amt
  PROVE  F!PostUntyped(t, span, amt) =
           [[t EXCEPT ![F!UntypedFound(t, span)] = NR] EXCEPT ![F!SlotOf(span, amt)] = LR(amt)]
BY DEF F!PostUntyped, LR, NR

\* a's typed credit posting on a split account.
LEMMA SplitCredit ==
  ASSUME NEW t, NEW r4, NEW b \in BOOLEAN, NEW c \in BOOLEAN,
         Slots4(t, NR, NR, Row(b, 7), r4)
  PROVE  Slots4(F!PostTyped(t, FALSE, IF c THEN 7 ELSE 0), NR, NR, Row(c, 7), r4)
<1>1. CASE b /\ c
  <2>1. F!TypedFound(t, FALSE) = "c31" BY <1>1, RowFacts DEF F!TypedFound, Slots4, Row
  <2>2. F!PostTyped(t, FALSE, 7) = t BY <1>1, <2>1, RowFacts DEF F!PostTyped, Slots4, Row
  <2> QED BY <1>1, <2>2 DEF Row
<1>2. CASE b /\ ~c
  <2>1. F!TypedFound(t, FALSE) = "c31" BY <1>2, RowFacts DEF F!TypedFound, Slots4, Row
  <2>2. F!PostTyped(t, FALSE, 0) = [t EXCEPT !["c31"] = NR]
    BY <1>2, <2>1, RowFacts DEF F!PostTyped, Slots4, Row, NR
  <2> QED BY <1>2, <2>2, ExSlots DEF Row
<1>3. CASE ~b /\ c
  <2>1. F!TypedFound(t, FALSE) = "none" BY <1>3, RowFacts DEF F!TypedFound, Slots4, Row
  <2>2. F!PostTyped(t, FALSE, 7) = [t EXCEPT !["c31"] = LR(7)]
    BY <1>3, <2>1, RowFacts DEF F!PostTyped, F!SlotOf, Slots4, Row, LR
  <2> QED BY <1>3, <2>2, ExSlots DEF Row
<1>4. CASE ~b /\ ~c
  <2>1. F!TypedFound(t, FALSE) = "none" BY <1>4, RowFacts DEF F!TypedFound, Slots4, Row
  <2>2. F!PostTyped(t, FALSE, 0) = t BY <1>4, <2>1 DEF F!PostTyped
  <2> QED BY <1>4, <2>2 DEF Row
<1> QED BY <1>1, <1>2, <1>3, <1>4

\* a's typed overdraft posting on a split account.
LEMMA SplitDebit ==
  ASSUME NEW t, NEW r3, NEW b \in BOOLEAN, NEW c \in BOOLEAN,
         Slots4(t, NR, NR, r3, Row(b, -5))
  PROVE  Slots4(F!PostTyped(t, TRUE, IF c THEN -5 ELSE 0), NR, NR, r3, Row(c, -5))
<1>1. CASE b /\ c
  <2>1. F!TypedFound(t, TRUE) = "d31" BY <1>1, RowFacts DEF F!TypedFound, Slots4, Row
  <2>2. F!PostTyped(t, TRUE, -5) = t BY <1>1, <2>1, RowFacts DEF F!PostTyped, Slots4, Row
  <2> QED BY <1>1, <2>2 DEF Row
<1>2. CASE b /\ ~c
  <2>1. F!TypedFound(t, TRUE) = "d31" BY <1>2, RowFacts DEF F!TypedFound, Slots4, Row
  <2>2. F!PostTyped(t, TRUE, 0) = [t EXCEPT !["d31"] = NR]
    BY <1>2, <2>1, RowFacts DEF F!PostTyped, Slots4, Row, NR
  <2> QED BY <1>2, <2>2, ExSlots DEF Row
<1>3. CASE ~b /\ c
  <2>1. F!TypedFound(t, TRUE) = "none" BY <1>3, RowFacts DEF F!TypedFound, Slots4, Row
  <2>2. F!PostTyped(t, TRUE, -5) = [t EXCEPT !["d31"] = LR(-5)]
    BY <1>3, <2>1, RowFacts DEF F!PostTyped, F!SlotOf, Slots4, Row, LR
  <2> QED BY <1>3, <2>2, ExSlots DEF Row
<1>4. CASE ~b /\ ~c
  <2>1. F!TypedFound(t, TRUE) = "none" BY <1>4, RowFacts DEF F!TypedFound, Slots4, Row
  <2>2. F!PostTyped(t, TRUE, 0) = t BY <1>4, <2>1 DEF F!PostTyped
  <2> QED BY <1>4, <2>2 DEF Row
<1> QED BY <1>1, <1>2, <1>3, <1>4

LEMMA StepSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y), T!Legal(y, e)
  PROVE  Same(F!After(x, e), T!After(y, e))
<1>0. Inv(T!After(y, e)) BY StepInv DEF Same
<1>1. CASE e.event = "manual"
  <2>1. y.prod = "none" /\ ~y.man /\ ~y.c124 /\ ~y.c2531 /\ ~y.c131 /\ ~y.d131
    BY <1>1 DEF T!Legal, Same, Inv
  <2>2. Slots4(x.slots, NR, NR, NR, NR) BY <2>1 DEF Same, Row
  <2>3. F!UntypedFound(x.slots, "1to24") = "none"
    BY <2>2, RowFacts DEF F!UntypedFound, Slots4
  <2>4. F!PostUntyped(x.slots, "1to24", 24) = [x.slots EXCEPT !["c24"] = LR(24)]
    BY <2>3, PUNew DEF F!SlotOf
  <2>5. Slots4(F!PostUntyped(x.slots, "1to24", 24), LR(24), NR, NR, NR)
    BY <2>2, <2>4, ExSlots
  <2>6. F!After(x, e) = [product |-> "ordinary", manual |-> TRUE,
                         slots |-> F!PostUntyped(x.slots, "1to24", 24)]
    BY <1>1 DEF F!After
  <2>7. T!After(y, e) = [prod |-> "ord", man |-> TRUE, c124 |-> TRUE,
                         c2531 |-> FALSE, c131 |-> FALSE, d131 |-> FALSE]
    BY <1>1 DEF T!After
  <2> QED BY <1>0, <2>5, <2>6, <2>7 DEF Same, PM, Row
<1>2. CASE e.event = "monthly"
  <2>1. y.prod \in {"none", "ord"} BY <1>2 DEF T!Legal
  <2>2. CASE y.man
    <3>1. y.prod = "ord" /\ y.c124 /\ ~y.c131 /\ ~y.d131 /\ y.c2531 \in BOOLEAN
      BY <2>1, <2>2 DEF Same, Inv, TypeOK
    <3>2. Slots4(x.slots, LR(24), Row(y.c2531, 7), NR, NR) BY <3>1 DEF Same, Row
    <3>3. x.manual = TRUE BY <2>2 DEF Same
    <3>4. F!UntypedFound(x.slots, "1to24") = "c24"
      BY <3>2, RowFacts DEF F!UntypedFound, Slots4
    <3>5. F!PostUntyped(x.slots, "1to24", 24) = x.slots
      BY <3>2, <3>4, RowFacts, PUKeep DEF Slots4
    <3>6. Slots4(F!PostUntyped(x.slots, "25to31", 7), LR(24), LR(7), NR, NR)
      <4>1. CASE y.c2531
        <5>1. F!UntypedFound(x.slots, "25to31") = "c25"
          BY <3>2, <4>1, RowFacts DEF F!UntypedFound, Slots4, Row
        <5>2. F!PostUntyped(x.slots, "25to31", 7) = x.slots
          BY <3>2, <4>1, <5>1, RowFacts, PUKeep DEF Slots4, Row
        <5> QED BY <3>2, <4>1, <5>2 DEF Row
      <4>2. CASE ~y.c2531
        <5>1. F!UntypedFound(x.slots, "25to31") = "none"
          BY <3>2, <4>2, RowFacts DEF F!UntypedFound, Slots4, Row
        <5>2. F!PostUntyped(x.slots, "25to31", 7) = [x.slots EXCEPT !["c25"] = LR(7)]
          BY <5>1, PUNew DEF F!SlotOf
        <5> QED BY <3>2, <5>2, ExSlots
      <4> QED BY <4>1, <4>2, <3>1
    <3>7. F!After(x, e) = [product |-> "ordinary", manual |-> TRUE,
                           slots |-> F!PostUntyped(x.slots, "25to31", 7)]
      BY <1>2, <3>3, <3>5 DEF F!After
    <3>8. T!After(y, e) = [prod |-> "ord", man |-> TRUE, c124 |-> TRUE,
                           c2531 |-> TRUE, c131 |-> FALSE, d131 |-> FALSE]
      BY <1>2, <2>2, <3>1 DEF T!After, Same, Inv, TypeOK
    <3> QED BY <1>0, <3>6, <3>7, <3>8 DEF Same, PM, Row
  <2>3. CASE ~y.man
    <3>1. ~y.c124 /\ ~y.c2531 /\ ~y.d131 BY <2>1, <2>3 DEF Same, Inv
    <3>2. x.manual = FALSE BY <2>3 DEF Same, Inv, TypeOK
    <3>3. F!After(x, e) = [product |-> "ordinary", manual |-> FALSE,
                           slots |-> F!PostUntyped(x.slots, "1to31", 31)]
      BY <1>2, <3>2 DEF F!After
    <3>4. T!After(y, e) = [prod |-> "ord", man |-> FALSE, c124 |-> FALSE,
                           c2531 |-> FALSE, c131 |-> TRUE, d131 |-> FALSE]
      BY <1>2, <2>3, <3>1 DEF T!After, Same, Inv, TypeOK
    <3>5. Slots4(F!PostUntyped(x.slots, "1to31", 31), NR, NR, LR(31), NR)
      <4>1. CASE y.prod = "none"
        <5>1. ~y.c131 BY <4>1 DEF Same, Inv
        <5>2. Slots4(x.slots, NR, NR, NR, NR) BY <3>1, <5>1 DEF Same, Row
        <5>3. F!UntypedFound(x.slots, "1to31") = "none"
          BY <5>2, RowFacts DEF F!UntypedFound, Slots4
        <5>4. F!PostUntyped(x.slots, "1to31", 31) = [x.slots EXCEPT !["c31"] = LR(31)]
          BY <5>3, PUNew DEF F!SlotOf
        <5> QED BY <5>2, <5>4, ExSlots
      <4>2. CASE y.prod = "ord"
        <5>1. y.c131 BY <4>2, <2>3 DEF Same, Inv
        <5>2. Slots4(x.slots, NR, NR, LR(31), NR) BY <3>1, <4>2, <5>1 DEF Same, Row, T!C131Amt
        <5>3. F!UntypedFound(x.slots, "1to31") = "c31"
          BY <5>2, RowFacts DEF F!UntypedFound, Slots4
        <5>4. F!PostUntyped(x.slots, "1to31", 31) = x.slots
          BY <5>2, <5>3, RowFacts, PUKeep DEF Slots4
        <5> QED BY <5>2, <5>4
      <4> QED BY <4>1, <4>2, <2>1
    <3> QED BY <1>0, <3>3, <3>4, <3>5 DEF Same, PM, Row, T!C131Amt
  <2> QED BY <2>2, <2>3
<1>3. CASE e.event = "net"
  <2>1. y.prod \in {"none", "net"} BY <1>3 DEF T!Legal
  <2>2. e.negative \in BOOLEAN BY <1>3 DEF Events
  <2>3. ~y.man /\ ~y.c124 /\ ~y.c2531 BY <2>1 DEF Same, Inv
  <2>4. x.manual = FALSE BY <2>3 DEF Same, Inv, TypeOK
  <2>5. F!After(x, e) = [product |-> "net", manual |-> FALSE,
                         slots |-> F!PostUntyped(x.slots, "1to31", IF e.negative THEN -5 ELSE 7)]
    BY <1>3, <2>4 DEF F!After
  <2>6. T!After(y, e) = [prod |-> "net", man |-> FALSE, c124 |-> FALSE,
                         c2531 |-> FALSE, c131 |-> ~e.negative, d131 |-> e.negative]
    BY <1>3, <2>3 DEF T!After, Same, Inv, TypeOK
  <2>7. Slots4(F!PostUntyped(x.slots, "1to31", IF e.negative THEN -5 ELSE 7), NR, NR,
               Row(~e.negative, 7), Row(e.negative, -5))
    <3>1. CASE y.prod = "none"
      <4>1. ~y.c131 /\ ~y.d131 BY <3>1 DEF Same, Inv
      <4>2. Slots4(x.slots, NR, NR, NR, NR) BY <2>3, <4>1 DEF Same, Row
      <4>3. F!UntypedFound(x.slots, "1to31") = "none"
        BY <4>2, RowFacts DEF F!UntypedFound, Slots4
      <4>4. CASE e.negative
        <5>1. F!PostUntyped(x.slots, "1to31", IF e.negative THEN -5 ELSE 7) = [x.slots EXCEPT !["d31"] = LR(-5)]
          BY <4>3, <4>4, PUNew DEF F!SlotOf
        <5> QED BY <4>2, <4>4, <5>1, ExSlots DEF Row
      <4>5. CASE ~e.negative
        <5>1. F!PostUntyped(x.slots, "1to31", IF e.negative THEN -5 ELSE 7) = [x.slots EXCEPT !["c31"] = LR(7)]
          BY <4>3, <4>5, PUNew DEF F!SlotOf
        <5> QED BY <4>2, <4>5, <5>1, ExSlots DEF Row
      <4> QED BY <4>4, <4>5
    <3>2. CASE y.prod = "net" /\ y.c131
      <4>1. ~y.d131 BY <3>2 DEF Same, Inv, TypeOK
      <4>2. Slots4(x.slots, NR, NR, LR(7), NR) BY <2>3, <3>2, <4>1 DEF Same, Row, T!C131Amt
      <4>3. F!UntypedFound(x.slots, "1to31") = "c31"
        BY <4>2, RowFacts DEF F!UntypedFound, Slots4
      <4>4. CASE e.negative
        <5>1. F!PostUntyped(x.slots, "1to31", IF e.negative THEN -5 ELSE 7) =
                [[x.slots EXCEPT !["c31"] = NR] EXCEPT !["d31"] = LR(-5)]
          BY <4>2, <4>3, <4>4, RowFacts, PURep DEF F!SlotOf, Slots4
        <5>2. Slots4([x.slots EXCEPT !["c31"] = NR], NR, NR, NR, NR) BY <4>2, ExSlots
        <5> QED BY <4>4, <5>1, <5>2, ExSlots DEF Row
      <4>5. CASE ~e.negative
        <5>1. F!PostUntyped(x.slots, "1to31", IF e.negative THEN -5 ELSE 7) = x.slots
          BY <4>2, <4>3, <4>5, RowFacts, PUKeep DEF Slots4
        <5> QED BY <4>2, <4>5, <5>1 DEF Row
      <4> QED BY <4>4, <4>5
    <3>3. CASE y.prod = "net" /\ ~y.c131
      <4>1. y.d131 BY <3>3 DEF Same, Inv, TypeOK
      <4>2. Slots4(x.slots, NR, NR, NR, LR(-5)) BY <2>3, <3>3, <4>1 DEF Same, Row
      <4>3. F!UntypedFound(x.slots, "1to31") = "d31"
        BY <4>2, RowFacts DEF F!UntypedFound, Slots4
      <4>4. CASE e.negative
        <5>1. F!PostUntyped(x.slots, "1to31", IF e.negative THEN -5 ELSE 7) = x.slots
          BY <4>2, <4>3, <4>4, RowFacts, PUKeep DEF Slots4
        <5> QED BY <4>2, <4>4, <5>1 DEF Row
      <4>5. CASE ~e.negative
        <5>1. F!PostUntyped(x.slots, "1to31", IF e.negative THEN -5 ELSE 7) =
                [[x.slots EXCEPT !["d31"] = NR] EXCEPT !["c31"] = LR(7)]
          BY <4>2, <4>3, <4>5, RowFacts, PURep DEF F!SlotOf, Slots4
        <5>2. Slots4([x.slots EXCEPT !["d31"] = NR], NR, NR, NR, NR) BY <4>2, ExSlots
        <5> QED BY <2>2, <4>5, <5>1, <5>2, ExSlots DEF Row
      <4> QED BY <4>4, <4>5
    <3> QED BY <2>1, <3>1, <3>2, <3>3
  <2> QED BY <1>0, <2>5, <2>6, <2>7 DEF Same, PM, Row, T!C131Amt
<1>4. CASE e.event = "split"
  <2>1. y.prod \in {"none", "split"} BY <1>4 DEF T!Legal
  <2>2. e.earns \in BOOLEAN /\ e.owes \in BOOLEAN BY <1>4 DEF Events
  <2>3. ~y.man /\ ~y.c124 /\ ~y.c2531 /\ y.c131 \in BOOLEAN /\ y.d131 \in BOOLEAN
    BY <2>1 DEF Same, Inv, TypeOK
  <2>4. x.manual = FALSE BY <2>3 DEF Same, Inv, TypeOK
  <2>5. Slots4(x.slots, NR, NR, Row(y.c131, 7), Row(y.d131, -5))
    BY <2>1, <2>3 DEF Same, Row, T!C131Amt
  <2>6. Slots4(F!PostTyped(x.slots, FALSE, IF e.earns THEN 7 ELSE 0),
               NR, NR, Row(e.earns, 7), Row(y.d131, -5))
    BY <2>2, <2>3, <2>5, SplitCredit
  <2>7. Slots4(F!PostTyped(F!PostTyped(x.slots, FALSE, IF e.earns THEN 7 ELSE 0),
                           TRUE, IF e.owes THEN -5 ELSE 0),
               NR, NR, Row(e.earns, 7), Row(e.owes, -5))
    BY <2>2, <2>3, <2>6, SplitDebit
  <2>8. F!After(x, e) = [product |-> "split", manual |-> FALSE,
                         slots |-> F!PostTyped(F!PostTyped(x.slots, FALSE, IF e.earns THEN 7 ELSE 0),
                                               TRUE, IF e.owes THEN -5 ELSE 0)]
    BY <1>4, <2>4 DEF F!After
  <2>9. T!After(y, e) = [prod |-> "split", man |-> FALSE, c124 |-> FALSE,
                         c2531 |-> FALSE, c131 |-> e.earns, d131 |-> e.owes]
    BY <1>4, <2>3 DEF T!After, Same, Inv, TypeOK
  <2> QED BY <1>0, <2>7, <2>8, <2>9 DEF Same, PM, Row, T!C131Amt
<1> QED BY <1>1, <1>2, <1>3, <1>4 DEF Events

\* Counts and amounts of a's rows, as c counts them.
LEMMA RowCount ==
  ASSUME NEW b \in BOOLEAN, NEW amt \in Int
  PROVE  /\ F!CountOf(Row(b, amt)) = T!B2I(b)
         /\ F!AmtOf(Row(b, amt)) = T!B2I(b) * amt
BY DEF F!CountOf, F!AmtOf, Row, T!B2I, LR, NR, F!LiveRow, F!NoRow

LEMMA EffectSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y), T!Legal(y, e)
  PROVE  F!Effect(x, e) = T!Effect(y, e)
<1>1. Same(F!After(x, e), T!After(y, e)) BY StepSame
<1>2. TypeOK(T!After(y, e)) BY <1>1 DEF Same, Inv
<1>3. T!C131Amt(T!After(y, e).prod) \in Int BY DEF T!C131Amt
<1>4. /\ F!CountOf(F!After(x, e).slots["c24"]) = T!B2I(T!After(y, e).c124)
      /\ F!CountOf(F!After(x, e).slots["c25"]) = T!B2I(T!After(y, e).c2531)
      /\ F!CountOf(F!After(x, e).slots["c31"]) = T!B2I(T!After(y, e).c131)
      /\ F!CountOf(F!After(x, e).slots["d31"]) = T!B2I(T!After(y, e).d131)
      /\ F!AmtOf(F!After(x, e).slots["c24"]) = T!B2I(T!After(y, e).c124) * 24
      /\ F!AmtOf(F!After(x, e).slots["c25"]) = T!B2I(T!After(y, e).c2531) * 7
      /\ F!AmtOf(F!After(x, e).slots["c31"]) =
           T!B2I(T!After(y, e).c131) * T!C131Amt(T!After(y, e).prod)
      /\ F!AmtOf(F!After(x, e).slots["d31"]) = T!B2I(T!After(y, e).d131) * (-5)
  BY <1>1, <1>2, <1>3, RowCount DEF Same, Slots4, TypeOK
<1>5. T!B2I(T!After(y, e).c124) \in Int /\ T!B2I(T!After(y, e).c2531) \in Int
      /\ T!B2I(T!After(y, e).c131) \in Int /\ T!B2I(T!After(y, e).d131) \in Int
  BY DEF T!B2I
<1>6. F!AmtOf(F!After(x, e).slots["c24"]) + F!AmtOf(F!After(x, e).slots["c25"])
        + F!AmtOf(F!After(x, e).slots["c31"]) + F!AmtOf(F!After(x, e).slots["d31"])
      = T!B2I(T!After(y, e).c124) * 24 + T!B2I(T!After(y, e).c2531) * 7
        + T!B2I(T!After(y, e).c131) * T!C131Amt(T!After(y, e).prod)
        - T!B2I(T!After(y, e).d131) * 5
  BY <1>3, <1>4, <1>5
<1> QED BY <1>4, <1>6 DEF F!Effect, T!Effect

LEMMA ShallSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y), NEW f \in Effects(e)
  PROVE  F!Shall(x, e, f) = T!Shall(y, e, f)
<1>1. f.amountChanged \in BOOLEAN BY DEF Effects, Events
<1>2. F!Cutoff(x) = (y.man /\ y.c124)
  BY RowFacts DEF F!Cutoff, Same, Inv, TypeOK, Row, Slots4
<1>3. CASE e.event = "manual"
  <2>1. F!Expected(x, e) = [c24 |-> 1, c25 |-> 0, c31 |-> 0, d31 |-> 0, bal |-> 24]
    BY <1>3 DEF F!Expected
  <2> QED BY <1>1, <1>3, <2>1 DEF F!Shall, T!Shall, T!Expect
<1>4. CASE e.event = "monthly"
  <2>1. CASE y.man /\ y.c124
    <3>1. F!Expected(x, e) = [c24 |-> 1, c25 |-> 1, c31 |-> 0, d31 |-> 0, bal |-> 31]
      BY <1>2, <1>4, <2>1 DEF F!Expected
    <3> QED BY <1>1, <1>4, <2>1, <3>1 DEF F!Shall, T!Shall, T!Expect
  <2>2. CASE ~(y.man /\ y.c124)
    <3>1. F!Expected(x, e) = [c24 |-> 0, c25 |-> 0, c31 |-> 1, d31 |-> 0, bal |-> 31]
      BY <1>2, <1>4, <2>2 DEF F!Expected
    <3> QED BY <1>1, <1>4, <2>2, <3>1 DEF F!Shall, T!Shall, T!Expect
  <2> QED BY <2>1, <2>2
<1>5. CASE e.event = "net"
  <2>1. CASE e.negative
    <3>1. F!Expected(x, e) = [c24 |-> 0, c25 |-> 0, c31 |-> 0, d31 |-> 1, bal |-> -5]
      BY <1>5, <2>1 DEF F!Expected
    <3> QED BY <1>1, <1>5, <2>1, <3>1 DEF F!Shall, T!Shall, T!Expect
  <2>2. CASE ~e.negative
    <3>1. F!Expected(x, e) = [c24 |-> 0, c25 |-> 0, c31 |-> 1, d31 |-> 0, bal |-> 7]
      BY <1>5, <2>2 DEF F!Expected
    <3> QED BY <1>1, <1>5, <2>2, <3>1 DEF F!Shall, T!Shall, T!Expect
  <2> QED BY <2>1, <2>2
<1>6. CASE e.event = "split"
  <2>1. e.earns \in BOOLEAN /\ e.owes \in BOOLEAN BY <1>6 DEF Events
  <2>2. F!Expected(x, e) =
          [c24 |-> 0, c25 |-> 0,
           c31 |-> T!B2I(e.earns), d31 |-> T!B2I(e.owes),
           bal |-> T!B2I(e.earns) * 7 - T!B2I(e.owes) * 5]
    BY <1>6, <2>1 DEF F!Expected, T!B2I
  <2> QED BY <1>1, <1>6, <2>2 DEF F!Shall, T!Shall, T!Expect
<1> QED BY <1>3, <1>4, <1>5, <1>6 DEF Events

LEMMA AgreeSame ==
  ASSUME NEW x, NEW y, Same(x, y)
  PROVE  AgreeAt(x, y)
<1> SUFFICES ASSUME NEW e \in Events
             PROVE  /\ F!Legal(x, e) = T!Legal(y, e)
                    /\ F!Legal(x, e) =>
                         /\ (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
                         /\ F!Effect(x, e) = T!Effect(y, e)
                         /\ (F!When(e) /\ F!While(x, e)) =>
                              \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
  BY DEF AgreeAt
<1>1. F!Legal(x, e) = T!Legal(y, e) BY LegalSame
<1>2. T!Legal(y, e) => F!Effect(x, e) = T!Effect(y, e) BY EffectSame
<1>3. \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f) BY ShallSame
<1> QED BY <1>1, <1>2, <1>3 DEF F!When, T!When, F!While, T!While

THEOREM AgreementProved == Agrees
<1>1. AgreeInit => Same(first, other) BY InitSame DEF AgreeInit
<1>2. Same(first, other) /\ [AgreeNext]_<<first, other>> => Same(first, other)'
  BY StepSame DEF AgreeNext
<1>3. Same(first, other) => AgreeAt(first, other) BY AgreeSame
<1> QED BY <1>1, <1>2, <1>3, PTL DEF Agrees, AgreeSpec
====
