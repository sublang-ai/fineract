---- MODULE a_proofs ----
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
\* The proofs of translation a: its model keeps the rule, for any values.
EXTENDS SpexStatements_a, TLAPS

Rows == {T!NoRow, T!LiveRow(24), T!LiveRow(7), T!LiveRow(31), T!LiveRow(-5)}

\* The states the model reaches, described by product.
Inv(s) ==
  /\ s.slots \in [T!Slots -> Rows]
  /\ s.product \in {"none", "ordinary", "net", "split"}
  /\ s.manual \in BOOLEAN
  /\ s.product = "none" =>
       /\ s.manual = FALSE
       /\ \A k \in T!Slots : s.slots[k] = T!NoRow
  /\ s.product = "ordinary" =>
       IF s.manual
       THEN /\ s.slots["c24"] = T!LiveRow(24)
            /\ s.slots["c25"] \in {T!NoRow, T!LiveRow(7)}
            /\ s.slots["c31"] = T!NoRow
            /\ s.slots["d31"] = T!NoRow
       ELSE /\ s.slots["c24"] = T!NoRow
            /\ s.slots["c25"] = T!NoRow
            /\ s.slots["c31"] = T!LiveRow(31)
            /\ s.slots["d31"] = T!NoRow
  /\ s.product = "net" =>
       /\ s.manual = FALSE
       /\ s.slots["c24"] = T!NoRow
       /\ s.slots["c25"] = T!NoRow
       /\ \/ s.slots["c31"] = T!LiveRow(7) /\ s.slots["d31"] = T!NoRow
          \/ s.slots["c31"] = T!NoRow /\ s.slots["d31"] = T!LiveRow(-5)
  /\ s.product = "split" =>
       /\ s.manual = FALSE
       /\ s.slots["c24"] = T!NoRow
       /\ s.slots["c25"] = T!NoRow
       /\ s.slots["c31"] \in {T!NoRow, T!LiveRow(7)}
       /\ s.slots["d31"] \in {T!NoRow, T!LiveRow(-5)}

LEMMA InitInv == Inv(T!Start)
BY DEF Inv, T!Start, T!Slots, Rows, T!NoRow

LEMMA StepInv ==
  ASSUME NEW s, Inv(s), NEW e \in Events, T!Legal(s, e)
  PROVE  Inv(T!After(s, e)) /\ T!Shall(s, e, T!Effect(s, e))
<1> DEFINE t == s.slots
<1>0. t \in [T!Slots -> Rows] BY DEF Inv
<1>1. CASE e.event = "manual"
  <2>1. s.product = "none" BY <1>1 DEF T!Legal
  <2>2. T!UntypedFound(t, "1to24") = "none" BY <2>1 DEF Inv, T!UntypedFound, T!Slots, T!NoRow
  <2>3. T!After(s, e).slots = [t EXCEPT !["c24"] = T!LiveRow(24)]
    BY <1>1, <2>2 DEF T!After, T!PostUntyped, T!SlotOf
  <2>4. T!After(s, e).product = "ordinary" /\ T!After(s, e).manual = TRUE BY <1>1 DEF T!After
  <2> QED BY <1>1, <2>1, <2>3, <2>4, <1>0 DEF Inv, T!Slots, Rows, T!NoRow, T!LiveRow, T!Shall, T!Effect, T!Expected, T!Cutoff, T!CountOf, T!AmtOf
<1>2. CASE e.event = "monthly"
  <2>0. T!After(s, e).product = "ordinary" /\ T!After(s, e).manual = s.manual BY <1>2 DEF T!After
  <2>1. CASE s.product = "none"
    <3>1. T!UntypedFound(t, "1to31") = "none" BY <2>1 DEF Inv, T!UntypedFound, T!Slots, T!NoRow
    <3>2. T!After(s, e).slots = [t EXCEPT !["c31"] = T!LiveRow(31)]
      BY <1>2, <2>1, <3>1 DEF Inv, T!After, T!PostUntyped, T!SlotOf
    <3> QED BY <1>2, <2>0, <2>1, <3>2, <1>0 DEF Inv, T!Slots, Rows, T!NoRow, T!LiveRow, T!Shall, T!Effect, T!Expected, T!Cutoff, T!CountOf, T!AmtOf
  <2>2. CASE s.product = "ordinary" /\ s.manual
    <3>1. T!UntypedFound(t, "1to24") = "c24" BY <2>2 DEF Inv, T!UntypedFound, T!LiveRow
    <3>2. T!PostUntyped(t, "1to24", 24) = t BY <2>2, <3>1 DEF Inv, T!PostUntyped, T!LiveRow
    <3>3. T!UntypedFound(t, "25to31") = IF t["c25"].live THEN "c25" ELSE "none"
      BY <2>2 DEF Inv, T!UntypedFound, T!NoRow
    <3>4. T!PostUntyped(t, "25to31", 7) =
            IF t["c25"].live THEN t ELSE [t EXCEPT !["c25"] = T!LiveRow(7)]
      BY <2>2, <3>3 DEF Inv, T!PostUntyped, T!SlotOf, T!NoRow, T!LiveRow
    <3>5. T!After(s, e).slots = IF t["c25"].live THEN t ELSE [t EXCEPT !["c25"] = T!LiveRow(7)]
      BY <1>2, <2>2, <3>2, <3>4 DEF T!After
    <3> QED BY <1>2, <2>0, <2>2, <3>5, <1>0 DEF Inv, T!Slots, Rows, T!NoRow, T!LiveRow, T!Shall, T!Effect, T!Expected, T!Cutoff, T!CountOf, T!AmtOf
  <2>3. CASE s.product = "ordinary" /\ ~s.manual
    <3>1. T!UntypedFound(t, "1to31") = "c31" BY <2>3 DEF Inv, T!UntypedFound, T!NoRow, T!LiveRow
    <3>2. T!After(s, e).slots = t
      BY <1>2, <2>3, <3>1 DEF Inv, T!After, T!PostUntyped, T!LiveRow
    <3> QED BY <1>2, <2>0, <2>3, <3>2, <1>0 DEF Inv, T!Slots, Rows, T!NoRow, T!LiveRow, T!Shall, T!Effect, T!Expected, T!Cutoff, T!CountOf, T!AmtOf
  <2> QED BY <1>2, <2>1, <2>2, <2>3 DEF T!Legal
<1>3. CASE e.event = "net"
  <2> DEFINE a == IF e.negative THEN -5 ELSE 7
  <2>0. T!After(s, e).product = "net" /\ T!After(s, e).manual = s.manual
        /\ T!After(s, e).slots = T!PostUntyped(t, "1to31", a) BY <1>3 DEF T!After
  <2>n. e.negative \in BOOLEAN BY <1>3 DEF Events
  <2>1. CASE s.product = "none"
    <3>1. T!UntypedFound(t, "1to31") = "none" BY <2>1 DEF Inv, T!UntypedFound, T!Slots, T!NoRow
    <3>2. T!PostUntyped(t, "1to31", a) = [t EXCEPT ![IF e.negative THEN "d31" ELSE "c31"] = T!LiveRow(a)]
      BY <3>1, <2>n DEF T!PostUntyped, T!SlotOf
    <3> QED BY <1>3, <2>0, <2>1, <2>n, <3>2, <1>0 DEF Inv, T!Slots, Rows, T!NoRow, T!LiveRow, T!Shall, T!Effect, T!Expected, T!Cutoff, T!CountOf, T!AmtOf
  <2>2. CASE s.product = "net" /\ t["c31"] = T!LiveRow(7)
    <3>1. T!UntypedFound(t, "1to31") = "c31" BY <2>2 DEF Inv, T!UntypedFound, T!NoRow, T!LiveRow
    <3>2. T!PostUntyped(t, "1to31", a) =
            IF e.negative THEN [[t EXCEPT !["c31"] = T!NoRow] EXCEPT !["d31"] = T!LiveRow(-5)]
            ELSE t
      BY <2>2, <3>1, <2>n DEF T!PostUntyped, T!SlotOf, T!LiveRow
    <3> QED BY <1>3, <2>0, <2>2, <2>n, <3>2, <1>0 DEF Inv, T!Slots, Rows, T!NoRow, T!LiveRow, T!Shall, T!Effect, T!Expected, T!Cutoff, T!CountOf, T!AmtOf
  <2>3. CASE s.product = "net" /\ t["c31"] # T!LiveRow(7)
    <3>0. t["c31"] = T!NoRow /\ t["d31"] = T!LiveRow(-5) BY <2>3 DEF Inv
    <3>1. T!UntypedFound(t, "1to31") = "d31" BY <2>3, <3>0 DEF Inv, T!UntypedFound, T!NoRow, T!LiveRow
    <3>2. T!PostUntyped(t, "1to31", a) =
            IF e.negative THEN t
            ELSE [[t EXCEPT !["d31"] = T!NoRow] EXCEPT !["c31"] = T!LiveRow(7)]
      BY <3>0, <3>1, <2>n DEF T!PostUntyped, T!SlotOf, T!LiveRow
    <3> QED BY <1>3, <2>0, <2>3, <2>n, <3>0, <3>2, <1>0 DEF Inv, T!Slots, Rows, T!NoRow, T!LiveRow, T!Shall, T!Effect, T!Expected, T!Cutoff, T!CountOf, T!AmtOf
  <2> QED BY <1>3, <2>1, <2>2, <2>3 DEF T!Legal
<1>4. CASE e.event = "split"
  <2> DEFINE a == IF e.earns THEN 7 ELSE 0
             b == IF e.owes THEN -5 ELSE 0
             u == T!PostTyped(t, FALSE, a)
  <2>0. T!After(s, e).product = "split" /\ T!After(s, e).manual = s.manual
        /\ T!After(s, e).slots = T!PostTyped(u, TRUE, b) BY <1>4 DEF T!After
  <2>n. e.earns \in BOOLEAN /\ e.owes \in BOOLEAN BY <1>4 DEF Events
  <2>1. s.product \in {"none", "split"} BY <1>4 DEF T!Legal
  <2>2. /\ s.manual = FALSE
        /\ t["c24"] = T!NoRow /\ t["c25"] = T!NoRow
        /\ t["c31"] \in {T!NoRow, T!LiveRow(7)}
        /\ t["d31"] \in {T!NoRow, T!LiveRow(-5)}
    BY <2>1, <1>0 DEF Inv, T!Slots
  <2>3. /\ u \in [T!Slots -> Rows]
        /\ u["c24"] = T!NoRow /\ u["c25"] = T!NoRow
        /\ u["c31"] = IF e.earns THEN T!LiveRow(7) ELSE T!NoRow
        /\ u["d31"] = t["d31"]
    <3>1. T!TypedFound(t, FALSE) = IF t["c31"].live THEN "c31" ELSE "none"
      BY <2>2 DEF T!TypedFound, T!NoRow
    <3>2. CASE t["c31"] = T!NoRow
      <4>1. T!TypedFound(t, FALSE) = "none" BY <3>1, <3>2 DEF T!NoRow
      <4>2. u = IF e.earns THEN [t EXCEPT !["c31"] = T!LiveRow(7)] ELSE t
        BY <4>1, <2>n DEF T!PostTyped, T!SlotOf
      <4> QED BY <4>2, <2>2, <3>2, <1>0 DEF T!Slots, Rows, T!LiveRow, T!NoRow
    <3>3. CASE t["c31"] = T!LiveRow(7)
      <4>1. T!TypedFound(t, FALSE) = "c31" BY <3>1, <3>3 DEF T!LiveRow
      <4>2. u = IF e.earns THEN t ELSE [t EXCEPT !["c31"] = T!NoRow]
        BY <4>1, <3>3, <2>n DEF T!PostTyped, T!SlotOf, T!LiveRow
      <4> QED BY <4>2, <2>2, <3>3, <1>0 DEF T!Slots, Rows, T!LiveRow, T!NoRow
    <3> QED BY <3>2, <3>3, <2>2
  <2>4. /\ T!PostTyped(u, TRUE, b) \in [T!Slots -> Rows]
        /\ T!PostTyped(u, TRUE, b)["c24"] = T!NoRow
        /\ T!PostTyped(u, TRUE, b)["c25"] = T!NoRow
        /\ T!PostTyped(u, TRUE, b)["c31"] = u["c31"]
        /\ T!PostTyped(u, TRUE, b)["d31"] = IF e.owes THEN T!LiveRow(-5) ELSE T!NoRow
    <3>1. T!TypedFound(u, TRUE) = IF u["d31"].live THEN "d31" ELSE "none"
      BY DEF T!TypedFound
    <3>2. CASE u["d31"] = T!NoRow
      <4>1. T!TypedFound(u, TRUE) = "none" BY <3>1, <3>2 DEF T!NoRow
      <4>2. T!PostTyped(u, TRUE, b) = IF e.owes THEN [u EXCEPT !["d31"] = T!LiveRow(-5)] ELSE u
        BY <4>1, <2>n DEF T!PostTyped, T!SlotOf
      <4> QED BY <4>2, <2>3, <3>2 DEF T!Slots, Rows, T!LiveRow, T!NoRow
    <3>3. CASE u["d31"] = T!LiveRow(-5)
      <4>1. T!TypedFound(u, TRUE) = "d31" BY <3>1, <3>3 DEF T!LiveRow
      <4>2. T!PostTyped(u, TRUE, b) = IF e.owes THEN u ELSE [u EXCEPT !["d31"] = T!NoRow]
        BY <4>1, <3>3, <2>n DEF T!PostTyped, T!SlotOf, T!LiveRow
      <4> QED BY <4>2, <2>3, <3>3 DEF T!Slots, Rows, T!LiveRow, T!NoRow
    <3> QED BY <3>2, <3>3, <2>2, <2>3
  <2> QED BY <1>4, <2>0, <2>2, <2>3, <2>4, <2>n DEF Inv, Rows, T!LiveRow, T!NoRow, T!Shall, T!Effect, T!Expected, T!Cutoff, T!CountOf, T!AmtOf
<1> QED BY <1>1, <1>2, <1>3, <1>4 DEF Events

LEMMA RuleInv ==
  ASSUME NEW s, Inv(s)
  PROVE  RuleAt(s)
BY StepInv DEF RuleAt

THEOREM RuleProved == KeepsRule
<1>1. RuleInit => Inv(state) BY InitInv DEF RuleInit
<1>2. Inv(state) /\ [RuleNext]_state => Inv(state)'
  BY StepInv DEF RuleNext
<1>3. Inv(state) => RuleAt(state) BY RuleInv
<1> QED BY <1>1, <1>2, <1>3, PTL DEF KeepsRule, RuleSpec
====
