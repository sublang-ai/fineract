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
<1> SUFFICES ASSUME NEW s, NEW e \in Events PROVE T!Shall(s, e, T!Effect(s, e))
  BY DEF RuleAt
<1>1. e.event = "closeDay" BY DEF Events
<1> QED BY <1>1 DEF T!Shall, T!Effect

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule

\* At any two states, the two translations give the same four answers.
LEMMA AgreeAny == \A x, y : AgreeAt(x, y)
<1> SUFFICES ASSUME NEW x, NEW y, NEW e \in Events
             PROVE  /\ F!Legal(x, e) = T!Legal(y, e)
                    /\ F!Legal(x, e) =>
                         /\ (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
                         /\ F!Effect(x, e) = T!Effect(y, e)
                         /\ (F!When(e) /\ F!While(x, e)) =>
                              \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
  BY DEF AgreeAt
<1>1. e.event = "closeDay" /\ e.fails \in BOOLEAN /\ e.skip \in BOOLEAN BY DEF Events
<1>2. F!Legal(x, e) = T!Legal(y, e) BY <1>1 DEF F!Legal, T!Legal
<1>3. (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
  BY DEF F!When, T!When, F!While, T!While
<1>4. (~F!Exhausted(e)) = ((~e.fails) \/ e.skip) BY <1>1 DEF F!Exhausted
<1>5. F!Effect(x, e) = T!Effect(y, e) BY <1>1, <1>4 DEF F!Effect, T!Effect
<1>6. \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f) BY DEF F!Shall, T!Shall
<1> QED BY <1>2, <1>3, <1>5, <1>6

THEOREM AgreementProved == Agrees
<1>1. AgreeAt(first, other) BY AgreeAny
<1> QED BY <1>1, PTL DEF Agrees
====
