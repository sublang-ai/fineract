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

\* The rule holds of the model's effect at one state and one event.
LEMMA RuleOne ==
  ASSUME NEW s, NEW e \in Events,
         T!Legal(s, e), T!When(e), T!While(s, e)
  PROVE  T!Shall(s, e, T!Effect(s, e))
<1>1. CASE e.event = "submit"
  BY <1>1 DEF T!Shall, T!Effect, T!After, T!Released, T!While
<1>2. CASE e.event = "approve"
  <2>1. CASE T!ApprovalRuns(s, e)
    <3>1. T!InboxApprovalRuns(s, e)
      BY <2>1 DEF T!ApprovalRuns, T!ResendApprovalRuns
    <3>2. T!Released(s, e) = T!InboxApprovalRuns(s, e)
      BY <1>2 DEF T!Released, T!InboxApprovalRuns, T!HoldsCheckerPerm
    <3>3. T!Released(s, e) BY <3>1, <3>2
    <3> QED BY <3>3 DEF T!Shall
  <2>2. CASE ~T!ApprovalRuns(s, e)
    <3>1. T!After(s, e) = s BY <1>2, <2>2 DEF T!After
    <3>2. T!Effect(s, e).applied = s.applied /\ T!Effect(s, e).state = s.status
      BY <1>2, <3>1 DEF T!Effect
    <3> QED BY <3>2 DEF T!Shall, T!While
  <2> QED BY <2>1, <2>2
<1> QED BY <1>1, <1>2 DEF Events

\* The rule holds of the model's effect in every state, reached or not.
LEMMA RuleAnyState == \A s : RuleAt(s)
BY RuleOne DEF RuleAt

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule
====
