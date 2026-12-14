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

\* The closing withdrawal is new to the inner snapshot. Interest, when
\* present, is new only to the outer one. Neither writer repeats the deposit.
LEMMA Closure == \A e \in Events :
  e.event = "close" =>
    /\ T!TimesBooked(e, "withdrawal") = 1
    /\ T!TimesBooked(e, "interest") = (IF e.interest THEN 1 ELSE 0)
    /\ T!TimesBooked(e, "deposit") = 0
BY DEF T!TimesBooked, T!InnerBooked, T!OuterBooked, T!OuterExisting,
       T!OuterOpening, T!IdsBeforeWithdrawal, T!CloseTxns

\* The bridge and job book legs for a new posting and mirror the stored
\* rows for a new reversal. Neither books a replay.
LEMMA Selection == \A e \in Events :
  e.event # "close" =>
    /\ T!BridgeBooksLegs(e) = T!JobBooksLegs(e)
    /\ T!BridgeMirrors(e) = T!JobMirrors(e)
    /\ T!SetBooked(e) = (e.stage = 0 \/ e.stage = 2)
BY DEF T!SetBooked, T!BridgeBooksLegs, T!BridgeMirrors, T!JobBooksLegs,
       T!JobMirrors, T!BridgePasses, T!InOpening, T!ReversedInOpening, T!ReversedNow

\* With or without overdraft, the leg counts match the required portions.
LEMMA Portions == \A e \in Events :
  e.event # "close" => T!LegCounts(e) = T!InterestSet(T!Repaid(e))
BY DEF T!LegCounts, T!SavingsLegAmount, T!Overdraft, T!InterestSet, T!Repaid

LEMMA RuleAnyState == \A s : RuleAt(s)
BY Closure, Selection, Portions
  DEF RuleAt, T!Shall, T!Effect, T!Sat, T!DueSets, T!InterestSet, T!Repaid

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule

\* The two ways of combining the snapshots give the same closing counts.
LEMMA SameClosure == \A e \in Events :
  e.event = "close" =>
    F!CloseEffect(e) = [payout |-> T!Sat(T!TimesBooked(e, "withdrawal")),
                        credit |-> T!Sat(T!TimesBooked(e, "interest")),
                        other  |-> T!TimesBooked(e, "deposit") > 0]
BY Closure DEF F!CloseEffect, F!InnerBooksPayout, F!OuterBooksPayout,
               F!InnerBooksInterest, F!OuterBooksInterest, F!InnerSnapHasInterest,
               F!OuterSnapHasInterest, F!B2N, T!Sat

\* The first translation counts exactly the sets the second books,
\* including the change of direction at reversal.
LEMMA SameSelection == \A e \in Events :
  e.event # "close" =>
    /\ F!Selected(e) = T!SetBooked(e)
    /\ F!Counted(e) = T!SetBooked(e)
BY Selection DEF F!Selected, F!BridgeSelects, F!InSnapshot, F!ReversedNow,
                 F!InReversedSnapshot, F!Counted, F!WritesMirrors, F!CountsMirrors

LEMMA SameEffect == \A x, y : \A e \in Events :
  F!Effect(x, e) = T!Effect(y, e)
BY SameClosure, SameSelection, Portions
  DEF F!Effect, T!Effect, F!ReconcileEffect, F!ReconcileOther, F!SavingsLeg,
      F!SavingsLegAmount, F!OverdraftLeg, F!Interest, F!Repaid, F!B2N,
      T!Sat, T!InterestSet, T!Repaid

\* Agreement on the rule includes all candidate effects, even those
\* rejected for missing or extra rows.
LEMMA SameRule == \A x, y : \A e \in Events : \A f \in Effects(e) :
  F!Shall(x, e, f) = T!Shall(y, e, f)
BY DEF F!Shall, T!Shall, F!DueAtUpdate, F!DueForBooked, F!NewInterestSet,
       F!NoRows, F!Interest, F!Repaid, F!B2N, T!InterestSet, T!Repaid, T!DueSets

LEMMA AgreeAnyStates == \A x, y : AgreeAt(x, y)
BY SameEffect, SameRule
  DEF AgreeAt, F!Legal, T!Legal, F!When, T!When, F!While, T!While

THEOREM AgreementProved == Agrees
<1>1. AgreeAt(first, other) BY AgreeAnyStates
<1> QED BY <1>1, PTL DEF Agrees
====
