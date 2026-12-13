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

\* b's invariant: a retry is pending exactly when pf is 1 or 2; then pt is a
\* scope, committed after a lost acknowledgement and not committed after a
\* rolled back flush.
Inv(s) ==
  \/ s.pf = 0 /\ s.pt = Missing
  \/ s.pf = 1 /\ s.pt \in Scope /\ s.pt \in s.committed
  \/ s.pf = 2 /\ s.pt \in Scope /\ s.pt \notin s.committed

LEMMA InvInit == Inv(T!Start)
BY DEF Inv, T!Start

LEMMA InvStep ==
  ASSUME NEW s, NEW e \in Events, Inv(s), T!Legal(s, e)
  PROVE  Inv(T!After(s, e))
<1>1. CASE e \in [event : {"submit"}, target : Scope, failure : (0..2)]
  <2>1. e.event = "submit" /\ e.target \in Scope /\ e.failure \in 0..2 BY <1>1
  <2>2. CASE e.target \in s.committed BY <2>1, <2>2 DEF Inv, T!After
  <2>3. CASE e.target \notin s.committed /\ e.target \in s.stuck BY <2>1, <2>3 DEF Inv, T!After
  <2>4. CASE e.target \notin s.committed /\ e.target \notin s.stuck /\ e.failure = 0
    BY <2>1, <2>4 DEF Inv, T!After
  <2>5. CASE e.target \notin s.committed /\ e.target \notin s.stuck /\ e.failure = 1
    BY <2>1, <2>5 DEF Inv, T!After
  <2>6. CASE e.target \notin s.committed /\ e.target \notin s.stuck /\ e.failure = 2
    BY <2>1, <2>6 DEF Inv, T!After
  <2> QED BY <2>1, <2>2, <2>3, <2>4, <2>5, <2>6
<1>2. CASE e \in [event : {"retry"}]
  <2>1. e.event = "retry" /\ s.pf # 0 BY <1>2 DEF T!Legal
  <2>2. CASE s.pf = 1 BY <2>1, <2>2 DEF Inv, T!After
  <2>3. CASE s.pf = 2 BY <2>1, <2>3 DEF Inv, T!After
  <2> QED BY <2>1, <2>2, <2>3 DEF Inv
<1> QED BY <1>1, <1>2 DEF Events

\* In every state that keeps the invariant, the rule holds of the model's effect.
LEMMA RuleInv ==
  ASSUME NEW s, Inv(s)
  PROVE  RuleAt(s)
<1>1. ASSUME NEW e \in Events, T!Legal(s, e), T!When(e), T!While(s, e)
      PROVE  T!Shall(s, e, T!Effect(s, e))
  <2>1. CASE e \in [event : {"submit"}, target : Scope, failure : (0..2)]
    <3>1. e.event = "submit" /\ e.target \in s.committed BY <2>1, <1>1 DEF T!While, T!Target
    <3> QED BY <3>1 DEF T!Shall, T!Effect
  <2>2. CASE e \in [event : {"retry"}]
    <3>1. e.event = "retry" /\ s.pf # 0 /\ s.pt \in s.committed
      BY <2>2, <1>1 DEF T!Legal, T!While, T!Target
    <3>2. s.pf = 1 BY <3>1 DEF Inv
    <3> QED BY <3>1, <3>2 DEF T!Shall, T!Effect
  <2> QED BY <2>1, <2>2 DEF Events
<1> QED BY <1>1 DEF RuleAt

THEOREM RuleProved == KeepsRule
<1>1. RuleInit => Inv(state) BY InvInit DEF RuleInit
<1>2. Inv(state) /\ [RuleNext]_state => Inv(state)'
  BY InvStep DEF RuleNext
<1>3. Inv(state) => RuleAt(state) BY RuleInv
<1> QED BY <1>1, <1>2, <1>3, PTL DEF KeepsRule, RuleSpec

\* a's record and b's record hold the same scopes, and b keeps its invariant.
Fields(x, y) ==
  /\ x.done = y.committed
  /\ x.under = y.stuck
  /\ x.pending = y.pt
Same(x, y) == Fields(x, y) /\ Inv(y)

LEMMA SameInit == Same(F!Start, T!Start)
BY DEF Same, Fields, Inv, F!Start, T!Start

\* The two translations agree on which events are legal.
LEMMA LegalSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y)
  PROVE  F!Legal(x, e) = T!Legal(y, e)
<1>1. (x.pending # Missing) = (y.pf # 0) BY ScopeNotMissing DEF Same, Fields, Inv
<1> QED BY <1>1 DEF F!Legal, T!Legal, Events

LEMMA StepSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y), T!Legal(y, e)
  PROVE  Same(F!After(x, e), T!After(y, e))
<1>1. Inv(T!After(y, e)) BY InvStep DEF Same
<1>2. Fields(F!After(x, e), T!After(y, e))
  <2>1. CASE e \in [event : {"submit"}, target : Scope, failure : (0..2)]
    <3>1. e.event = "submit" /\ e.target \in Scope /\ e.failure \in 0..2 BY <2>1
    <3>2. CASE e.target \in y.committed
      BY <3>1, <3>2 DEF Same, Fields, F!After, T!After, F!Refused
    <3>3. CASE e.target \notin y.committed /\ e.target \in y.stuck
      BY <3>1, <3>3 DEF Same, Fields, F!After, T!After, F!Refused
    <3>4. CASE e.target \notin y.committed /\ e.target \notin y.stuck /\ e.failure = 0
      BY <3>1, <3>4 DEF Same, Fields, F!After, T!After, F!Refused
    <3>5. CASE e.target \notin y.committed /\ e.target \notin y.stuck /\ e.failure = 1
      BY <3>1, <3>5 DEF Same, Fields, F!After, T!After, F!Refused
    <3>6. CASE e.target \notin y.committed /\ e.target \notin y.stuck /\ e.failure = 2
      BY <3>1, <3>6 DEF Same, Fields, F!After, T!After, F!Refused
    <3> QED BY <3>1, <3>2, <3>3, <3>4, <3>5, <3>6
  <2>2. CASE e \in [event : {"retry"}]
    <3>1. e.event = "retry" /\ y.pf # 0 BY <2>2 DEF T!Legal
    <3>2. CASE y.pf = 1
      <4>1. x.pending \in x.done BY <3>2 DEF Same, Fields, Inv
      <4> QED BY <3>1, <3>2, <4>1 DEF Same, Fields, F!After, T!After
    <3>3. CASE y.pf = 2
      <4>1. x.pending \notin x.done BY <3>3 DEF Same, Fields, Inv
      <4> QED BY <3>1, <3>3, <4>1 DEF Same, Fields, F!After, T!After
    <3> QED BY <3>1, <3>2, <3>3 DEF Same, Inv
  <2> QED BY <2>1, <2>2 DEF Events
<1> QED BY <1>1, <1>2 DEF Same

\* At two such states, the two translations give the same four answers.
LEMMA AgreeSame ==
  ASSUME NEW x, NEW y, Same(x, y)
  PROVE  AgreeAt(x, y)
<1>1. ASSUME NEW e \in Events, F!Legal(x, e)
      PROVE  /\ (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
             /\ F!Effect(x, e) = T!Effect(y, e)
             /\ (F!When(e) /\ F!While(x, e)) =>
                  \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
  <2>0. T!Legal(y, e) BY <1>1, LegalSame
  <2>1. CASE e \in [event : {"submit"}, target : Scope, failure : (0..2)]
    <3>1. e.event = "submit" /\ e.target \in Scope /\ e.failure \in 0..2 BY <2>1
    <3>2. F!While(x, e) = T!While(y, e) BY <3>1 DEF Same, Fields, F!While, T!While, T!Target
    <3>3. F!Effect(x, e) = T!Effect(y, e)
      <4>1. CASE e.target \in y.committed
        BY <3>1, <4>1 DEF Same, Fields, F!Effect, T!Effect, F!Refused
      <4>2. CASE e.target \notin y.committed /\ e.target \in y.stuck
        BY <3>1, <4>2 DEF Same, Fields, F!Effect, T!Effect, F!Refused
      <4>3. CASE e.target \notin y.committed /\ e.target \notin y.stuck /\ e.failure = 2
        BY <3>1, <4>3 DEF Same, Fields, F!Effect, T!Effect, F!Refused
      <4>4. CASE e.target \notin y.committed /\ e.target \notin y.stuck /\ e.failure # 2
        BY <3>1, <4>4 DEF Same, Fields, F!Effect, T!Effect, F!Refused
      <4> QED BY <4>1, <4>2, <4>3, <4>4
    <3> QED BY <3>2, <3>3 DEF F!When, T!When, F!Shall, T!Shall
  <2>2. CASE e \in [event : {"retry"}]
    <3>1. e.event = "retry" /\ y.pf # 0 BY <2>2, <2>0 DEF T!Legal
    <3>2. F!While(x, e) = T!While(y, e) BY <3>1 DEF Same, Fields, F!While, T!While, T!Target
    <3>3. F!Effect(x, e) = T!Effect(y, e)
      <4>1. CASE y.pf = 1
        <5>1. x.pending \in x.done BY <4>1 DEF Same, Fields, Inv
        <5> QED BY <3>1, <4>1, <5>1 DEF F!Effect, T!Effect
      <4>2. CASE y.pf = 2
        <5>1. x.pending \notin x.done BY <4>2 DEF Same, Fields, Inv
        <5> QED BY <3>1, <4>2, <5>1 DEF F!Effect, T!Effect
      <4> QED BY <3>1, <4>1, <4>2 DEF Same, Fields, Inv
    <3> QED BY <3>2, <3>3 DEF F!When, T!When, F!Shall, T!Shall
  <2> QED BY <2>1, <2>2 DEF Events
<1>2. ASSUME NEW e \in Events PROVE F!Legal(x, e) = T!Legal(y, e) BY LegalSame
<1> QED BY <1>1, <1>2 DEF AgreeAt

THEOREM AgreementProved == Agrees
<1>1. AgreeInit => Same(first, other) BY SameInit DEF AgreeInit
<1>2. Same(first, other) /\ [AgreeNext]_<<first, other>> => Same(first, other)'
  BY StepSame DEF AgreeNext
<1>3. Same(first, other) => AgreeAt(first, other) BY AgreeSame
<1> QED BY <1>1, <1>2, <1>3, PTL DEF Agrees, AgreeSpec
====
