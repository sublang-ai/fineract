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

\* The rule holds of the model's effect in every state, reached or not.
LEMMA RuleAnyState == \A s : RuleAt(s)
<1> SUFFICES ASSUME NEW s, NEW e \in Events
             PROVE  (T!Legal(s, e) /\ T!When(e) /\ T!While(s, e)) => T!Shall(s, e, T!Effect(s, e))
  BY DEF RuleAt
<1>1. CASE e.event = "close"
  BY <1>1 DEF Events, T!Legal, T!When, T!While, T!Shall, T!Effect
<1>2. CASE e.event = "reconcile"
  BY <1>2 DEF Events, T!Legal, T!When, T!While, T!Shall, T!Effect, T!Due, T!LegCounts, T!NoRows
<1> QED BY <1>1, <1>2 DEF Events

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule

\* Both models keep the single state "fresh"; at it they give the same answers.
LEMMA AgreeAny == \A x, y : AgreeAt(x, y)
<1> SUFFICES ASSUME NEW x, NEW y, NEW e \in Events
             PROVE  /\ F!Legal(x, e) = T!Legal(y, e)
                    /\ F!Legal(x, e) =>
                         /\ (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
                         /\ F!Effect(x, e) = T!Effect(y, e)
                         /\ (F!When(e) /\ F!While(x, e)) =>
                              \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
  BY DEF AgreeAt
<1>1. CASE e.event = "close"
  BY <1>1 DEF Events, F!Legal, T!Legal, F!When, T!When, F!While, T!While,
              F!Effect, T!Effect, F!Shall, T!Shall
<1>2. CASE e.event = "reconcile"
  <2>1. F!PortionsDue(e) = T!Due(e)
    BY <1>2 DEF Events, F!PortionsDue, T!Due, T!LegCounts, T!NoRows
  <2>2. F!PortionsDue(e) = (IF e.stage = 0 \/ e.stage = 2 THEN T!LegCounts(e.split) ELSE T!NoRows)
    BY <1>2 DEF Events, F!PortionsDue, T!LegCounts, T!NoRows
  <2>3. F!Effect(x, e) = T!Effect(y, e)
    BY <1>2, <2>2 DEF Events, F!Effect, T!Effect, T!LegCounts, T!NoRows
  <2>4. \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
    BY <1>2, <2>1 DEF F!Shall, T!Shall
  <2> QED BY <1>2, <2>3, <2>4 DEF F!Legal, T!Legal, F!When, T!When, F!While, T!While
<1> QED BY <1>1, <1>2 DEF Events

THEOREM AgreementProved == Agrees
<1>1. AgreeAt(first, other) BY AgreeAny
<1> QED BY <1>1, PTL DEF Agrees
====
