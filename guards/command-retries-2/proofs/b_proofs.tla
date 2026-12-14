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

\* A fresh request is refused at a processed or an open row, and the retry
\* only saves the result whatever row it finds.
LEMMA RuleAnyState == \A s : RuleAt(s)
BY DEF RuleAt, T!When, T!While, T!AttemptScope, T!Written, T!Processed, T!Shall, T!Effect

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule

\* Field domains make the EXCEPT updates total. The only paused call
\* names a scope with a row, either processed or still under processing.
Same(x, y) ==
  /\ DOMAIN x = {"young", "old", "stuck", "pend"}
  /\ DOMAIN y = {"young", "old", "open", "pending"}
  /\ x.young = y.young /\ x.old = y.old
  /\ x.stuck = y.open /\ x.pend = y.pending
  /\ x.pend = Missing \/ (x.pend \in Scope /\ x.pend \in F!Taken(x))

LEMMA StepSame ==
  ASSUME NEW x, NEW y, NEW e \in Events, Same(x, y), F!Legal(x, e)
  PROVE Same(F!After(x, e), T!After(y, e))
<1>1. CASE e.event = "submit"
  <2>1. e.target \in Scope /\ (e.failure = 0 \/ e.failure = 1 \/ e.failure = 2)
    BY <1>1 DEF Events
  <2>2. CASE e.target \in F!Taken(x)
    BY <1>1, <2>2 DEF Same, F!After, T!After, F!Taken, F!Processed, T!Processed
  <2>3. CASE e.target \notin F!Taken(x)
    BY <1>1, <2>1, <2>3 DEF Same, F!After, T!After, F!Taken, F!Processed, T!Processed
  <2> QED BY <2>2, <2>3
<1>2. CASE e.event = "retry"
  BY <1>2 DEF Same, F!Legal, F!After, T!After, F!Taken, F!Processed, T!Processed
<1>3. CASE e.event = "elapse"
  BY <1>3 DEF Same, F!After, T!After
<1>4. CASE e.event = "purge"
  BY <1>4 DEF Same, F!After, T!After
<1> QED BY <1>1, <1>2, <1>3, <1>4 DEF Events

LEMMA AgreeSame ==
  ASSUME NEW x, NEW y, Same(x, y)
  PROVE AgreeAt(x, y)
<1>1. ASSUME NEW e \in Events, F!Legal(x, e)
      PROVE F!Effect(x, e) = T!Effect(y, e)
  <2>1. CASE e.event = "submit"
    BY <2>1 DEF Same, F!Effect, T!Effect, F!Processed, T!Processed
  <2>2. CASE e.event = "retry"
    BY <1>1, <2>2 DEF Same, F!Legal, F!Effect, T!Effect, F!Taken, F!Processed, T!Processed
  <2>3. CASE e.event = "elapse" \/ e.event = "purge"
    BY <2>3 DEF F!Effect, T!Effect
  <2> QED BY <2>1, <2>2, <2>3 DEF Events
<1> QED BY <1>1, ScopeNotMissing DEF AgreeAt, Same, F!Legal, T!Legal, F!When, T!When,
             F!While, T!While, F!Guarded, T!AttemptScope, T!Written, F!Processed, T!Processed,
             F!Shall, T!Shall

THEOREM AgreementProved == Agrees
<1>1. AgreeInit => Same(first, other) BY DEF AgreeInit, Same, F!Start, T!Start
<1>2. Same(first, other) /\ [AgreeNext]_<<first, other>> => Same(first, other)'
  BY StepSame DEF AgreeNext, Same
<1>3. Same(first, other) => AgreeAt(first, other) BY AgreeSame
<1> QED BY <1>1, <1>2, <1>3, PTL DEF Agrees, AgreeSpec
====
