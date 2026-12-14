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

\* Only the inner writer books the withdrawal. Only the outer writer
\* can book the interest, exactly when closure adds it.
LEMMA Closure == \A e \in Events :
  e.event = "close" =>
    T!CloseEffect(e) = [payout |-> 1, credit |-> T!B2N(e.interest), other |-> FALSE]
BY DEF T!CloseEffect, T!InnerBooksPayout, T!OuterBooksPayout,
       T!InnerBooksInterest, T!OuterBooksInterest,
       T!InnerSnapHasInterest, T!OuterSnapHasInterest, T!B2N

\* Both selection tests pick new and newly reversed transactions.
\* The direction of the counted pairs matches the direction written.
LEMMA Selection == \A e \in Events :
  e.event # "close" =>
    /\ T!Selected(e) = (e.stage = 0 \/ e.stage = 2)
    /\ T!JobSelects(e) = T!Selected(e)
    /\ T!Counted(e) = T!Selected(e)
BY DEF T!Selected, T!JobSelects, T!BridgeSelects, T!InSnapshot,
       T!ReversedNow, T!InReversedSnapshot, T!Counted, T!WritesMirrors, T!CountsMirrors

\* The savings leg covers either 7 or 2. The only possible debt leg is 5.
LEMMA Update == \A e \in Events :
  e.event # "close" =>
    T!ReconcileEffect(e) = [regular   |-> T!DueAtUpdate(e).regular,
                            debt      |-> T!DueAtUpdate(e).debt,
                            remainder |-> T!DueAtUpdate(e).remainder,
                            other     |-> FALSE]
BY Selection DEF T!ReconcileEffect, T!ReconcileOther, T!SavingsLeg, T!SavingsLegAmount,
                 T!OverdraftLeg, T!Interest, T!Repaid, T!B2N, T!DueAtUpdate,
                 T!DueForBooked, T!NewInterestSet, T!NoRows

\* Each operation starts with its own fixture.
LEMMA RuleAnyState == \A s : RuleAt(s)
BY Closure, Update DEF RuleAt, T!Effect, T!Shall

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule
====
