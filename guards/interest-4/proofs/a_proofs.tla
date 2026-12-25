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
\* The proof of translation a: its model keeps the rule in every state it reaches.
EXTENDS SpexStatements_a, TLAPS

\* A ledger: four flags.
Ledgers == [c24 : BOOLEAN, c25 : BOOLEAN, c31 : BOOLEAN, d31 : BOOLEAN]

\* The ledgers of the ordinary account: no charge, the rest of March only beside
\* the manual credit, and the whole month only without either part of it.
OrdinaryLedger(l) ==
  /\ ~l.d31
  /\ l.c25 => l.c24
  /\ l.c31 => ~l.c24

\* All that is due through March 31 is posted.
CompleteLedger(l) == IF l.c24 THEN l.c25 ELSE l.c31

States == [kind : {"none", "ordinary", "net", "split"}, april : BOOLEAN,
           ledger : Ledgers, job : {"none", "current", "stale"}, seen : Ledgers]

\* What holds in every state the model reaches.
Reached(s) ==
  /\ s \in States
  /\ s.kind = "none" => s.ledger = T!NoPostings /\ s.job = "none"
  /\ s.kind = "ordinary" => OrdinaryLedger(s.ledger)
  /\ s.job # "none" => s.kind = "ordinary" /\ s.april
  /\ s.job = "current" => s.seen = s.ledger
  /\ s.job = "stale" => CompleteLedger(s.ledger)

LEMMA NoPostingsFacts ==
  /\ T!NoPostings \in Ledgers
  /\ ~T!NoPostings.c24 /\ ~T!NoPostings.c25 /\ ~T!NoPostings.c31 /\ ~T!NoPostings.d31
BY DEF T!NoPostings, Ledgers

\* A run through March 31 completes a ledger, and leaves a complete one alone.
LEMMA PostedFacts ==
  ASSUME NEW l \in Ledgers
  PROVE  /\ T!PostedThroughMarch(l) \in Ledgers
         /\ T!PostedThroughMarch(l).c24 = l.c24
         /\ T!PostedThroughMarch(l).d31 = l.d31
         /\ CompleteLedger(T!PostedThroughMarch(l))
         /\ OrdinaryLedger(l) => OrdinaryLedger(T!PostedThroughMarch(l))
         /\ (T!PostedThroughMarch(l) = l) <=> CompleteLedger(l)
BY DEF T!PostedThroughMarch, Ledgers, CompleteLedger, OrdinaryLedger

\* What a job that stores leaves.
LEMMA StoredFacts ==
  ASSUME NEW s, Reached(s), s.job # "none"
  PROVE  /\ T!StoredByJob(s) \in Ledgers
         /\ T!StoredByJob(s).c24 = s.ledger.c24
         /\ OrdinaryLedger(T!StoredByJob(s))
         /\ CompleteLedger(T!StoredByJob(s))
<1>1. s.seen \in Ledgers /\ s.ledger \in Ledgers /\ OrdinaryLedger(s.ledger)
  BY DEF Reached, States
<1>2. CASE s.job = "current"
  BY <1>1, <1>2, PostedFacts DEF Reached, T!StoredByJob
<1>3. CASE s.job = "stale"
  BY <1>1, <1>3 DEF Reached, T!StoredByJob
<1> QED BY <1>2, <1>3 DEF Reached, States

LEMMA StartReached == Reached(T!Start)
BY NoPostingsFacts DEF Reached, States, T!Start, Ledgers

\* The kind of event decides which fields it has.
LEMMA EventFacts ==
  ASSUME NEW e \in Events
  PROVE  /\ e.event \in {"manual", "monthly", "net", "split", "jobRead", "postByHand", "jobStore"}
         /\ e.event = "net" => e.negative \in BOOLEAN
         /\ e.event = "split" => e.earns \in BOOLEAN /\ e.owes \in BOOLEAN
BY DEF Events

\* Every legal event leads from a state with these facts to another.
LEMMA StepReached ==
  ASSUME NEW s, Reached(s), NEW e \in Events, T!Legal(s, e)
  PROVE  Reached(T!After(s, e))
<1>1. s \in States /\ s.ledger \in Ledgers /\ s.seen \in Ledgers
  BY DEF Reached, States
<1>2. CASE e.event = "manual"
  <2>1. s.ledger = T!NoPostings /\ s.job = "none" BY <1>2 DEF T!Legal, Reached
  <2>2. T!After(s, e) = [s EXCEPT !.kind = "ordinary", !.ledger = [s.ledger EXCEPT !.c24 = TRUE]]
    BY <1>2 DEF T!After
  <2> QED BY <1>1, <2>1, <2>2, NoPostingsFacts DEF Reached, States, Ledgers, OrdinaryLedger
<1>3. CASE e.event = "monthly"
  <2>1. OrdinaryLedger(s.ledger)
    BY <1>3, NoPostingsFacts DEF T!Legal, Reached, OrdinaryLedger
  <2>2. T!After(s, e) = [s EXCEPT !.kind = "ordinary", !.ledger = T!PostedThroughMarch(s.ledger)]
    BY <1>3 DEF T!After
  <2>3. s.job = "none" BY <1>3 DEF T!Legal, Reached
  <2> QED BY <1>1, <2>1, <2>2, <2>3, PostedFacts DEF Reached, States
<1>4. CASE e.event = "net"
  <2>1. s.job = "none" BY <1>4 DEF T!Legal, Reached
  <2>2. T!After(s, e) = [s EXCEPT !.kind = "net", !.ledger = T!PostedNet(e.negative)]
    BY <1>4 DEF T!After
  <2>3. T!PostedNet(e.negative) \in Ledgers
    BY NoPostingsFacts DEF T!PostedNet, Ledgers
  <2> QED BY <1>1, <2>1, <2>2, <2>3 DEF Reached, States
<1>5. CASE e.event = "split"
  <2>1. s.job = "none" BY <1>5 DEF T!Legal, Reached
  <2>2. T!After(s, e) = [s EXCEPT !.kind = "split", !.ledger = T!PostedSplit(e.earns, e.owes)]
    BY <1>5 DEF T!After
  <2>3. T!PostedSplit(e.earns, e.owes) \in Ledgers
    BY <1>5, NoPostingsFacts, EventFacts DEF T!PostedSplit, Ledgers
  <2> QED BY <1>1, <2>1, <2>2, <2>3 DEF Reached, States
<1>6. CASE e.event = "jobRead"
  <2>1. OrdinaryLedger(s.ledger)
    BY <1>6, NoPostingsFacts DEF T!Legal, Reached, OrdinaryLedger
  <2>2. T!After(s, e) = [s EXCEPT !.kind = "ordinary", !.april = TRUE,
                                  !.job = "current", !.seen = s.ledger]
    BY <1>6 DEF T!After
  <2> QED BY <1>1, <2>1, <2>2 DEF Reached, States
<1>7. CASE e.event = "postByHand"
  <2>1. OrdinaryLedger(s.ledger)
    BY <1>7, NoPostingsFacts DEF T!Legal, Reached, OrdinaryLedger
  <2> DEFINE j == IF s.job = "current" /\ T!PostedThroughMarch(s.ledger) # s.ledger
                  THEN "stale" ELSE s.job
  <2>2. T!After(s, e) = [s EXCEPT !.kind = "ordinary", !.april = TRUE,
                                  !.ledger = T!PostedThroughMarch(s.ledger), !.job = j]
    BY <1>7 DEF T!After
  <2>3. /\ j \in {"none", "current", "stale"}
        /\ j = "current" => s.seen = T!PostedThroughMarch(s.ledger)
    BY <1>1 DEF Reached, States
  <2> QED BY <1>1, <2>1, <2>2, <2>3, PostedFacts DEF Reached, States
<1>8. CASE e.event = "jobStore"
  <2>1. s.job # "none" BY <1>8 DEF T!Legal
  <2>2. T!After(s, e) = [s EXCEPT !.kind = "ordinary", !.april = TRUE,
                                  !.ledger = T!StoredByJob(s),
                                  !.job = "none", !.seen = T!NoPostings]
    BY <1>8 DEF T!After
  <2> QED BY <1>1, <2>1, <2>2, StoredFacts, NoPostingsFacts DEF Reached, States
<1> QED BY <1>2, <1>3, <1>4, <1>5, <1>6, <1>7, <1>8, EventFacts

\* The effect of an ordinary run through March 31 is what the rule asks.
LEMMA OrdinaryRule ==
  ASSUME NEW s, NEW e \in Events, e.event \in {"monthly", "postByHand", "jobStore"},
         NEW l \in Ledgers, T!After(s, e).ledger = l, T!After(s, e).kind = "ordinary",
         l.c24 = s.ledger.c24, OrdinaryLedger(l), CompleteLedger(l)
  PROVE  T!Shall(s, e, T!Effect(s, e))
<1>1. T!DueAfter(s, e) = IF l.c24 THEN T!Due(1, 1, 0, 0, 31) ELSE T!Due(0, 0, 1, 0, 31)
  BY DEF T!DueAfter
<1>2. CASE l.c24
  <2>1. l.c25 /\ ~l.c31 /\ ~l.d31 BY <1>2 DEF OrdinaryLedger, CompleteLedger
  <2> QED BY <1>1, <1>2, <2>1 DEF T!Shall, T!Effect, T!BalanceOf, T!One, T!Due
<1>3. CASE ~l.c24
  <2>1. ~l.c25 /\ l.c31 /\ ~l.d31 BY <1>3 DEF OrdinaryLedger, CompleteLedger
  <2> QED BY <1>1, <1>3, <2>1 DEF T!Shall, T!Effect, T!BalanceOf, T!One, T!Due
<1> QED BY <1>2, <1>3

\* In such a state the rule holds of every legal event's effect.
LEMMA ReachedRule ==
  ASSUME NEW s, Reached(s)
  PROVE  RuleAt(s)
<1> SUFFICES ASSUME NEW e \in Events, T!Legal(s, e), T!When(e)
             PROVE  T!Shall(s, e, T!Effect(s, e))
  BY DEF RuleAt
<1>1. s \in States /\ s.ledger \in Ledgers
  BY DEF Reached, States
<1>2. CASE e.event = "manual"
  <2>1. s.ledger = T!NoPostings BY <1>2 DEF T!Legal, Reached
  <2>2. /\ T!After(s, e).kind = "ordinary"
        /\ T!After(s, e).ledger = [s.ledger EXCEPT !.c24 = TRUE]
    BY <1>1, <1>2 DEF T!After, States
  <2>3. /\ T!After(s, e).ledger.c24 /\ ~T!After(s, e).ledger.c25
        /\ ~T!After(s, e).ledger.c31 /\ ~T!After(s, e).ledger.d31
    BY <1>1, <2>1, <2>2, NoPostingsFacts DEF Ledgers
  <2>4. T!DueAfter(s, e) = T!Due(1, 0, 0, 0, 24) BY <1>2 DEF T!DueAfter
  <2> QED BY <1>2, <2>2, <2>3, <2>4 DEF T!Shall, T!Effect, T!BalanceOf, T!One, T!Due
<1>3. CASE e.event = "monthly"
  <2>1. OrdinaryLedger(s.ledger)
    BY <1>3, NoPostingsFacts DEF T!Legal, Reached, OrdinaryLedger
  <2>2. /\ T!After(s, e).kind = "ordinary"
        /\ T!After(s, e).ledger = T!PostedThroughMarch(s.ledger)
    BY <1>1, <1>3 DEF T!After, States
  <2> QED BY <1>1, <1>3, <2>1, <2>2, PostedFacts, OrdinaryRule
<1>4. CASE e.event = "net"
  <2>1. /\ T!After(s, e).kind = "net"
        /\ T!After(s, e).ledger = T!PostedNet(e.negative)
    BY <1>1, <1>4 DEF T!After, States
  <2>2. T!DueAfter(s, e) = IF e.negative THEN T!Due(0, 0, 0, 1, -5) ELSE T!Due(0, 0, 1, 0, 7)
    BY <1>4 DEF T!DueAfter
  <2>3. /\ ~T!PostedNet(e.negative).c24 /\ ~T!PostedNet(e.negative).c25
        /\ T!PostedNet(e.negative).c31 <=> ~e.negative
        /\ T!PostedNet(e.negative).d31 <=> e.negative
    BY NoPostingsFacts DEF T!PostedNet, Ledgers
  <2>4. CASE e.negative
    BY <1>4, <2>1, <2>2, <2>3, <2>4 DEF T!Shall, T!Effect, T!BalanceOf, T!One, T!Due
  <2>5. CASE ~e.negative
    BY <1>4, <2>1, <2>2, <2>3, <2>5 DEF T!Shall, T!Effect, T!BalanceOf, T!One, T!Due
  <2> QED BY <2>4, <2>5
<1>5. CASE e.event = "split"
  <2>1. /\ T!After(s, e).kind = "split"
        /\ T!After(s, e).ledger = T!PostedSplit(e.earns, e.owes)
    BY <1>1, <1>5 DEF T!After, States
  <2>2. T!DueAfter(s, e)
          = T!Due(0, 0, T!One(e.earns), T!One(e.owes), 7 * T!One(e.earns) - 5 * T!One(e.owes))
    BY <1>5 DEF T!DueAfter
  <2>3. /\ ~T!PostedSplit(e.earns, e.owes).c24 /\ ~T!PostedSplit(e.earns, e.owes).c25
        /\ T!PostedSplit(e.earns, e.owes).c31 = e.earns
        /\ T!PostedSplit(e.earns, e.owes).d31 = e.owes
    BY NoPostingsFacts DEF T!PostedSplit, Ledgers
  <2> QED BY <1>5, <2>1, <2>2, <2>3 DEF T!Shall, T!Effect, T!BalanceOf, T!One, T!Due
<1>6. CASE e.event = "postByHand"
  <2>1. OrdinaryLedger(s.ledger)
    BY <1>6, NoPostingsFacts DEF T!Legal, Reached, OrdinaryLedger
  <2>2. /\ T!After(s, e).kind = "ordinary"
        /\ T!After(s, e).ledger = T!PostedThroughMarch(s.ledger)
    BY <1>1, <1>6 DEF T!After, States
  <2> QED BY <1>1, <1>6, <2>1, <2>2, PostedFacts, OrdinaryRule
<1>7. CASE e.event = "jobStore"
  <2>1. s.job # "none" BY <1>7 DEF T!Legal
  <2>2. /\ T!After(s, e).kind = "ordinary"
        /\ T!After(s, e).ledger = T!StoredByJob(s)
    BY <1>1, <1>7 DEF T!After, States
  <2> QED BY <1>7, <2>1, <2>2, StoredFacts, OrdinaryRule
<1> QED BY <1>2, <1>3, <1>4, <1>5, <1>6, <1>7, EventFacts DEF T!When

THEOREM RuleProved == KeepsRule
<1>1. RuleInit => Reached(state) BY StartReached DEF RuleInit
<1>2. Reached(state) /\ [RuleNext]_state => Reached(state)'
  BY StepReached DEF RuleNext
<1>3. Reached(state) => RuleAt(state) BY ReachedRule
<1> QED BY <1>1, <1>2, <1>3, PTL DEF KeepsRule, RuleSpec
====
