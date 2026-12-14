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
  BY <1>1 DEF T!Shall, T!Effect, T!After, T!Released
<1>2. CASE e.event = "approve"
  <2>1. e.event # "submit" BY <1>2
  <2>2. CASE T!ApproveAccepted(s, e)
    BY <1>2, <2>1, <2>2 DEF T!Shall, T!Effect, T!After, T!Released, T!ApproveAccepted
  <2>3. CASE ~T!ApproveAccepted(s, e)
    BY <1>2, <2>1, <2>3 DEF T!Shall, T!Effect, T!While
  <2> QED BY <2>2, <2>3
<1> QED BY <1>1, <1>2 DEF Events

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule

\* a's record and c's record hold the same change; c's flag sub says
\* exactly whether a's maker is set.
Same(x, y) ==
  /\ x.maker = y.maker
  /\ x.status = y.state
  /\ x.checker = y.checker
  /\ x.applied = y.applied
  /\ y.sub \in BOOLEAN
  /\ (y.sub <=> x.maker # Missing)

LEMMA StartSame == Same(F!Start, T!Start)
BY DEF Same, F!Start, T!Start

\* The two approvals pass under the same conditions.
LEMMA ApproveSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y)
  PROVE  F!ApprovalRuns(x, e) = T!ApproveAccepted(y, e)
BY DEF Same, F!ApprovalRuns, F!ResendApprovalRuns, F!InboxApprovalRuns,
       F!Waiting, F!HoldsCheckerPerm, T!ApproveAccepted

\* From two such states, each event leads to two such states.
LEMMA StepSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y), T!Legal(y, e)
  PROVE  Same(F!After(x, e), T!After(y, e))
<1>1. CASE e.event = "submit"
  <2>1. e.maker \in User BY <1>1 DEF Events
  <2>2. e.maker # Missing BY <2>1, UserNotMissing
  <2> QED BY <1>1, <2>2 DEF Same, F!After, T!After
<1>2. CASE e.event = "approve"
  <2>1. e.event # "submit" BY <1>2
  <2>2. F!ApprovalRuns(x, e) = T!ApproveAccepted(y, e) BY ApproveSame
  <2>3. CASE T!ApproveAccepted(y, e)
    <3>1. y.sub BY <2>1 DEF T!Legal
    <3> QED BY <1>2, <2>1, <2>2, <2>3, <3>1 DEF Same, F!After, T!After
  <2>4. CASE ~T!ApproveAccepted(y, e)
    <3>1. F!After(x, e) = x BY <1>2, <2>1, <2>2, <2>4 DEF F!After
    <3>2. T!After(y, e) = y BY <2>1, <2>4 DEF T!After
    <3> QED BY <3>1, <3>2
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
<1>0. F!ApprovalRuns(x, e) = T!ApproveAccepted(y, e) BY ApproveSame
<1>1. F!Legal(x, e) = T!Legal(y, e)
  <2>1. CASE e.event = "submit" BY <2>1 DEF Same, F!Legal, T!Legal
  <2>2. CASE e.event = "approve"
    <3>1. e.event # "submit" BY <2>2
    <3> QED BY <2>2, <3>1 DEF Same, F!Legal, T!Legal
  <2> QED BY <2>1, <2>2 DEF Events
<1>2. (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
  BY DEF Same, F!When, T!When, F!While, T!While
<1>3. ASSUME F!Legal(x, e) PROVE F!Effect(x, e) = T!Effect(y, e)
  <2>0. T!Legal(y, e) BY <1>1, <1>3
  <2>1. CASE e.event = "submit"
    <3>1. Same(F!After(x, e), T!After(y, e)) BY <2>0, StepSame
    <3> QED BY <2>1, <3>1 DEF Same, F!Effect, T!Effect
  <2>2. CASE e.event = "approve"
    <3>1. e.event # "submit" BY <2>2
    <3>2. Same(F!After(x, e), T!After(y, e)) BY <2>0, StepSame
    <3>3. CASE T!ApproveAccepted(y, e)
      <4>1. F!ApprovalRuns(x, e) = TRUE
        BY <1>0, <3>3 DEF F!ApprovalRuns, F!ResendApprovalRuns, F!InboxApprovalRuns, F!Waiting, F!HoldsCheckerPerm
      <4> QED BY <2>2, <3>1, <3>2, <3>3, <4>1 DEF Same, F!Effect, T!Effect
    <3>4. CASE ~T!ApproveAccepted(y, e)
      <4>1. F!After(x, e) = x BY <1>0, <2>2, <3>1, <3>4 DEF F!After
      <4>2. ~F!ApprovalRuns(x, e) BY <1>0, <3>4
      <4>3. F!ApprovalRuns(x, e) = FALSE
        BY <4>2 DEF F!ApprovalRuns, F!ResendApprovalRuns, F!InboxApprovalRuns, F!Waiting, F!HoldsCheckerPerm
      <4> QED BY <2>2, <3>1, <3>4, <4>1, <4>3 DEF Same, F!Effect, T!Effect
    <3> QED BY <3>3, <3>4
  <2> QED BY <2>1, <2>2 DEF Events
<1>4. \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
  <2>1. CASE e.event = "submit" BY <2>1 DEF F!Shall, T!Shall, F!Released, T!Released
  <2>2. CASE e.event = "approve"
    <3>1. e.event # "submit" BY <2>2
    <3> QED BY <2>2, <3>1 DEF Same, F!Shall, T!Shall, F!Released, T!Released, F!Waiting
  <2> QED BY <2>1, <2>2 DEF Events
<1> QED BY <1>1, <1>2, <1>3, <1>4

THEOREM AgreementProved == Agrees
<1>1. AgreeInit => Same(first, other) BY StartSame DEF AgreeInit
<1>2. Same(first, other) /\ [AgreeNext]_<<first, other>> => Same(first, other)'
  BY StepSame DEF AgreeNext, Same
<1>3. Same(first, other) => AgreeAt(first, other) BY AgreeSame
<1> QED BY <1>1, <1>2, <1>3, PTL DEF Agrees, AgreeSpec
====
