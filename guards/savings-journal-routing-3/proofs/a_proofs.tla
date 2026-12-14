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
EXTENDS SpexStatements_a, TLAPS

\* The two control legs are nonnegative and exhaust a positive amount,
\* even if one leg is zero. The opposite entry therefore always exists.
LEMMA Split ==
  \A e \in Events : e.overdrawn <= e.amount =>
    /\ T!CodeOverdraftLeg(e) = e.overdrawn
    /\ T!CodeRestLeg(e) = e.amount - e.overdrawn
    /\ T!CodeOverdraftLeg(e) + T!CodeRestLeg(e) = e.amount
    /\ e.amount # 0
BY DEF Events, T!CodeOverdraftLeg, T!CodeRestLeg

\* The model's sign and opposite account match the table for each movement.
LEMMA Routing ==
  \A e : T!When(e) =>
    /\ T!CodeSide(e) = T!RuleSide(e)
    /\ T!CodeContra(e) = T!RuleContra(e)
BY DEF T!When, T!CodeSide, T!RuleSide, T!CodeContra, T!RuleContra

LEMMA RuleAnyState == \A s : RuleAt(s)
BY Split, Routing DEF RuleAt, T!Legal, T!Effect, T!Shall

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule
====
