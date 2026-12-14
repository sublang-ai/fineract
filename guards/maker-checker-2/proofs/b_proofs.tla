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

\* The rule holds of the model's effect in every state, reached or not.
LEMMA RuleAnyState == \A s : RuleAt(s)
<1> SUFFICES ASSUME NEW s, NEW e \in Events,
                    T!Legal(s, e), T!When(e), T!While(s, e)
             PROVE  T!Shall(s, e, T!Effect(s, e))
  BY DEF RuleAt
<1>1. CASE e.event = "submit"
  BY <1>1 DEF T!Shall, T!Effect, T!After, T!Released
<1>2. CASE e.event = "approve"
  <2>1. CASE T!ApprovalPasses(s, e)
    BY <1>2, <2>1 DEF T!Shall, T!Effect, T!After, T!Released, T!ApprovalPasses
  <2>2. CASE ~T!ApprovalPasses(s, e)
    BY <1>2, <2>2 DEF T!Shall, T!Effect, T!After, T!While
  <2> QED BY <2>1, <2>2
<1> QED BY <1>1, <1>2 DEF Events

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule

\* a's record and b's record hold the same change; b's flag of submission
\* says whether a's maker is set.
Same(x, y) ==
  /\ x.maker = y.maker
  /\ x.status = y.state
  /\ x.checker = y.checker
  /\ x.applied = y.applied
  /\ y.submitted = (x.maker # Missing)

\* The two approvals get through under the same conditions.
LEMMA PassSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, e.event = "approve", Same(x, y)
  PROVE  F!ApprovalRuns(x, e) = T!ApprovalPasses(y, e)
<1>1. e.resend \in BOOLEAN BY DEF Events
<1> QED BY <1>1 DEF Same, F!ApprovalRuns, F!ResendApprovalRuns, F!InboxApprovalRuns,
                    F!Waiting, F!HoldsCheckerPerm, T!ApprovalPasses

\* From two such states, each event legal in b leads to two such states.
LEMMA StepSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y), T!Legal(y, e)
  PROVE  Same(F!After(x, e), T!After(y, e))
<1>1. CASE e.event = "submit"
  <2>1. e.maker \in User BY <1>1 DEF Events
  <2>2. e.maker # Missing BY <2>1, UserNotMissing
  <2> QED BY <1>1, <2>2 DEF Same, F!After, T!After
<1>2. CASE e.event = "approve"
  <2>1. F!ApprovalRuns(x, e) = T!ApprovalPasses(y, e) BY <1>2, PassSame
  <2>2. y.submitted BY <1>2 DEF T!Legal
  <2>3. CASE T!ApprovalPasses(y, e)
    BY <1>2, <2>1, <2>2, <2>3 DEF Same, F!After, T!After
  <2>4. CASE ~T!ApprovalPasses(y, e)
    BY <1>2, <2>1, <2>4 DEF Same, F!After, T!After
  <2> QED BY <2>3, <2>4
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
<1>1. F!Legal(x, e) = T!Legal(y, e)
  BY DEF Same, F!Legal, T!Legal, Events
<1>2. (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
  BY DEF Same, F!When, T!When, F!While, T!While, Events
<1>3. ASSUME T!Legal(y, e) PROVE F!Effect(x, e) = T!Effect(y, e)
  <2>1. Same(F!After(x, e), T!After(y, e)) BY <1>3, StepSame
  <2>2. CASE e.event = "submit"
    BY <2>1, <2>2 DEF Same, F!Effect, T!Effect
  <2>3. CASE e.event = "approve"
    <3>1. F!ApprovalRuns(x, e) = T!ApprovalPasses(y, e) BY <2>3, PassSame
    <3> QED BY <2>1, <2>3, <3>1 DEF Same, F!Effect, T!Effect
  <2> QED BY <2>2, <2>3 DEF Events
<1>4. \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
  <2> SUFFICES ASSUME NEW f PROVE F!Shall(x, e, f) = T!Shall(y, e, f) OBVIOUS
  <2>1. CASE e.event = "submit"
    BY <2>1 DEF F!Shall, T!Shall, F!Released, T!Released
  <2>2. CASE e.event = "approve"
    BY <2>2 DEF Same, F!Shall, T!Shall, F!Released, T!Released, F!Waiting
  <2> QED BY <2>1, <2>2 DEF Events
<1> QED BY <1>1, <1>2, <1>3, <1>4

THEOREM AgreementProved == Agrees
<1>1. AgreeInit => Same(first, other) BY DEF AgreeInit, Same, F!Start, T!Start
<1>2. Same(first, other) /\ [AgreeNext]_<<first, other>> => Same(first, other)'
  BY StepSame DEF AgreeNext, Same
<1>3. Same(first, other) => AgreeAt(first, other) BY AgreeSame
<1> QED BY <1>1, <1>2, <1>3, PTL DEF Agrees, AgreeSpec
====
