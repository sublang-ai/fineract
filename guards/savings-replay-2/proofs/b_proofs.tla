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

\* The opening balance, the second deposit and the live fee of a replay.
POpen(e) == IF e.pivot THEN 10 ELSE 0
PSec(e) == IF e.extra THEN 45 ELSE 40
PFee(e) == 5 * e.fee

\* The balance both translations give and ask for, view by view.
PExpect(e) ==
  CASE e.view = 1 -> POpen(e) + 60
    [] e.view = 2 -> POpen(e) + 60 + PSec(e)
    [] e.view = 3 -> POpen(e) + 60 + PSec(e) - 30
    [] e.view = 4 -> POpen(e) + 60 + PSec(e) - 30 - PFee(e)
    [] e.view = 5 -> POpen(e) + 60 + PSec(e) - 30 - PFee(e)
    [] e.view = 6 -> POpen(e) + 60 + PSec(e) - 30 - PFee(e)
    [] e.view = 7 -> POpen(e) + 60 + PSec(e) - 30 - PFee(e) - 10

\* The params of a replay are of their declared types.
LEMMA Params ==
  ASSUME NEW e \in Events
  PROVE  /\ e.event = "replay"
         /\ e.pivot \in BOOLEAN /\ e.extra \in BOOLEAN /\ e.corrected \in BOOLEAN
         /\ e.fee \in 1..2 /\ e.view \in 1..7
         /\ POpen(e) \in Int /\ PSec(e) \in Int /\ PFee(e) \in Int
BY DEF Events, POpen, PSec, PFee

\* The change each stored transaction of b makes to the running balance.
LEMMA Deltas ==
  ASSUME NEW e \in Events
  PROVE  /\ T!CodeDelta(T!Records(e)[1]) = 60
         /\ T!CodeDelta(T!Records(e)[2]) = PSec(e)
         /\ T!CodeDelta(T!Records(e)[3]) = 0 - 30
         /\ T!CodeDelta(T!Records(e)[4]) = 0
         /\ T!CodeDelta(T!Records(e)[5]) = 0
         /\ T!CodeDelta(T!Records(e)[6]) = 0 - PFee(e)
         /\ T!CodeDelta(T!Records(e)[7]) = 0
BY DEF Events, T!Records, T!Rec, T!CodeDelta, T!CodeIsCredit, T!CodeIsDebit,
       T!CodeLive, PSec, PFee

\* b's running balances, in sorted order.
LEMMA Running ==
  ASSUME NEW e \in Events
  PROVE  T!CodeRunning(e) =
           << POpen(e) + 60,
              POpen(e) + 60 + PSec(e),
              POpen(e) + 60 + PSec(e) - 30,
              POpen(e) + 60 + PSec(e) - 30,
              POpen(e) + 60 + PSec(e) - 30,
              POpen(e) + 60 + PSec(e) - 30 - PFee(e),
              POpen(e) + 60 + PSec(e) - 30 - PFee(e) >>
<1>1. T!CodeOpening(e) = POpen(e) BY DEF T!CodeOpening, POpen
<1> QED BY <1>1, Deltas, Params DEF T!CodeRunning

\* b's summary totals.
LEMMA Totals ==
  ASSUME NEW e \in Events
  PROVE  /\ T!SumOver(e, T!DepositPart) = 60 + PSec(e)
         /\ T!SumOver(e, T!WithdrawalPart) = 30
         /\ T!SumOver(e, T!FeePart) = PFee(e)
<1>1. T!SumOver(e, T!DepositPart) = 60 + PSec(e)
  BY Params DEF Events, T!SumOver, T!DepositPart, T!Records, T!Rec, T!CodeLive, PSec
<1>2. T!SumOver(e, T!WithdrawalPart) = 30
  BY Params DEF Events, T!SumOver, T!WithdrawalPart, T!Records, T!Rec, T!CodeLive
<1>3. T!SumOver(e, T!FeePart) = PFee(e)
  BY Params DEF Events, T!SumOver, T!FeePart, T!Records, T!Rec, T!CodeLive, PFee
<1> QED BY <1>1, <1>2, <1>3

\* b's summary: the final book balance.
LEMMA Summary ==
  ASSUME NEW e \in Events
  PROVE  T!CodeSummary(e) = POpen(e) + 60 + PSec(e) - 30 - PFee(e)
<1>1. T!CodeOpening(e) = POpen(e) BY DEF T!CodeOpening, POpen
<1> QED BY <1>1, Totals, Params DEF T!CodeSummary, POpen

\* b's effect, view by view.
LEMMA TEffect ==
  ASSUME NEW s, NEW e \in Events
  PROVE  T!Effect(s, e) = [balance |-> PExpect(e)]
<1>1. T!CodeWithdrawable(e) = POpen(e) + 60 + PSec(e) - 30 - PFee(e) - 10
  BY Summary, Params DEF T!CodeWithdrawable, T!CodeOnHoldFunds, T!CodeSavingsHold
<1> QED BY <1>1, Running, Summary, Params DEF T!Effect, T!LiveIndex, PExpect

\* a's effect, view by view.
LEMMA FEffect ==
  ASSUME NEW s, NEW e \in Events
  PROVE  F!Effect(s, e) = [balance |-> PExpect(e)]
BY Params DEF F!Effect, F!CodeRow, F!CodeOpening, F!CodeSecond, F!CodeFee,
              F!CodeSummary, F!CodeTotalDeposits, F!CodeTotalWithdrawals,
              F!CodeTotalFees, F!CodeWithdrawable, F!CodeOnHoldFunds,
              F!CodeSavingsHold, POpen, PSec, PFee, PExpect

\* b's rule asks for the same balance, view by view.
LEMMA TShall ==
  ASSUME NEW s, NEW e \in Events, NEW f
  PROVE  T!Shall(s, e, f) = (f.balance = PExpect(e))
BY Params DEF T!Shall, T!RuleRows, T!RuleMoves, T!RuleOpening, T!RuleBook,
              T!RuleHold, POpen, PSec, PFee, PExpect

\* a's rule asks for the same balance, view by view.
LEMMA FShall ==
  ASSUME NEW s, NEW e \in Events, NEW f
  PROVE  F!Shall(s, e, f) = (f.balance = PExpect(e))
<1>0. e.view \in 1..7 /\ e.fee \in 1..2 BY Params
<1>1. CASE e.view = 1 BY <1>1, <1>0
  DEF F!Shall, F!RuleThrough, F!RuleOpening, F!RuleBook, F!RuleHolds, POpen, PSec, PFee, PExpect
<1>2. CASE e.view = 2 BY <1>2, <1>0
  DEF F!Shall, F!RuleThrough, F!RuleOpening, F!RuleBook, F!RuleHolds, POpen, PSec, PFee, PExpect
<1>3. CASE e.view = 3 BY <1>3, <1>0
  DEF F!Shall, F!RuleThrough, F!RuleOpening, F!RuleBook, F!RuleHolds, POpen, PSec, PFee, PExpect
<1>4. CASE e.view = 4 BY <1>4, <1>0
  DEF F!Shall, F!RuleThrough, F!RuleOpening, F!RuleBook, F!RuleHolds, POpen, PSec, PFee, PExpect
<1>5. CASE e.view = 5 BY <1>5, <1>0
  DEF F!Shall, F!RuleThrough, F!RuleOpening, F!RuleBook, F!RuleHolds, POpen, PSec, PFee, PExpect
<1>6. CASE e.view = 6 BY <1>6, <1>0
  DEF F!Shall, F!RuleThrough, F!RuleOpening, F!RuleBook, F!RuleHolds, POpen, PSec, PFee, PExpect
<1>7. CASE e.view = 7 BY <1>7, <1>0
  DEF F!Shall, F!RuleThrough, F!RuleOpening, F!RuleBook, F!RuleHolds, POpen, PSec, PFee, PExpect
<1> QED BY <1>0, <1>1, <1>2, <1>3, <1>4, <1>5, <1>6, <1>7

\* The rule holds of the model's effect in every state, reached or not.
LEMMA RuleAnyState == \A s : RuleAt(s)
<1> SUFFICES ASSUME NEW s, NEW e \in Events PROVE T!Shall(s, e, T!Effect(s, e))
  BY DEF RuleAt
<1>1. T!Effect(s, e) = [balance |-> PExpect(e)] BY TEffect
<1>2. T!Shall(s, e, T!Effect(s, e)) = (T!Effect(s, e).balance = PExpect(e)) BY TShall
<1> QED BY <1>1, <1>2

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
<1>1. F!Legal(x, e) = T!Legal(y, e) BY DEF F!Legal, T!Legal
<1>2. (F!When(e) /\ F!While(x, e)) = (T!When(e) /\ T!While(y, e))
  BY DEF F!When, T!When, F!While, T!While
<1>3. F!Effect(x, e) = T!Effect(y, e)
  <2>1. F!Effect(x, e) = [balance |-> PExpect(e)] BY FEffect
  <2>2. T!Effect(y, e) = [balance |-> PExpect(e)] BY TEffect
  <2> QED BY <2>1, <2>2
<1>4. \A f \in Effects(e) : F!Shall(x, e, f) = T!Shall(y, e, f)
  <2> SUFFICES ASSUME NEW f PROVE F!Shall(x, e, f) = T!Shall(y, e, f) OBVIOUS
  <2>1. F!Shall(x, e, f) = (f.balance = PExpect(e)) BY FShall
  <2>2. T!Shall(y, e, f) = (f.balance = PExpect(e)) BY TShall
  <2> QED BY <2>1, <2>2
<1> QED BY <1>1, <1>2, <1>3, <1>4

THEOREM AgreementProved == Agrees
<1>1. AgreeAt(first, other) BY AgreeAny
<1> QED BY <1>1, PTL DEF Agrees
====
