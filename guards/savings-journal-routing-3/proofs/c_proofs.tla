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

\* What the declaration says of every event's params.
LEMMA EventFacts ==
  ASSUME NEW e \in Events
  PROVE  /\ e.event \in {"postInterest", "chargeOverdraftInterest", "deposit", "withdraw"}
         /\ e.amount \in Int
         /\ e.overdrawn \in Int
         /\ e.overdrawn >= 0
         /\ e.accrual \in BOOLEAN
BY DEF Events

\* c's CodeOverdrawn is the overdrawn part itself, since it is never below zero.
LEMMA CodeOverdrawnIs ==
  ASSUME NEW e \in Events
  PROVE  T!CodeOverdrawn(e) = e.overdrawn
<1>1. e.overdrawn \in Int /\ e.overdrawn >= 0 BY EventFacts
<1> QED BY <1>1 DEF T!CodeOverdrawn

\* The rule holds of c's effect in every state, reached or not.
LEMMA RuleAnyState == \A s : RuleAt(s)
<1> SUFFICES ASSUME NEW s, NEW e \in Events,
                    T!Legal(s, e), T!When(e), T!While(s, e)
             PROVE  T!Shall(s, e, T!Effect(s, e))
  BY DEF RuleAt
<1>1. /\ e.event \in {"postInterest", "chargeOverdraftInterest", "deposit", "withdraw"}
      /\ e.amount \in Int
      /\ e.overdrawn \in Int
  BY EventFacts
<1>2. T!CodeOverdrawn(e) = e.overdrawn BY CodeOverdrawnIs
<1>3. CASE e.event = "postInterest"
  <2>1. T!Effect(s, e) =
          [overdraftControl |-> 0 - e.overdrawn,
           savingsControl   |-> 0 - (e.amount - e.overdrawn),
           contra           |-> IF e.accrual THEN T!InterestPayable ELSE T!InterestOnSavings,
           contraAmount     |-> e.amount]
    BY <1>2, <1>3 DEF T!Effect
  <2>2. T!RuleSide(e) = -1 BY <1>3 DEF T!RuleSide
  <2>3. T!RuleContra(e) = IF e.accrual THEN T!InterestPayable ELSE T!InterestOnSavings
    BY <1>3 DEF T!RuleContra
  <2> QED BY <1>1, <2>1, <2>2, <2>3 DEF T!Shall
<1>4. CASE e.event = "chargeOverdraftInterest"
  <2>1. T!Effect(s, e) =
          [overdraftControl |-> e.overdrawn,
           savingsControl   |-> e.amount - e.overdrawn,
           contra           |-> T!IncomeFromInterest,
           contraAmount     |-> 0 - e.amount]
    BY <1>2, <1>4 DEF T!Effect
  <2>2. T!RuleSide(e) = 1 BY <1>4 DEF T!RuleSide
  <2>3. T!RuleContra(e) = T!IncomeFromInterest BY <1>4 DEF T!RuleContra
  <2> QED BY <1>1, <2>1, <2>2, <2>3 DEF T!Shall
<1>5. CASE e.event = "deposit"
  <2>1. T!Effect(s, e) =
          [overdraftControl |-> 0 - e.overdrawn,
           savingsControl   |-> 0 - (e.amount - e.overdrawn),
           contra           |-> IF e.transfer THEN T!LiabilityTransfer ELSE T!SavingsReference,
           contraAmount     |-> e.amount]
    BY <1>2, <1>5 DEF T!Effect
  <2>2. T!RuleSide(e) = -1 BY <1>5 DEF T!RuleSide
  <2>3. T!RuleContra(e) = IF e.transfer THEN T!LiabilityTransfer ELSE T!SavingsReference
    BY <1>5 DEF T!RuleContra
  <2> QED BY <1>1, <2>1, <2>2, <2>3 DEF T!Shall
<1>6. CASE e.event = "withdraw"
  <2>1. T!Effect(s, e) =
          [overdraftControl |-> e.overdrawn,
           savingsControl   |-> e.amount - e.overdrawn,
           contra           |-> IF e.transfer THEN T!LiabilityTransfer ELSE T!SavingsReference,
           contraAmount     |-> 0 - e.amount]
    BY <1>2, <1>6 DEF T!Effect
  <2>2. T!RuleSide(e) = 1 BY <1>6 DEF T!RuleSide
  <2>3. T!RuleContra(e) = IF e.transfer THEN T!LiabilityTransfer ELSE T!SavingsReference
    BY <1>6 DEF T!RuleContra
  <2> QED BY <1>1, <2>1, <2>2, <2>3 DEF T!Shall
<1> QED BY <1>1, <1>3, <1>4, <1>5, <1>6

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule

\* For any event, a and c give the same effect, the same side and the same
\* opposite account, whatever states they are in.
LEMMA SameParts ==
  ASSUME NEW x, NEW y, NEW e \in Events
  PROVE  /\ F!Effect(x, e) = T!Effect(y, e)
         /\ F!RuleSide(e) = T!RuleSide(e)
         /\ F!RuleContra(e) = T!RuleContra(e)
<1>1. e.event \in {"postInterest", "chargeOverdraftInterest", "deposit", "withdraw"}
  BY EventFacts
<1>2. T!CodeOverdrawn(e) = e.overdrawn BY CodeOverdrawnIs
<1>3. CASE e.event = "postInterest"
  BY <1>2, <1>3
  DEF F!Effect, T!Effect, F!RuleSide, T!RuleSide, F!RuleContra, T!RuleContra,
      F!InterestPayable, T!InterestPayable, F!InterestOnSavings, T!InterestOnSavings
<1>4. CASE e.event = "chargeOverdraftInterest"
  BY <1>2, <1>4
  DEF F!Effect, T!Effect, F!RuleSide, T!RuleSide, F!RuleContra, T!RuleContra,
      F!IncomeFromInterest, T!IncomeFromInterest
<1>5. CASE e.event = "deposit"
  BY <1>2, <1>5
  DEF F!Effect, T!Effect, F!RuleSide, T!RuleSide, F!RuleContra, T!RuleContra,
      F!LiabilityTransfer, T!LiabilityTransfer, F!SavingsReference, T!SavingsReference
<1>6. CASE e.event = "withdraw"
  BY <1>2, <1>6
  DEF F!Effect, T!Effect, F!RuleSide, T!RuleSide, F!RuleContra, T!RuleContra,
      F!LiabilityTransfer, T!LiabilityTransfer, F!SavingsReference, T!SavingsReference
<1> QED BY <1>1, <1>3, <1>4, <1>5, <1>6

\* At any two states, a and c give the same four answers.
LEMMA AgreeAny == \A x, y : AgreeAt(x, y)
<1> SUFFICES ASSUME NEW x, NEW y, NEW e \in Events
             PROVE  /\ F!Legal(x, e) = T!Legal(y, e)
                    /\ F!Legal(x, e) =>
                         /\ (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
                         /\ F!Effect(x, e) = T!Effect(y, e)
                         /\ (F!When(e) /\ F!While(x, e)) =>
                              \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
  BY DEF AgreeAt
<1>1. /\ F!Effect(x, e) = T!Effect(y, e)
      /\ F!RuleSide(e) = T!RuleSide(e)
      /\ F!RuleContra(e) = T!RuleContra(e)
  BY SameParts
<1>2. F!Legal(x, e) = T!Legal(y, e) BY DEF F!Legal, T!Legal
<1>3. (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
  BY DEF F!When, T!When, F!While, T!While
<1>4. \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
  BY <1>1 DEF F!Shall, T!Shall
<1> QED BY <1>1, <1>2, <1>3, <1>4

THEOREM AgreementProved == Agrees
<1>1. AgreeAt(first, other) BY AgreeAny
<1> QED BY <1>1, PTL DEF Agrees
====
