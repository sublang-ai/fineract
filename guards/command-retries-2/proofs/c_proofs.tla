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
<1> SUFFICES ASSUME NEW s, NEW e \in Events,
                    T!Legal(s, e), T!When(e), T!While(s, e)
             PROVE  T!Shall(s, e, T!Effect(s, e))
  BY DEF RuleAt
<1>1. CASE e.event = "submit"
  BY <1>1 DEF T!While, T!Shall, T!Effect, T!SubmitRuns
<1>2. CASE e.event = "retry"
  BY <1>2 DEF T!While, T!Shall, T!Effect, T!RetryRuns
<1> QED BY <1>1, <1>2 DEF Events

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule

\* a's record and c's record hold the same committed scopes, the same scopes
\* left under processing, and the same pending retry.
Same(x, y) == x.done = y.written /\ x.under = y.under /\ x.pending = y.pending

\* From two such states, each event leads to two such states.
LEMMA StepSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y)
  PROVE  Same(F!After(x, e), T!After(y, e))
<1>1. CASE e.event = "submit"
  <2>1. e.failure \in 0..2 BY <1>1 DEF Events
  <2>2. F!Refused(x, e.target) <=> ~T!SubmitRuns(y, e)
    BY DEF Same, F!Refused, T!SubmitRuns
  <2>3. CASE F!Refused(x, e.target)
    BY <1>1, <2>2, <2>3 DEF Same, F!After, T!After
  <2>4. CASE ~F!Refused(x, e.target) /\ e.failure = 0
    BY <1>1, <2>2, <2>4 DEF Same, F!After, T!After
  <2>5. CASE ~F!Refused(x, e.target) /\ e.failure = 1
    BY <1>1, <2>2, <2>5 DEF Same, F!After, T!After
  <2>6. CASE ~F!Refused(x, e.target) /\ e.failure = 2
    BY <1>1, <2>2, <2>6 DEF Same, F!After, T!After
  <2> QED BY <2>1, <2>3, <2>4, <2>5, <2>6
<1>2. CASE e.event = "retry"
  BY <1>2 DEF Same, F!After, T!After, T!RetryRuns
<1> QED BY <1>1, <1>2 DEF Events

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
<1>1. CASE e.event = "submit"
  <2>1. e.failure \in 0..2 BY <1>1 DEF Events
  <2>2. F!Legal(x, e) = T!Legal(y, e) BY <1>1 DEF F!Legal, T!Legal
  <2>3. (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
    BY <1>1 DEF Same, F!When, T!When, F!While, T!While
  <2>4. F!Effect(x, e) = T!Effect(y, e)
    <3>1. F!Refused(x, e.target) <=> ~T!SubmitRuns(y, e)
      BY DEF Same, F!Refused, T!SubmitRuns
    <3>2. CASE F!Refused(x, e.target)
      BY <1>1, <3>1, <3>2 DEF Same, F!Effect, T!Effect
    <3>3. CASE ~F!Refused(x, e.target) /\ e.failure = 2
      BY <1>1, <3>1, <3>3 DEF Same, F!Effect, T!Effect
    <3>4. CASE ~F!Refused(x, e.target) /\ e.failure # 2
      BY <1>1, <3>1, <3>4 DEF Same, F!Effect, T!Effect
    <3> QED BY <3>2, <3>3, <3>4
  <2>5. \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
    BY DEF F!Shall, T!Shall
  <2> QED BY <2>2, <2>3, <2>4, <2>5
<1>2. CASE e.event = "retry"
  <2>2. F!Legal(x, e) = T!Legal(y, e) BY <1>2 DEF Same, F!Legal, T!Legal
  <2>3. (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
    BY <1>2 DEF Same, F!When, T!When, F!While, T!While
  <2>4. F!Effect(x, e) = T!Effect(y, e)
    BY <1>2 DEF Same, F!Effect, T!Effect, T!RetryRuns
  <2>5. \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
    BY DEF F!Shall, T!Shall
  <2> QED BY <2>2, <2>3, <2>4, <2>5
<1> QED BY <1>1, <1>2 DEF Events

THEOREM AgreementProved == Agrees
<1>1. AgreeInit => Same(first, other) BY DEF AgreeInit, Same, F!Start, T!Start
<1>2. Same(first, other) /\ [AgreeNext]_<<first, other>> => Same(first, other)'
  BY StepSame DEF AgreeNext, Same
<1>3. Same(first, other) => AgreeAt(first, other) BY AgreeSame
<1> QED BY <1>1, <1>2, <1>3, PTL DEF Agrees, AgreeSpec
====
