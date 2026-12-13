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

\* The rule holds of the model's effect at one event, in any state.
LEMMA RuleOne ==
  ASSUME NEW s, NEW e \in Events
  PROVE  (T!Legal(s, e) /\ T!When(e) /\ T!While(s, e)) => T!Shall(s, e, T!Effect(s, e))
<1>1. CASE e.event = "postInterest"
  BY <1>1 DEF Events, T!Effect, T!Shall, T!RuleSide, T!RuleContra
<1>2. CASE e.event = "chargeOverdraftInterest"
  BY <1>2 DEF Events, T!Effect, T!Shall, T!RuleSide, T!RuleContra
<1>3. CASE e.event = "deposit"
  BY <1>3 DEF Events, T!Effect, T!Shall, T!RuleSide, T!RuleContra
<1>4. CASE e.event = "withdraw"
  BY <1>4 DEF Events, T!Effect, T!Shall, T!RuleSide, T!RuleContra
<1> QED BY <1>1, <1>2, <1>3, <1>4 DEF Events

\* The rule holds of the model's effect in every state, reached or not.
LEMMA RuleAnyState == \A s : RuleAt(s)
BY RuleOne DEF RuleAt

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule
====
