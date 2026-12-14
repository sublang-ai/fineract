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
EXTENDS SpexStatements_b, TLAPS

\* For a legal split both legs are nonnegative. Testing each for positivity
\* preserves its amount, and the other side receives the full amount.
LEMMA Split ==
  \A e \in Events : e.overdrawn <= e.amount =>
    /\ T!OverdraftLeg(e) = e.overdrawn
    /\ T!ControlLeg(e) = e.amount - e.overdrawn
    /\ T!OtherLeg(e) = e.amount
BY DEF Events, T!OverdraftLeg, T!ControlLeg, T!OtherLeg

LEMMA RuleAnyState == \A s : RuleAt(s)
BY Split DEF RuleAt, T!Legal, T!Effect, T!Shall, T!RuleCredit, T!RuleOpposite

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule

\* Both models use the same split. The total is positive, so a's check
\* for an absent opposite account never suppresses the entry.
LEMMA SameLegs ==
  \A e \in Events : e.overdrawn <= e.amount =>
    /\ F!CodeOverdraftLeg(e) = T!OverdraftLeg(e)
    /\ F!CodeRestLeg(e) = T!ControlLeg(e)
    /\ F!CodeOverdraftLeg(e) + F!CodeRestLeg(e) = T!OtherLeg(e)
    /\ T!OtherLeg(e) # 0
BY DEF Events, F!CodeOverdraftLeg, F!CodeRestLeg,
       T!OverdraftLeg, T!ControlLeg, T!OtherLeg

\* Multiplying by the model's sign yields b's explicit debits or credits.
LEMMA SameEffect ==
  \A x, y : \A e \in Events : F!Legal(x, e) => F!Effect(x, e) = T!Effect(y, e)
BY SameLegs, Split DEF Events, F!Legal, F!Effect, F!CodeSide, F!CodeContra, T!Effect

\* Agreement of the rules covers every candidate effect, including entries
\* that either rule rejects.
LEMMA SameRule ==
  \A x, y : \A e \in Events : \A f : F!Shall(x, e, f) = T!Shall(y, e, f)
BY DEF Events, F!Shall, F!RuleSide, F!RuleContra, T!Shall, T!RuleCredit, T!RuleOpposite

LEMMA AgreeAnyStates == \A x, y : AgreeAt(x, y)
BY SameEffect, SameRule DEF AgreeAt, F!Legal, T!Legal, F!When, T!When, F!While, T!While

THEOREM AgreementProved == Agrees
<1>1. AgreeAt(first, other) BY AgreeAnyStates
<1> QED BY <1>1, PTL DEF Agrees
====
