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

\* At one replay, the model's row, summary or available amount is the rule's.
LEMMA RuleAtEvent ==
  ASSUME NEW s, NEW e \in Events
  PROVE  T!Shall(s, e, T!Effect(s, e))
<1>1. /\ e.fee \in 1..2
      /\ e.view \in 1..7
      /\ e.pivot \in BOOLEAN
      /\ e.extra \in BOOLEAN
  BY DEF Events
<1>2. CASE e.view = 1
  BY <1>1, <1>2 DEF T!Shall, T!Effect, T!CodeRow, T!CodeOpening, T!CodeSecond,
                    T!CodeFee, T!RuleThrough, T!RuleOpening
<1>3. CASE e.view = 2
  BY <1>1, <1>3 DEF T!Shall, T!Effect, T!CodeRow, T!CodeOpening, T!CodeSecond,
                    T!CodeFee, T!RuleThrough, T!RuleOpening
<1>4. CASE e.view = 3
  BY <1>1, <1>4 DEF T!Shall, T!Effect, T!CodeRow, T!CodeOpening, T!CodeSecond,
                    T!CodeFee, T!RuleThrough, T!RuleOpening
<1>5. CASE e.view = 4
  BY <1>1, <1>5 DEF T!Shall, T!Effect, T!CodeRow, T!CodeOpening, T!CodeSecond,
                    T!CodeFee, T!RuleThrough, T!RuleOpening
<1>6. CASE e.view = 5
  BY <1>1, <1>6 DEF T!Shall, T!Effect, T!CodeRow, T!CodeOpening, T!CodeSecond,
                    T!CodeFee, T!RuleThrough, T!RuleOpening
<1>7. CASE e.view = 6
  BY <1>1, <1>7 DEF T!Shall, T!Effect, T!CodeSummary, T!CodeTotalDeposits,
                    T!CodeTotalWithdrawals, T!CodeTotalFees, T!CodeSecond, T!CodeFee,
                    T!RuleBook, T!RuleThrough, T!RuleOpening
<1>8. CASE e.view = 7
  BY <1>1, <1>8 DEF T!Shall, T!Effect, T!CodeWithdrawable, T!CodeOnHoldFunds,
                    T!CodeSavingsHold, T!CodeSummary, T!CodeTotalDeposits,
                    T!CodeTotalWithdrawals, T!CodeTotalFees, T!CodeSecond, T!CodeFee,
                    T!RuleBook, T!RuleThrough, T!RuleOpening, T!RuleHolds
<1> QED BY <1>1, <1>2, <1>3, <1>4, <1>5, <1>6, <1>7, <1>8

\* The rule holds of the model's effect in every state, reached or not.
LEMMA RuleAnyState == \A s : RuleAt(s)
BY RuleAtEvent DEF RuleAt

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule
====
