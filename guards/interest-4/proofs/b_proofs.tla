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

\* ---------------------------------------------------------------------
\* The rule
\* ---------------------------------------------------------------------

\* The effect b gives for a state whose live rows are the four flags.
EffOf(p, a, b, c, d) ==
  [creditDays1to24  |-> T!B(a),
   creditDays25to31 |-> T!B(b),
   creditDays1to31  |-> T!B(c),
   debitDays1to31   |-> T!B(d),
   other            |-> 0,
   balance          |-> 24 * T!B(a) + 7 * T!B(b)
                        + T!CAmt(p) * T!B(c) - 5 * T!B(d),
   amountChanged    |-> FALSE]

LEMMA EffectOfAfter ==
  ASSUME NEW s, NEW e
  PROVE  T!Effect(s, e) =
           EffOf(T!After(s, e).prod, T!After(s, e).c124, T!After(s, e).c2531,
                 T!After(s, e).c131, T!After(s, e).d131)
BY DEF T!Effect, EffOf

\* The rule holds of the model's effect in every state, reached or not.
LEMMA RuleAnyState == \A s : RuleAt(s)
<1> SUFFICES ASSUME NEW s, NEW e \in Events,
                    T!Legal(s, e), T!When(e), T!While(s, e)
             PROVE  T!Shall(s, e, T!Effect(s, e))
  BY DEF RuleAt
<1>1. CASE e.event = "manual"
  <2>1. T!After(s, e) = [prod |-> "ord", c124 |-> TRUE, c2531 |-> FALSE,
                         c131 |-> FALSE, d131 |-> FALSE]
    BY <1>1 DEF T!After
  <2>2. T!Effect(s, e) = EffOf("ord", TRUE, FALSE, FALSE, FALSE) BY <2>1, EffectOfAfter
  <2>3. T!Want(s, e) = [c124 |-> 1, c2531 |-> 0, c131 |-> 0, d131 |-> 0, bal |-> 24]
    BY <1>1 DEF T!Want
  <2> QED BY <2>2, <2>3 DEF T!Shall, EffOf, T!B, T!CAmt
<1>2. CASE e.event = "monthly" /\ s.c124
  <2>1. T!After(s, e) = [prod |-> "ord", c124 |-> TRUE, c2531 |-> TRUE,
                         c131 |-> FALSE, d131 |-> FALSE]
    BY <1>2 DEF T!After
  <2>2. T!Effect(s, e) = EffOf("ord", TRUE, TRUE, FALSE, FALSE) BY <2>1, EffectOfAfter
  <2>3. T!Want(s, e) = [c124 |-> 1, c2531 |-> 1, c131 |-> 0, d131 |-> 0, bal |-> 31]
    BY <1>2 DEF T!Want
  <2> QED BY <2>2, <2>3 DEF T!Shall, EffOf, T!B, T!CAmt
<1>3. CASE e.event = "monthly" /\ ~s.c124
  <2>1. T!After(s, e) = [prod |-> "ord", c124 |-> FALSE, c2531 |-> FALSE,
                         c131 |-> TRUE, d131 |-> FALSE]
    BY <1>3 DEF T!After
  <2>2. T!Effect(s, e) = EffOf("ord", FALSE, FALSE, TRUE, FALSE) BY <2>1, EffectOfAfter
  <2>3. T!Want(s, e) = [c124 |-> 0, c2531 |-> 0, c131 |-> 1, d131 |-> 0, bal |-> 31]
    BY <1>3 DEF T!Want
  <2> QED BY <2>2, <2>3 DEF T!Shall, EffOf, T!B, T!CAmt
<1>4. CASE e.event = "net"
  <2>0. e.negative \in BOOLEAN BY <1>4 DEF Events
  <2>1. T!After(s, e) = [prod |-> "net", c124 |-> FALSE, c2531 |-> FALSE,
                         c131 |-> ~e.negative, d131 |-> e.negative]
    BY <1>4 DEF T!After
  <2>2. T!Effect(s, e) = EffOf("net", FALSE, FALSE, ~e.negative, e.negative)
    BY <2>1, EffectOfAfter
  <2>3. T!Want(s, e) =
          IF e.negative
          THEN [c124 |-> 0, c2531 |-> 0, c131 |-> 0, d131 |-> 1, bal |-> -5]
          ELSE [c124 |-> 0, c2531 |-> 0, c131 |-> 1, d131 |-> 0, bal |-> 7]
    BY <1>4 DEF T!Want
  <2>4. CASE e.negative
    BY <2>2, <2>3, <2>4 DEF T!Shall, EffOf, T!B, T!CAmt
  <2>5. CASE ~e.negative
    BY <2>2, <2>3, <2>5 DEF T!Shall, EffOf, T!B, T!CAmt
  <2> QED BY <2>0, <2>4, <2>5
<1>5. CASE e.event = "split"
  <2>0. e.earns \in BOOLEAN /\ e.owes \in BOOLEAN BY <1>5 DEF Events
  <2>1. T!After(s, e) = [prod |-> "split", c124 |-> FALSE, c2531 |-> FALSE,
                         c131 |-> e.earns, d131 |-> e.owes]
    BY <1>5 DEF T!After
  <2>2. T!Effect(s, e) = EffOf("split", FALSE, FALSE, e.earns, e.owes)
    BY <2>1, EffectOfAfter
  <2>3. T!Want(s, e) =
          [c124 |-> 0, c2531 |-> 0, c131 |-> T!B(e.earns), d131 |-> T!B(e.owes),
           bal |-> 7 * T!B(e.earns) - 5 * T!B(e.owes)]
    BY <1>5 DEF T!Want
  <2> QED BY <2>0, <2>2, <2>3 DEF T!Shall, EffOf, T!B, T!CAmt
<1> QED BY <1>1, <1>2, <1>3, <1>4, <1>5 DEF Events

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule

\* ---------------------------------------------------------------------
\* Agreement
\* ---------------------------------------------------------------------

\* The states b reaches.
Inv(y) ==
  /\ y.prod \in {"none", "ord", "net", "split"}
  /\ y.c124 \in BOOLEAN /\ y.c2531 \in BOOLEAN
  /\ y.c131 \in BOOLEAN /\ y.d131 \in BOOLEAN
  /\ y.prod = "none" => (~y.c124 /\ ~y.c2531 /\ ~y.c131 /\ ~y.d131)
  /\ y.prod = "ord" => (~y.d131 /\ (y.c2531 => y.c124) /\ ~(y.c124 /\ y.c131))
  /\ y.prod \in {"net", "split"} => (~y.c124 /\ ~y.c2531)
  /\ y.prod = "net" => ~(y.c131 /\ y.d131)

\* The product name in a for the product name in b.
ProdOf(p) == IF p = "ord" THEN "ordinary" ELSE p

\* The row a keeps in a slot for a flag of b and an amount.
RowOf(b, n) == IF b THEN F!LiveRow(n) ELSE F!NoRow

\* a's slots hold, one by one, the rows b's flags describe.
Match(sl, y) ==
  /\ DOMAIN sl = {"c24", "c25", "c31", "d31"}
  /\ sl["c24"] = RowOf(y.c124, 24)
  /\ sl["c25"] = RowOf(y.c2531, 7)
  /\ sl["c31"] = RowOf(y.c131, T!CAmt(y.prod))
  /\ sl["d31"] = RowOf(y.d131, -5)

\* a's record and b's record describe the same ledger.
Same(x, y) ==
  /\ Inv(y)
  /\ x.product = ProdOf(y.prod)
  /\ x.manual = y.c124
  /\ Match(x.slots, y)

LEMMA InitSame == Same(F!Start, T!Start)
BY DEF Same, Inv, ProdOf, Match, RowOf, F!Start, T!Start, F!Slots, F!NoRow

LEMMA StepManual ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y),
         T!Legal(y, e), e.event = "manual"
  PROVE  Same(F!After(x, e), T!After(y, e))
<1> DEFINE t == x.slots
           y2 == [prod |-> "ord", c124 |-> TRUE, c2531 |-> FALSE,
                  c131 |-> FALSE, d131 |-> FALSE]
<1>1. y.prod = "none" BY DEF T!Legal
<1>2. ~y.c124 /\ ~y.c2531 /\ ~y.c131 /\ ~y.d131 BY <1>1 DEF Same, Inv
<1>3. /\ t["c24"] = F!NoRow /\ t["c25"] = F!NoRow
      /\ t["c31"] = F!NoRow /\ t["d31"] = F!NoRow
      /\ DOMAIN t = {"c24", "c25", "c31", "d31"}
  BY <1>2 DEF Same, Match, RowOf
<1>4. F!UntypedFound(t, "1to24") = "none" BY <1>3 DEF F!UntypedFound, F!NoRow
<1>5. F!PostUntyped(t, "1to24", 24) = [t EXCEPT !["c24"] = F!LiveRow(24)]
  BY <1>4 DEF F!PostUntyped, F!SlotOf
<1>6. F!After(x, e) = [product |-> "ordinary", manual |-> TRUE,
                       slots |-> [t EXCEPT !["c24"] = F!LiveRow(24)]]
  BY <1>5 DEF F!After
<1>7. T!After(y, e) = y2 BY DEF T!After
<1>8. Match([t EXCEPT !["c24"] = F!LiveRow(24)], y2)
  BY <1>3 DEF Match, RowOf
<1>9. Inv(y2) BY DEF Inv
<1> QED BY <1>6, <1>7, <1>8, <1>9 DEF Same, ProdOf

LEMMA StepMonthly ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y),
         T!Legal(y, e), e.event = "monthly"
  PROVE  Same(F!After(x, e), T!After(y, e))
<1> DEFINE t == x.slots
<1>1. y.prod \in {"none", "ord"} BY DEF T!Legal
<1>0. F!After(x, e) =
        [product |-> "ordinary", manual |-> x.manual,
         slots |-> IF x.manual
                   THEN F!PostUntyped(F!PostUntyped(t, "1to24", 24), "25to31", 7)
                   ELSE F!PostUntyped(t, "1to31", 31)]
  BY DEF F!After
<1>2. CASE y.c124
  <2>1. y.prod = "ord" /\ ~y.d131 /\ ~y.c131 BY <1>1, <1>2 DEF Same, Inv
  <2>2. x.manual = TRUE BY <1>2 DEF Same
  <2>3. /\ t["c24"] = F!LiveRow(24) /\ t["c25"] = RowOf(y.c2531, 7)
        /\ t["c31"] = F!NoRow /\ t["d31"] = F!NoRow
        /\ DOMAIN t = {"c24", "c25", "c31", "d31"}
    BY <2>1, <1>2 DEF Same, Match, RowOf
  <2>4. F!UntypedFound(t, "1to24") = "c24" BY <2>3 DEF F!UntypedFound, F!LiveRow
  <2>5. F!PostUntyped(t, "1to24", 24) = t BY <2>3, <2>4 DEF F!PostUntyped, F!LiveRow
  <2> DEFINE y2 == [prod |-> "ord", c124 |-> TRUE, c2531 |-> TRUE,
                    c131 |-> FALSE, d131 |-> FALSE]
  <2>6. T!After(y, e) = y2 BY <1>2 DEF T!After
  <2>7. Match(F!PostUntyped(t, "25to31", 7), y2)
    <3>1. CASE y.c2531
      <4>1. t["c25"] = F!LiveRow(7) BY <2>3, <3>1 DEF RowOf
      <4>2. F!UntypedFound(t, "25to31") = "c25" BY <4>1 DEF F!UntypedFound, F!LiveRow
      <4>3. F!PostUntyped(t, "25to31", 7) = t BY <4>1, <4>2 DEF F!PostUntyped, F!LiveRow
      <4> QED BY <2>3, <4>1, <4>3 DEF Match, RowOf, T!CAmt
    <3>2. CASE ~y.c2531
      <4>1. t["c25"] = F!NoRow BY <2>3, <3>2 DEF RowOf
      <4>2. F!UntypedFound(t, "25to31") = "none" BY <2>3, <4>1 DEF F!UntypedFound, F!NoRow
      <4>3. F!PostUntyped(t, "25to31", 7) = [t EXCEPT !["c25"] = F!LiveRow(7)]
        BY <4>2 DEF F!PostUntyped, F!SlotOf
      <4> QED BY <2>3, <4>3 DEF Match, RowOf, T!CAmt
    <3> QED BY <3>1, <3>2 DEF Same, Inv
  <2>8. Inv(y2) BY DEF Inv
  <2> QED BY <1>0, <2>2, <2>5, <2>6, <2>7, <2>8 DEF Same, ProdOf
<1>3. CASE ~y.c124
  <2>1. ~y.c2531 /\ ~y.d131 BY <1>1, <1>3 DEF Same, Inv
  <2>2. x.manual = FALSE BY <1>3 DEF Same, Inv
  <2>3. /\ t["c24"] = F!NoRow /\ t["c25"] = F!NoRow
        /\ t["c31"] = RowOf(y.c131, T!CAmt(y.prod)) /\ t["d31"] = F!NoRow
        /\ DOMAIN t = {"c24", "c25", "c31", "d31"}
    BY <2>1, <1>3 DEF Same, Match, RowOf
  <2> DEFINE y2 == [prod |-> "ord", c124 |-> FALSE, c2531 |-> FALSE,
                    c131 |-> TRUE, d131 |-> FALSE]
  <2>6. T!After(y, e) = y2 BY <1>3 DEF T!After
  <2>7. Match(F!PostUntyped(t, "1to31", 31), y2)
    <3>1. CASE y.c131
      <4>0. y.prod = "ord" BY <1>1, <3>1 DEF Same, Inv
      <4>1. t["c31"] = F!LiveRow(31) BY <2>3, <3>1, <4>0 DEF RowOf, T!CAmt
      <4>2. F!UntypedFound(t, "1to31") = "c31" BY <2>3, <4>1 DEF F!UntypedFound, F!LiveRow, F!NoRow
      <4>3. F!PostUntyped(t, "1to31", 31) = t BY <4>1, <4>2 DEF F!PostUntyped, F!LiveRow
      <4> QED BY <2>3, <4>1, <4>3 DEF Match, RowOf, T!CAmt
    <3>2. CASE ~y.c131
      <4>1. t["c31"] = F!NoRow BY <2>3, <3>2 DEF RowOf
      <4>2. F!UntypedFound(t, "1to31") = "none" BY <2>3, <4>1 DEF F!UntypedFound, F!NoRow
      <4>3. F!PostUntyped(t, "1to31", 31) = [t EXCEPT !["c31"] = F!LiveRow(31)]
        BY <4>2 DEF F!PostUntyped, F!SlotOf
      <4> QED BY <2>3, <4>3 DEF Match, RowOf, T!CAmt
    <3> QED BY <3>1, <3>2 DEF Same, Inv
  <2>8. Inv(y2) BY DEF Inv
  <2> QED BY <1>0, <2>2, <2>6, <2>7, <2>8 DEF Same, ProdOf
<1> QED BY <1>2, <1>3 DEF Same, Inv

LEMMA StepNet ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y),
         T!Legal(y, e), e.event = "net"
  PROVE  Same(F!After(x, e), T!After(y, e))
<1> DEFINE t == x.slots
           a == IF e.negative THEN -5 ELSE 7
           y2 == [prod |-> "net", c124 |-> FALSE, c2531 |-> FALSE,
                  c131 |-> ~e.negative, d131 |-> e.negative]
<1>1. e.negative \in BOOLEAN BY DEF Events
<1>2. y.prod \in {"none", "net"} BY DEF T!Legal
<1>3. ~y.c124 /\ ~y.c2531 /\ ~(y.c131 /\ y.d131) BY <1>2 DEF Same, Inv
<1>4. y.c131 => T!CAmt(y.prod) = 7 BY <1>2 DEF Same, Inv, T!CAmt
<1>5. /\ t["c24"] = F!NoRow /\ t["c25"] = F!NoRow
      /\ t["c31"] = RowOf(y.c131, 7) /\ t["d31"] = RowOf(y.d131, -5)
      /\ DOMAIN t = {"c24", "c25", "c31", "d31"}
  BY <1>3, <1>4 DEF Same, Match, RowOf
<1>6. F!After(x, e) = [product |-> "net", manual |-> x.manual,
                       slots |-> F!PostUntyped(t, "1to31", a)]
  BY DEF F!After
<1>7. T!After(y, e) = y2 BY DEF T!After
<1>8. Match(F!PostUntyped(t, "1to31", a), y2)
  <2>1. CASE y.d131
    <3>1. t["c31"] = F!NoRow /\ t["d31"] = F!LiveRow(-5) BY <1>3, <1>5, <2>1 DEF Same, Inv, RowOf
    <3>2. F!UntypedFound(t, "1to31") = "d31" BY <1>5, <3>1 DEF F!UntypedFound, F!NoRow, F!LiveRow
    <3>3. CASE e.negative
      <4>1. F!PostUntyped(t, "1to31", a) = t BY <3>1, <3>2, <3>3 DEF F!PostUntyped, F!LiveRow
      <4> QED BY <1>5, <3>1, <3>3, <4>1 DEF Match, RowOf, T!CAmt
    <3>4. CASE ~e.negative
      <4>1. F!PostUntyped(t, "1to31", a)
              = [[t EXCEPT !["d31"] = F!NoRow] EXCEPT !["c31"] = F!LiveRow(7)]
        BY <3>1, <3>2, <3>4 DEF F!PostUntyped, F!LiveRow, F!SlotOf
      <4> QED BY <1>5, <3>4, <4>1 DEF Match, RowOf, T!CAmt
    <3> QED BY <1>1, <3>3, <3>4
  <2>2. CASE y.c131
    <3>1. t["c31"] = F!LiveRow(7) /\ t["d31"] = F!NoRow BY <1>3, <1>5, <2>2 DEF Same, Inv, RowOf
    <3>2. F!UntypedFound(t, "1to31") = "c31" BY <1>5, <3>1 DEF F!UntypedFound, F!NoRow, F!LiveRow
    <3>3. CASE e.negative
      <4>1. F!PostUntyped(t, "1to31", a)
              = [[t EXCEPT !["c31"] = F!NoRow] EXCEPT !["d31"] = F!LiveRow(-5)]
        BY <3>1, <3>2, <3>3 DEF F!PostUntyped, F!LiveRow, F!SlotOf
      <4> QED BY <1>5, <3>3, <4>1 DEF Match, RowOf, T!CAmt
    <3>4. CASE ~e.negative
      <4>1. F!PostUntyped(t, "1to31", a) = t BY <3>1, <3>2, <3>4 DEF F!PostUntyped, F!LiveRow
      <4> QED BY <1>5, <3>1, <3>4, <4>1 DEF Match, RowOf, T!CAmt
    <3> QED BY <1>1, <3>3, <3>4
  <2>3. CASE ~y.c131 /\ ~y.d131
    <3>1. t["c31"] = F!NoRow /\ t["d31"] = F!NoRow BY <1>5, <2>3 DEF RowOf
    <3>2. F!UntypedFound(t, "1to31") = "none" BY <1>5, <3>1 DEF F!UntypedFound, F!NoRow
    <3>3. CASE e.negative
      <4>1. F!PostUntyped(t, "1to31", a) = [t EXCEPT !["d31"] = F!LiveRow(-5)]
        BY <3>2, <3>3 DEF F!PostUntyped, F!SlotOf
      <4> QED BY <1>5, <3>1, <3>3, <4>1 DEF Match, RowOf, T!CAmt
    <3>4. CASE ~e.negative
      <4>1. F!PostUntyped(t, "1to31", a) = [t EXCEPT !["c31"] = F!LiveRow(7)]
        BY <3>2, <3>4 DEF F!PostUntyped, F!SlotOf
      <4> QED BY <1>5, <3>1, <3>4, <4>1 DEF Match, RowOf, T!CAmt
    <3> QED BY <1>1, <3>3, <3>4
  <2> QED BY <2>1, <2>2, <2>3 DEF Same, Inv
<1>9. Inv(y2) BY <1>1 DEF Inv
<1>10. x.manual = FALSE BY <1>3 DEF Same, Inv
<1> QED BY <1>6, <1>7, <1>8, <1>9, <1>10 DEF Same, ProdOf

LEMMA StepSplit ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y),
         T!Legal(y, e), e.event = "split"
  PROVE  Same(F!After(x, e), T!After(y, e))
<1> DEFINE t == x.slots
           ca == IF e.earns THEN 7 ELSE 0
           oa == IF e.owes THEN -5 ELSE 0
           s1 == F!PostTyped(t, FALSE, ca)
           y2 == [prod |-> "split", c124 |-> FALSE, c2531 |-> FALSE,
                  c131 |-> e.earns, d131 |-> e.owes]
<1>1. e.earns \in BOOLEAN /\ e.owes \in BOOLEAN BY DEF Events
<1>2. y.prod \in {"none", "split"} BY DEF T!Legal
<1>3. ~y.c124 /\ ~y.c2531 BY <1>2 DEF Same, Inv
<1>4. y.c131 => T!CAmt(y.prod) = 7 BY <1>2 DEF Same, Inv, T!CAmt
<1>5. /\ t["c24"] = F!NoRow /\ t["c25"] = F!NoRow
      /\ t["c31"] = RowOf(y.c131, 7) /\ t["d31"] = RowOf(y.d131, -5)
      /\ DOMAIN t = {"c24", "c25", "c31", "d31"}
  BY <1>3, <1>4 DEF Same, Match, RowOf
<1>6. F!After(x, e) = [product |-> "split", manual |-> x.manual,
                       slots |-> F!PostTyped(s1, TRUE, oa)]
  BY DEF F!After
<1>7. T!After(y, e) = y2 BY DEF T!After
\* The credit step sets the credit slot and leaves the others.
<1>8. /\ s1["c24"] = F!NoRow /\ s1["c25"] = F!NoRow
      /\ s1["c31"] = RowOf(e.earns, 7) /\ s1["d31"] = RowOf(y.d131, -5)
      /\ DOMAIN s1 = {"c24", "c25", "c31", "d31"}
  <2>1. CASE y.c131
    <3>1. t["c31"] = F!LiveRow(7) BY <1>5, <2>1 DEF RowOf
    <3>2. F!TypedFound(t, FALSE) = "c31" BY <1>5, <3>1 DEF F!TypedFound, F!NoRow, F!LiveRow
    <3>3. CASE e.earns
      <4>1. s1 = t BY <3>1, <3>2, <3>3 DEF F!PostTyped, F!LiveRow
      <4> QED BY <1>5, <3>1, <3>3, <4>1 DEF RowOf
    <3>4. CASE ~e.earns
      <4>1. s1 = [t EXCEPT !["c31"] = F!NoRow] BY <3>1, <3>2, <3>4 DEF F!PostTyped, F!LiveRow
      <4> QED BY <1>5, <3>4, <4>1 DEF RowOf
    <3> QED BY <1>1, <3>3, <3>4
  <2>2. CASE ~y.c131
    <3>1. t["c31"] = F!NoRow BY <1>5, <2>2 DEF RowOf
    <3>2. F!TypedFound(t, FALSE) = "none" BY <1>5, <3>1 DEF F!TypedFound, F!NoRow
    <3>3. CASE e.earns
      <4>1. s1 = [t EXCEPT !["c31"] = F!LiveRow(7)] BY <3>2, <3>3 DEF F!PostTyped, F!SlotOf
      <4> QED BY <1>5, <3>3, <4>1 DEF RowOf
    <3>4. CASE ~e.earns
      <4>1. s1 = t BY <3>2, <3>4 DEF F!PostTyped
      <4> QED BY <1>5, <3>1, <3>4, <4>1 DEF RowOf
    <3> QED BY <1>1, <3>3, <3>4
  <2> QED BY <2>1, <2>2 DEF Same, Inv
\* The overdraft step sets the overdraft slot and leaves the others.
<1>9. Match(F!PostTyped(s1, TRUE, oa), y2)
  <2>1. CASE y.d131
    <3>1. s1["d31"] = F!LiveRow(-5) BY <1>8, <2>1 DEF RowOf
    <3>2. F!TypedFound(s1, TRUE) = "d31" BY <3>1 DEF F!TypedFound, F!LiveRow
    <3>3. CASE e.owes
      <4>1. F!PostTyped(s1, TRUE, oa) = s1 BY <3>1, <3>2, <3>3 DEF F!PostTyped, F!LiveRow
      <4> QED BY <1>8, <3>1, <3>3, <4>1 DEF Match, RowOf, T!CAmt
    <3>4. CASE ~e.owes
      <4>1. F!PostTyped(s1, TRUE, oa) = [s1 EXCEPT !["d31"] = F!NoRow]
        BY <3>1, <3>2, <3>4 DEF F!PostTyped, F!LiveRow
      <4> QED BY <1>8, <3>4, <4>1 DEF Match, RowOf, T!CAmt
    <3> QED BY <1>1, <3>3, <3>4
  <2>2. CASE ~y.d131
    <3>1. s1["d31"] = F!NoRow BY <1>8, <2>2 DEF RowOf
    <3>2. F!TypedFound(s1, TRUE) = "none" BY <3>1 DEF F!TypedFound, F!NoRow
    <3>3. CASE e.owes
      <4>1. F!PostTyped(s1, TRUE, oa) = [s1 EXCEPT !["d31"] = F!LiveRow(-5)]
        BY <3>2, <3>3 DEF F!PostTyped, F!SlotOf
      <4> QED BY <1>8, <3>3, <4>1 DEF Match, RowOf, T!CAmt
    <3>4. CASE ~e.owes
      <4>1. F!PostTyped(s1, TRUE, oa) = s1 BY <3>2, <3>4 DEF F!PostTyped
      <4> QED BY <1>8, <3>1, <3>4, <4>1 DEF Match, RowOf, T!CAmt
    <3> QED BY <1>1, <3>3, <3>4
  <2> QED BY <2>1, <2>2 DEF Same, Inv
<1>10. Inv(y2) BY <1>1 DEF Inv
<1>11. x.manual = FALSE BY <1>3 DEF Same, Inv
<1> QED BY <1>6, <1>7, <1>9, <1>10, <1>11 DEF Same, ProdOf

LEMMA StepSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y), T!Legal(y, e)
  PROVE  Same(F!After(x, e), T!After(y, e))
BY StepManual, StepMonthly, StepNet, StepSplit DEF Events

\* A row and its flag count and weigh the same.
LEMMA RowFacts ==
  ASSUME NEW b \in BOOLEAN, NEW n \in Int
  PROVE  /\ F!CountOf(RowOf(b, n)) = T!B(b)
         /\ F!AmtOf(RowOf(b, n)) = n * T!B(b)
BY DEF RowOf, F!CountOf, F!AmtOf, T!B, F!LiveRow, F!NoRow

\* From two such states, the effects agree.
LEMMA EffectMatch ==
  ASSUME NEW sl, NEW y, Inv(y), Match(sl, y)
  PROVE  [creditDays1to24  |-> F!CountOf(sl["c24"]),
          creditDays25to31 |-> F!CountOf(sl["c25"]),
          creditDays1to31  |-> F!CountOf(sl["c31"]),
          debitDays1to31   |-> F!CountOf(sl["d31"]),
          other            |-> 0,
          balance          |-> F!AmtOf(sl["c24"]) + F!AmtOf(sl["c25"])
                               + F!AmtOf(sl["c31"]) + F!AmtOf(sl["d31"]),
          amountChanged    |-> FALSE]
         = EffOf(y.prod, y.c124, y.c2531, y.c131, y.d131)
<1>1. T!CAmt(y.prod) \in Int BY DEF T!CAmt
<1>2. /\ F!CountOf(sl["c24"]) = T!B(y.c124) /\ F!AmtOf(sl["c24"]) = 24 * T!B(y.c124)
      /\ F!CountOf(sl["c25"]) = T!B(y.c2531) /\ F!AmtOf(sl["c25"]) = 7 * T!B(y.c2531)
      /\ F!CountOf(sl["c31"]) = T!B(y.c131)
      /\ F!AmtOf(sl["c31"]) = T!CAmt(y.prod) * T!B(y.c131)
      /\ F!CountOf(sl["d31"]) = T!B(y.d131) /\ F!AmtOf(sl["d31"]) = -5 * T!B(y.d131)
  <2>1. F!CountOf(RowOf(y.c124, 24)) = T!B(y.c124)
        /\ F!AmtOf(RowOf(y.c124, 24)) = 24 * T!B(y.c124)
    BY RowFacts DEF Inv
  <2>2. F!CountOf(RowOf(y.c2531, 7)) = T!B(y.c2531)
        /\ F!AmtOf(RowOf(y.c2531, 7)) = 7 * T!B(y.c2531)
    BY RowFacts DEF Inv
  <2>3. F!CountOf(RowOf(y.c131, T!CAmt(y.prod))) = T!B(y.c131)
        /\ F!AmtOf(RowOf(y.c131, T!CAmt(y.prod))) = T!CAmt(y.prod) * T!B(y.c131)
    BY <1>1, RowFacts DEF Inv
  <2>4. F!CountOf(RowOf(y.d131, -5)) = T!B(y.d131)
        /\ F!AmtOf(RowOf(y.d131, -5)) = -5 * T!B(y.d131)
    <3>1. -5 \in Int OBVIOUS
    <3>2. F!AmtOf(RowOf(y.d131, -5)) = (-5) * T!B(y.d131) BY <3>1, RowFacts DEF Inv
    <3>3. F!CountOf(RowOf(y.d131, -5)) = T!B(y.d131) BY <3>1, RowFacts DEF Inv
    <3>4. (-5) * T!B(y.d131) = -5 * T!B(y.d131) BY DEF T!B
    <3> QED BY <3>2, <3>3, <3>4
  <2> QED BY <2>1, <2>2, <2>3, <2>4 DEF Match
<1>3. /\ T!B(y.c124) \in Int /\ T!B(y.c2531) \in Int
      /\ T!B(y.c131) \in Int /\ T!B(y.d131) \in Int
  BY DEF T!B
<1> QED BY <1>1, <1>2, <1>3 DEF EffOf

\* At two such states, the two translations give the same four answers.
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
<1>1. F!Legal(x, e) = T!Legal(y, e)
  BY DEF Same, Inv, ProdOf, F!Legal, T!Legal, Events
<1>2. F!When(e) = T!When(e) /\ F!While(x, e) = T!While(y, e)
  BY DEF F!When, T!When, F!While, T!While
<1>3. ASSUME F!Legal(x, e) PROVE F!Effect(x, e) = T!Effect(y, e)
  <2>1. T!Legal(y, e) BY <1>1, <1>3
  <2>2. Same(F!After(x, e), T!After(y, e)) BY <2>1, StepSame
  <2>3. Inv(T!After(y, e)) /\ Match(F!After(x, e).slots, T!After(y, e)) BY <2>2 DEF Same
  <2>4. F!Effect(x, e) =
          [creditDays1to24  |-> F!CountOf(F!After(x, e).slots["c24"]),
           creditDays25to31 |-> F!CountOf(F!After(x, e).slots["c25"]),
           creditDays1to31  |-> F!CountOf(F!After(x, e).slots["c31"]),
           debitDays1to31   |-> F!CountOf(F!After(x, e).slots["d31"]),
           other            |-> 0,
           balance          |-> F!AmtOf(F!After(x, e).slots["c24"])
                                + F!AmtOf(F!After(x, e).slots["c25"])
                                + F!AmtOf(F!After(x, e).slots["c31"])
                                + F!AmtOf(F!After(x, e).slots["d31"]),
           amountChanged    |-> FALSE]
    BY DEF F!Effect
  <2> QED BY <2>3, <2>4, EffectMatch, EffectOfAfter
<1>4. ASSUME NEW f \in Effects(e) PROVE F!Shall(x, e, f) = T!Shall(y, e, f)
  <2>0. f.amountChanged \in BOOLEAN BY DEF Effects, Events
  <2>1. F!Cutoff(x) = y.c124 BY DEF Same, Inv, Match, RowOf, F!Cutoff, F!LiveRow, F!NoRow
  <2>2. /\ F!Expected(x, e).c24 = T!Want(y, e).c124
        /\ F!Expected(x, e).c25 = T!Want(y, e).c2531
        /\ F!Expected(x, e).c31 = T!Want(y, e).c131
        /\ F!Expected(x, e).d31 = T!Want(y, e).d131
        /\ F!Expected(x, e).bal = T!Want(y, e).bal
    <3>1. CASE e.event = "manual" BY <3>1 DEF F!Expected, T!Want
    <3>2. CASE e.event = "monthly" /\ y.c124 BY <2>1, <3>2 DEF F!Expected, T!Want
    <3>3. CASE e.event = "monthly" /\ ~y.c124 BY <2>1, <3>3 DEF F!Expected, T!Want
    <3>4. CASE e.event = "net" /\ e.negative BY <3>4 DEF F!Expected, T!Want
    <3>5. CASE e.event = "net" /\ ~e.negative BY <3>5 DEF F!Expected, T!Want
    <3>6. CASE e.event = "split" BY <3>6 DEF F!Expected, T!Want, T!B
    <3> QED BY <3>1, <3>2, <3>3, <3>4, <3>5, <3>6 DEF Events, Same, Inv
  <2> QED BY <2>0, <2>2 DEF F!Shall, T!Shall
<1> QED BY <1>1, <1>2, <1>3, <1>4

THEOREM AgreementProved == Agrees
<1>1. AgreeInit => Same(first, other) BY InitSame DEF AgreeInit
<1>2. Same(first, other) /\ [AgreeNext]_<<first, other>> => Same(first, other)'
  BY StepSame DEF AgreeNext
<1>3. Same(first, other) => AgreeAt(first, other) BY AgreeSame
<1> QED BY <1>1, <1>2, <1>3, PTL DEF Agrees, AgreeSpec
====
