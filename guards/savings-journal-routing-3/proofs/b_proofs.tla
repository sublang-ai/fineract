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
<1>1. CASE e.event = "postInterest"
  BY <1>1 DEF Events, T!Shall, T!Effect, T!CreditSide, T!OppositeAccount, T!Rest
<1>2. CASE e.event = "chargeOverdraftInterest"
  BY <1>2 DEF Events, T!Shall, T!Effect, T!CreditSide, T!OppositeAccount, T!Rest
<1>3. CASE e.event = "deposit"
  BY <1>3 DEF Events, T!Shall, T!Effect, T!CreditSide, T!OppositeAccount, T!Rest
<1>4. CASE e.event = "withdraw"
  BY <1>4 DEF Events, T!Shall, T!Effect, T!CreditSide, T!OppositeAccount, T!Rest
<1> QED BY <1>1, <1>2, <1>3, <1>4 DEF Events

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule

\* At any two states, reached or not, the two translations give the same
\* four answers: neither model reads its state.
LEMMA AgreeAny == \A x, y : AgreeAt(x, y)
<1> SUFFICES ASSUME NEW x, NEW y, NEW e \in Events
             PROVE  /\ F!Legal(x, e) = T!Legal(y, e)
                    /\ F!Legal(x, e) =>
                         /\ (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
                         /\ F!Effect(x, e) = T!Effect(y, e)
                         /\ (F!When(e) /\ F!While(x, e)) =>
                              \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
  BY DEF AgreeAt
<1>0. /\ e.amount \in Int /\ e.overdrawn \in Int /\ e.accrual \in BOOLEAN
  BY DEF Events
<1>1. F!Legal(x, e) = T!Legal(y, e) BY DEF F!Legal, T!Legal
<1>2. (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
  BY <1>0 DEF F!When, T!When, F!While, T!While
<1>3. F!Effect(x, e) = T!Effect(y, e)
  <2>1. CASE e.event = "postInterest"
    BY <2>1 DEF F!Effect, T!Effect, T!Rest,
                      F!SavingsReference, F!LiabilityTransfer, F!InterestOnSavings, F!InterestPayable, F!IncomeFromInterest,
                      T!SavingsReference, T!LiabilityTransfer, T!InterestOnSavings, T!InterestPayable, T!IncomeFromInterest
  <2>2. CASE e.event = "chargeOverdraftInterest"
    BY <2>2 DEF F!Effect, T!Effect, T!Rest,
                      F!SavingsReference, F!LiabilityTransfer, F!InterestOnSavings, F!InterestPayable, F!IncomeFromInterest,
                      T!SavingsReference, T!LiabilityTransfer, T!InterestOnSavings, T!InterestPayable, T!IncomeFromInterest
  <2>3. CASE e.event = "deposit"
    BY <2>3 DEF F!Effect, T!Effect, T!Rest,
                      F!SavingsReference, F!LiabilityTransfer, F!InterestOnSavings, F!InterestPayable, F!IncomeFromInterest,
                      T!SavingsReference, T!LiabilityTransfer, T!InterestOnSavings, T!InterestPayable, T!IncomeFromInterest
  <2>4. CASE e.event = "withdraw"
    BY <2>4 DEF F!Effect, T!Effect, T!Rest,
                      F!SavingsReference, F!LiabilityTransfer, F!InterestOnSavings, F!InterestPayable, F!IncomeFromInterest,
                      T!SavingsReference, T!LiabilityTransfer, T!InterestOnSavings, T!InterestPayable, T!IncomeFromInterest
  <2> QED BY <2>1, <2>2, <2>3, <2>4 DEF Events
<1>4. \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
  <2> SUFFICES ASSUME NEW f PROVE F!Shall(x, e, f) = T!Shall(y, e, f)
    OBVIOUS
  <2>1. CASE e.event = "postInterest"
    BY <1>0, <2>1 DEF F!Shall, T!Shall, F!RuleSide, F!RuleContra,
                      T!CreditSide, T!OppositeAccount, T!Rest,
                      F!SavingsReference, F!LiabilityTransfer, F!InterestOnSavings, F!InterestPayable, F!IncomeFromInterest,
                      T!SavingsReference, T!LiabilityTransfer, T!InterestOnSavings, T!InterestPayable, T!IncomeFromInterest
  <2>2. CASE e.event = "chargeOverdraftInterest"
    BY <1>0, <2>2 DEF F!Shall, T!Shall, F!RuleSide, F!RuleContra,
                      T!CreditSide, T!OppositeAccount, T!Rest,
                      F!SavingsReference, F!LiabilityTransfer, F!InterestOnSavings, F!InterestPayable, F!IncomeFromInterest,
                      T!SavingsReference, T!LiabilityTransfer, T!InterestOnSavings, T!InterestPayable, T!IncomeFromInterest
  <2>3. CASE e.event = "deposit"
    BY <1>0, <2>3 DEF F!Shall, T!Shall, F!RuleSide, F!RuleContra,
                      T!CreditSide, T!OppositeAccount, T!Rest,
                      F!SavingsReference, F!LiabilityTransfer, F!InterestOnSavings, F!InterestPayable, F!IncomeFromInterest,
                      T!SavingsReference, T!LiabilityTransfer, T!InterestOnSavings, T!InterestPayable, T!IncomeFromInterest
  <2>4. CASE e.event = "withdraw"
    BY <1>0, <2>4 DEF F!Shall, T!Shall, F!RuleSide, F!RuleContra,
                      T!CreditSide, T!OppositeAccount, T!Rest,
                      F!SavingsReference, F!LiabilityTransfer, F!InterestOnSavings, F!InterestPayable, F!IncomeFromInterest,
                      T!SavingsReference, T!LiabilityTransfer, T!InterestOnSavings, T!InterestPayable, T!IncomeFromInterest
  <2> QED BY <2>1, <2>2, <2>3, <2>4 DEF Events
<1> QED BY <1>1, <1>2, <1>3, <1>4

THEOREM AgreementProved == Agrees
<1>1. AgreeAt(first, other) BY AgreeAny
<1> QED BY <1>1, PTL DEF Agrees
====
