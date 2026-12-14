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

Typed(i) == i.p1 \in Int /\ i.p2 \in Int /\ i.f1 \in Int /\ i.f2 \in Int
Good(s) == DOMAIN s.reps = 1..2 /\ Typed(s.inst) /\ (\A k \in 1..2 : s.reps[k].amount \in Int /\ s.reps[k].late \in BOOLEAN)

Balances(i,m,r) ==
  /\ Typed(r.st)
  /\ r.st.p1 = i.p1 + r.lp1
  /\ r.st.p2 = i.p2 + r.lp2
  /\ r.st.f1 = i.f1 + r.lf1
  /\ r.st.f2 = i.f2 + r.lf2
  /\ r.lp1 \in Int /\ r.lp2 \in Int /\ r.lf1 \in Int /\ r.lf2 \in Int
  /\ r.excess = m - (r.lp1 + r.lp2) - (r.lf1 + r.lf2)

LEMMA Early == \A i, m : Typed(i) /\ m \in Int => Balances(i,m,T!EarlyProc(i,m))
<1>1. TAKE i,m
<1>2. HAVE Typed(i) /\ m \in Int
<1>3. DEFINE paid1 == i.p1 = 1 /\ i.f1 = 1
             a1 == IF paid1 THEN 0 ELSE T!Min(m, 1 - i.f1)
             r1 == m - a1
             b1 == IF paid1 THEN 0 ELSE T!Min(r1, 1 - i.p1)
             r2 == r1 - b1
             paid2 == i.p2 = 1 /\ i.f2 = 1
             go2 == ~paid2 /\ r2 > 0
             a2 == IF go2 THEN T!Min(r2, 1 - i.f2) ELSE 0
             r3 == r2 - a2
             b2 == IF go2 THEN T!Min(r3, 1 - i.p2) ELSE 0
             r4 == r3 - b2
<1>4. T!EarlyProc(i,m) =
        [st |-> [p1 |-> i.p1 + b1, f1 |-> i.f1 + a1,
                 p2 |-> i.p2 + b2, f2 |-> i.f2 + a2],
         lp1 |-> b1, lf1 |-> a1, lp2 |-> b2, lf2 |-> a2, excess |-> r4]
  BY Zenon DEF T!EarlyProc, paid1, a1, r1, b1, r2, paid2, go2, a2, r3, b2, r4
<1>5. Typed(i) /\ m \in Int BY <1>2
<1>6. a1 \in Int BY <1>5, SMT DEF Typed, a1, T!Min
<1>7. r1 \in Int BY <1>5, <1>6, SMT DEF Typed, r1, T!Min
<1>8. b1 \in Int BY <1>5, <1>6, <1>7, SMT DEF Typed, b1, T!Min
<1>9. r2 \in Int BY <1>5, <1>6, <1>7, <1>8, SMT DEF Typed, r2, T!Min
<1>10. a2 \in Int BY <1>5, <1>6, <1>7, <1>8, <1>9, SMT DEF Typed, a2, T!Min
<1>11. r3 \in Int BY <1>5, <1>6, <1>7, <1>8, <1>9, <1>10, SMT DEF Typed, r3, T!Min
<1>12. b2 \in Int BY <1>5, <1>6, <1>7, <1>8, <1>9, <1>10, <1>11, SMT DEF Typed, b2, T!Min
<1>13. r4 \in Int BY <1>5, <1>6, <1>7, <1>8, <1>9, <1>10, <1>11, <1>12, SMT DEF Typed, r4, T!Min
<1> QED BY <1>4, <1>5, <1>6, <1>7, <1>8, <1>9, <1>10, <1>11, <1>12, <1>13, SMT DEF Typed, Balances, r1, r2, r3, r4

LEMMA Late == \A i, m : Typed(i) /\ m \in Int => Balances(i,m,T!LateProc(i,m))
<1>1. TAKE i,m
<1>2. HAVE Typed(i) /\ m \in Int
<1>3. DEFINE paid1 == i.p1 = 1 /\ i.f1 = 1
             a1 == IF paid1 THEN 0 ELSE T!Min(m, 1 - i.f1)
             r1 == m - a1
             b1 == IF paid1 THEN 0 ELSE T!Min(r1, 1 - i.p1)
             r2 == r1 - b1
             c2 == IF paid1 THEN 0 ELSE T!Min(r2, 1 - i.p2)
             r3 == r2 - c2
             paid2 == i.p2 + c2 = 1 /\ i.f2 = 1
             go2 == ~paid2 /\ r3 > 0
             a2 == IF go2 THEN T!Min(r3, 1 - i.f2) ELSE 0
             r4 == r3 - a2
             d2 == IF go2 THEN T!Min(r4, 1 - (i.p2 + c2)) ELSE 0
             r5 == r4 - d2
<1>4. T!LateProc(i,m) =
        [st |-> [p1 |-> i.p1 + b1, f1 |-> i.f1 + a1,
                 p2 |-> i.p2 + c2 + d2, f2 |-> i.f2 + a2],
         lp1 |-> b1, lf1 |-> a1, lp2 |-> c2 + d2, lf2 |-> a2, excess |-> r5]
  BY Zenon DEF T!LateProc, paid1, a1, r1, b1, r2, c2, r3, paid2, go2, a2, r4, d2, r5
<1>5. Typed(i) /\ m \in Int BY <1>2
<1>6. a1 \in Int BY <1>5, SMT DEF Typed, a1, T!Min
<1>7. r1 \in Int BY <1>5, <1>6, SMT DEF Typed, r1, T!Min
<1>8. b1 \in Int BY <1>5, <1>6, <1>7, SMT DEF Typed, b1, T!Min
<1>9. r2 \in Int BY <1>5, <1>6, <1>7, <1>8, SMT DEF Typed, r2, T!Min
<1>10. c2 \in Int BY <1>5, <1>6, <1>7, <1>8, <1>9, SMT DEF Typed, c2, T!Min
<1>11. r3 \in Int BY <1>5, <1>6, <1>7, <1>8, <1>9, <1>10, SMT DEF Typed, r3, T!Min
<1>12. a2 \in Int BY <1>5, <1>6, <1>7, <1>8, <1>9, <1>10, <1>11, SMT DEF Typed, a2, T!Min
<1>13. r4 \in Int BY <1>5, <1>6, <1>7, <1>8, <1>9, <1>10, <1>11, <1>12, SMT DEF Typed, r4, T!Min
<1>14. d2 \in Int BY <1>5, <1>6, <1>7, <1>8, <1>9, <1>10, <1>11, <1>12, <1>13, SMT DEF Typed, d2, T!Min
<1>15. r5 \in Int BY <1>5, <1>6, <1>7, <1>8, <1>9, <1>10, <1>11, <1>12, <1>13, <1>14, SMT DEF Typed, r5, T!Min
<1> QED BY <1>4, <1>5, <1>6, <1>7, <1>8, <1>9, <1>10, <1>11, <1>12, <1>13, <1>14, <1>15, SMT DEF Typed, Balances, r1, r2, r3, r4, r5


LEMMA Allocation ==
  \A i, m, l : Typed(i) /\ m \in Int /\ l \in BOOLEAN => Balances(i,m,T!Proc(i,m,l))
<1>1. TAKE i,m,l
<1>2. HAVE Typed(i) /\ m \in Int /\ l \in BOOLEAN
<1>3. Balances(i,m,T!EarlyProc(i,m)) BY <1>2, Early
<1>4. Balances(i,m,T!LateProc(i,m)) BY <1>2, Late
<1> QED BY <1>2, <1>3, <1>4 DEF T!Proc

LEMMA DistinctEvents == "pay" # "undo" BY Zenon

LEMMA Payment ==
  \A s, e : Good(s) /\ e.event = "pay" /\ e.amount \in Int /\ e.late \in BOOLEAN
           => T!Shall(s,e,T!Effect(s,e)) /\ Good(T!After(s,e))
<1>1. TAKE s,e
<1>2. HAVE Good(s) /\ e.event = "pay" /\ e.amount \in Int /\ e.late \in BOOLEAN
<1>3. Balances(s.inst,e.amount,T!Proc(s.inst,e.amount,e.late)) BY <1>2, Allocation DEF Good
<1>32. T!Effect(s,e) =
         LET r == T!Proc(s.inst, e.amount, e.late)
         IN [principal1 |-> r.lp1, fee1 |-> r.lf1,
             principal2 |-> r.lp2, fee2 |-> r.lf2,
             addedPrincipal1 |-> r.st.p1 - s.inst.p1,
             addedFee1 |-> r.st.f1 - s.inst.f1,
             addedPrincipal2 |-> r.st.p2 - s.inst.p2,
             addedFee2 |-> r.st.f2 - s.inst.f2,
             principal |-> r.lp1 + r.lp2, fee |-> r.lf1 + r.lf2,
             excess |-> r.excess, foreignLinks |-> FALSE, duplicateLinks |-> FALSE]
  BY <1>2, DistinctEvents, Zenon DEF T!Effect
<1>4. T!Shall(s,e,T!Effect(s,e)) BY <1>2, <1>3, <1>32, DistinctEvents, SMT DEF Balances, Good, Typed, T!Shall
<1>5. Good(T!After(s,e)) BY <1>2, <1>3, DistinctEvents, SMT DEF Balances, Good, T!After
<1> QED BY <1>2, <1>4, <1>5

LEMMA Undo ==
  \A s, e : Good(s) /\ e.event = "undo" /\ e.which \in 1..2
           => T!Shall(s,e,T!Effect(s,e)) /\ Good(T!After(s,e))
<1>1. TAKE s,e
<1>2. HAVE Good(s) /\ e.event = "undo" /\ e.which \in 1..2
<1>3. T!Other(e) \in 1..2 BY <1>2, SMT DEF T!Other
<1>4. Typed(T!Fresh) BY SMT DEF Typed, T!Fresh
<1>5. Balances(T!Fresh,s.reps[T!Other(e)].amount,T!Replay(s,e))
  BY <1>2, <1>3, <1>4, Allocation DEF Good, T!Replay
<1>52. T!Effect(s,e) =
         IF T!HasOther(s, e)
         THEN LET r == T!Replay(s, e)
              IN [principal1 |-> r.lp1, fee1 |-> r.lf1,
                  principal2 |-> r.lp2, fee2 |-> r.lf2,
                  paidPrincipal1 |-> r.st.p1, paidFee1 |-> r.st.f1,
                  paidPrincipal2 |-> r.st.p2, paidFee2 |-> r.st.f2,
                  principal |-> r.lp1 + r.lp2, fee |-> r.lf1 + r.lf2,
                  excess |-> r.excess, reversedLinked |-> FALSE,
                  foreignLinks |-> FALSE, duplicateLinks |-> FALSE]
         ELSE [principal1 |-> 0, fee1 |-> 0, principal2 |-> 0, fee2 |-> 0,
               paidPrincipal1 |-> 0, paidFee1 |-> 0,
               paidPrincipal2 |-> 0, paidFee2 |-> 0,
               principal |-> 0, fee |-> 0, excess |-> 0,
               reversedLinked |-> FALSE, foreignLinks |-> FALSE, duplicateLinks |-> FALSE]
  BY <1>2, DistinctEvents, Zenon DEF T!Effect
<1>6. CASE T!HasOther(s,e)
  <2>1. T!Shall(s,e,T!Effect(s,e))
    BY <1>2, <1>5, <1>6, <1>52, DistinctEvents, SMT DEF T!Shall, T!LiveAmount, Balances, T!Fresh
  <2>2. Good(T!After(s,e)) BY <1>2, <1>5, <1>6, DistinctEvents, SMT DEF T!After, Balances, Good
  <2> QED BY <2>1, <2>2
<1>7. CASE ~T!HasOther(s,e)
  <2>1. T!Shall(s,e,T!Effect(s,e))
    BY <1>2, <1>7, <1>52, DistinctEvents, SMT DEF T!Shall, T!LiveAmount
  <2>2. Good(T!After(s,e)) BY <1>2, <1>4, <1>7, DistinctEvents, SMT DEF T!After, Good
  <2> QED BY <2>1, <2>2
<1> QED BY <1>6, <1>7

LEMMA Step ==
  \A s, e : Good(s) /\ e \in Events =>
                T!Shall(s,e,T!Effect(s,e)) /\ Good(T!After(s,e))
<1>1. TAKE s,e
<1>2. HAVE Good(s) /\ e \in Events
<1>3. CASE e.event = "pay" BY <1>2, <1>3, Payment, SMT DEF Events
<1>4. CASE e.event = "undo" BY <1>2, <1>4, Undo, SMT DEF Events
<1> QED BY <1>2, <1>3, <1>4, SMT DEF Events

THEOREM RuleProved == KeepsRule
<1>1. RuleInit => Good(state) BY SMT DEF RuleInit, Good, Typed, T!Start, T!Fresh, T!NoRep
<1>2. Good(state) /\ [RuleNext]_state => Good(state)' BY Step DEF RuleNext, Good, Typed
<1>3. Good(state) => RuleAt(state) BY Step DEF RuleAt
<1> QED BY <1>1, <1>2, <1>3, PTL DEF KeepsRule, RuleSpec
====
