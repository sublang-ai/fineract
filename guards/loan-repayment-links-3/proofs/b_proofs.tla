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

InstOK(i) == i.pp1 \in Int /\ i.pp2 \in Int /\ i.pf1 \in Int /\ i.pf2 \in Int
ResOK(i,m,r) ==
  /\ InstOK(r.inst)
  /\ r.lp1 = r.inst.pp1 - i.pp1
  /\ r.lp2 = r.inst.pp2 - i.pp2
  /\ r.lf1 = r.inst.pf1 - i.pf1
  /\ r.lf2 = r.inst.pf2 - i.pf2
  /\ r.excess = m - (r.lp1 + r.lp2) - (r.lf1 + r.lf2)
LEMMA MinInt == \A u,v \in Int : T!Min(u,v) \in Int
BY SMT DEF T!Min
LEMMA SameMin == \A u,v : T!Min(u,v) = F!Min(u,v)
BY DEF T!Min, F!Min
LEMMA Process == \A i,m,d : InstOK(i) /\ m \in Int => ResOK(i,m,T!Apply(i,m,d))
<1>1. TAKE i,m,d
<1> QED BY MinInt, SMTT(25) DEF InstOK, ResOK, T!Apply

Pair(i,j) == i.p1 = j.pp1 /\ i.p2 = j.pp2 /\ i.f1 = j.pf1 /\ i.f2 = j.pf2
Matched(r,t) == Pair(r.st,t.inst) /\ r.lp1 = t.lp1 /\ r.lp2 = t.lp2
                 /\ r.lf1 = t.lf1 /\ r.lf2 = t.lf2 /\ r.excess = t.excess
RepSet == [amount : Int,late : BOOLEAN,live : BOOLEAN]
Good(s) ==
 /\ s.reps \in Seq(RepSet)
 /\ InstOK(s.inst)
 /\ Len(s.reps) \in 0..2
 /\ DOMAIN s.reps = 1..Len(s.reps)
 /\ \A k \in 1..Len(s.reps) : s.reps[k].amount \in Int /\ s.reps[k].late \in BOOLEAN
Same(x,y) ==
 /\ Good(y)
 /\ x.n = Len(y.reps) /\ x.undone = y.undone
 /\ Pair(x.inst,y.inst)
 /\ DOMAIN x.reps = 1..2
 /\ \A k \in 1..x.n : x.reps[k] = y.reps[k] /\ (~x.undone => x.reps[k].live)
LEMMA App == \A s,r,S : r \in S /\ s \in Seq(S) /\ Len(s) \in 0..2 /\ DOMAIN s = 1..Len(s) =>
 /\ Len(Append(s,r)) = Len(s)+1
 /\ DOMAIN Append(s,r) = 1..(Len(s)+1)
 /\ Append(s,r)[Len(s)+1] = r
 /\ \A k \in 1..Len(s) : Append(s,r)[k] = s[k]
BY SMT
LEMMA Update == \A s,w : Len(s) \in 0..2 /\ DOMAIN s = 1..Len(s) /\ w \in DOMAIN s =>
 Len([s EXCEPT ![w].live = FALSE]) = Len(s)
BY SMT
LEMMA InitOK == Same(F!Start,T!Start)
BY SMT DEF Same, Good, F!Start, T!Start, Pair, F!Fresh, T!ZeroInst, InstOK

LEMMA Ev == \A e \in Events :
 (e.event = "pay" /\ e.amount \in Int /\ e.late \in BOOLEAN)
 \/ (e.event = "undo" /\ e.which \in 1..2)
BY SMT DEF Events
LEMMA PayOK == \A s,e : Good(s) /\ e.amount \in Int =>
 ResOK(s.inst,e.amount,T!PayRes(s,e))
BY Process DEF Good, T!PayRes
LEMMA UndoOK == \A s,e : Good(s) /\ e.which \in 1..2 =>
 IF T!HasRem(s,e) THEN ResOK(T!ZeroInst,T!Rem(s,e).amount,T!UndoRes(s,e))
 ELSE T!UndoRes(s,e) = T!NoRep
<1>1. TAKE s,e
<1>2. Good(s) /\ e.which \in 1..2 /\ T!HasRem(s,e) => T!Rem(s,e).amount \in Int /\ T!Rem(s,e).late \in BOOLEAN
 BY SMT DEF Good,T!Rem,T!HasRem
<1>3. InstOK(T!ZeroInst) BY SMT DEF InstOK,T!ZeroInst
<1> QED BY <1>2, <1>3, Process DEF T!UndoRes
Balanced(m,r) ==
 /\ r.inst.pp1 = r.lp1 /\ r.inst.pp2 = r.lp2
 /\ r.inst.pf1 = r.lf1 /\ r.inst.pf2 = r.lf2
 /\ r.excess = m - (r.lp1+r.lp2) - (r.lf1+r.lf2)
LEMMA Simple == \A m,r : ResOK(T!ZeroInst,m,r) => Balanced(m,r)
BY SMT DEF Balanced, ResOK, T!ZeroInst, InstOK

UndoView(r) ==
 [principal1 |-> r.lp1, fee1 |-> r.lf1, principal2 |-> r.lp2, fee2 |-> r.lf2,
  paidPrincipal1 |-> r.inst.pp1, paidFee1 |-> r.inst.pf1,
  paidPrincipal2 |-> r.inst.pp2, paidFee2 |-> r.inst.pf2,
  principal |-> r.lp1 + r.lp2, fee |-> r.lf1 + r.lf2, excess |-> r.excess,
  reversedLinked |-> FALSE, foreignLinks |-> FALSE, duplicateLinks |-> FALSE]
LEMMA UndoViewOK == \A s,e : e.event = "undo" =>
 T!Effect(s,e) = UndoView(T!UndoRes(s,e))
BY SMT DEF T!Effect,UndoView
LEMMA ViewShall == \A s,e,r :
 e.event = "undo" /\
 (IF T!HasRem(s,e) THEN Balanced(T!Rem(s,e).amount,r) ELSE r = T!NoRep) =>
 T!Shall(s,e,UndoView(r))
BY SMT DEF T!Shall,T!LinksSound,UndoView,T!NoRep,T!ZeroInst,Balanced
PayView(i,r) ==
 [principal1 |-> r.lp1, fee1 |-> r.lf1, principal2 |-> r.lp2, fee2 |-> r.lf2,
  addedPrincipal1 |-> r.inst.pp1 - i.pp1, addedFee1 |-> r.inst.pf1 - i.pf1,
  addedPrincipal2 |-> r.inst.pp2 - i.pp2, addedFee2 |-> r.inst.pf2 - i.pf2,
  principal |-> r.lp1 + r.lp2, fee |-> r.lf1 + r.lf2, excess |-> r.excess,
  foreignLinks |-> FALSE, duplicateLinks |-> FALSE]
LEMMA PayViewOK == \A s,e : e.event = "pay" =>
 T!Effect(s,e) = PayView(s.inst,T!PayRes(s,e))
BY SMT DEF T!Effect,PayView
LEMMA PayShall == \A s,e,r :
 e.event = "pay" /\ ResOK(s.inst,e.amount,r) =>
 T!Shall(s,e,PayView(s.inst,r))
BY SMT DEF T!Shall,T!LinksSound,PayView,ResOK
LEMMA AtGood == \A s : Good(s) => RuleAt(s)
<1>1. TAKE s
<1>2. \A e \in Events : Good(s) => T!Shall(s,e,T!Effect(s,e))
 <2>1. TAKE e \in Events
 <2>2. CASE e.event = "pay" /\ e.amount \in Int
  <3>1. Good(s) => ResOK(s.inst,e.amount,T!PayRes(s,e)) BY PayOK,<2>2
  <3> QED BY <3>1,<2>2,PayViewOK,PayShall
 <2>3. CASE e.event = "undo" /\ e.which \in 1..2
  <3>1. Good(s) => IF T!HasRem(s,e) THEN Balanced(T!Rem(s,e).amount,T!UndoRes(s,e))
                   ELSE T!UndoRes(s,e) = T!NoRep BY UndoOK,Simple,<2>3
  <3> QED BY <3>1,<2>3,UndoViewOK,ViewShall
 <2> QED BY Ev,<2>2,<2>3
<1> QED BY <1>2 DEF RuleAt

LEMMA LegalEqual == \A x,y,e : Same(x,y) /\ e \in Events => F!Legal(x,e) = T!Legal(y,e)
<1>1. TAKE x,y,e
<1>2. Same(x,y) =>
 ((\E k \in 1..2 : k <= x.n /\ x.reps[k].live /\ x.reps[k].late) = T!LiveLateExists(y))
 BY SMT DEF Same, Good, T!LiveLateExists
<1> QED BY SMT,<1>2 DEF Same,Good,F!Legal,T!Legal,Events

Remaining(x,y,e) ==
 /\ F!HasOther(x,e) = T!HasRem(y,e)
 /\ T!HasRem(y,e) => x.reps[F!Other(e)] = T!Rem(y,e)
                       /\ T!Rem(y,e).amount \in Int /\ T!Rem(y,e).late \in BOOLEAN
LEMMA OtherEqual == \A x,y,e : Same(x,y) /\ e.which \in 1..2 /\ e.which <= x.n =>
 Remaining(x,y,e)
BY SMT DEF Same,Good,Remaining,F!HasOther,F!Other,T!HasRem,T!Rem

LEMMA ShallEqual == \A x,y,e,f :
 (e.event = "pay" \/ (e.event = "undo" /\ Remaining(x,y,e))) =>
   F!Shall(x,e,f) = T!Shall(y,e,f)
BY SMT DEF Remaining,F!Shall,T!Shall,F!LiveAmount,T!LinksSound

LEMMA GoodStep == \A s,e : Good(s) /\ e \in Events /\ T!Legal(s,e) => Good(T!After(s,e))
<1>1. TAKE s,e
<1>2. CASE e.event = "pay" /\ e.amount \in Int /\ e.late \in BOOLEAN
 <2>1. Good(s) => InstOK(T!PayRes(s,e).inst) BY <1>2,PayOK DEF ResOK
 <2>2. DEFINE r == [amount |-> e.amount,late |-> e.late,live |-> TRUE]
 <2>3. Good(s) => /\ Len(Append(s.reps,r)) = Len(s.reps)+1
                   /\ DOMAIN Append(s.reps,r) = 1..(Len(s.reps)+1)
                   /\ Append(s.reps,r)[Len(s.reps)+1] = r
                   /\ \A k \in 1..Len(s.reps) : Append(s.reps,r)[k] = s.reps[k]
   BY App,<1>2,SMT DEF Good,RepSet,r
 <2> QED BY <2>1,<2>3,<1>2,SMT DEF Good,T!Legal,T!After,r,RepSet
<1>3. CASE e.event = "undo" /\ e.which \in 1..2
 <2>1. Good(s) => InstOK(T!UndoRes(s,e).inst) BY <1>3,UndoOK,SMT DEF ResOK,InstOK,T!NoRep,T!ZeroInst
 <2>2. Good(s) /\ T!Legal(s,e) => Len([s.reps EXCEPT ![e.which].live = FALSE]) = Len(s.reps)
   BY <1>3,Update,SMT DEF Good,T!Legal
 <2> QED BY <2>1,<2>2,<1>3,SMT DEF Good,T!Legal,T!After,RepSet
<1> QED BY <1>2,<1>3,Ev

THEOREM RuleProved == KeepsRule
<1>1. RuleInit => Good(state) BY InitOK DEF RuleInit,Same
<1>2. Good(state) /\ [RuleNext]_state => Good(state)' BY GoodStep DEF RuleNext
<1>3. Good(state) => RuleAt(state) BY AtGood
<1> QED BY <1>1,<1>2,<1>3,PTL DEF KeepsRule,RuleSpec

LEMMA MinFInt == \A u,v \in Int : F!Min(u,v) \in Int
BY SMT DEF F!Min
FirstOK(i,m,r) ==
 /\ r.st.f1 = i.f1 + r.lf1 /\ r.st.f2 = i.f2 + r.lf2
 /\ r.st.p1 = i.p1 + r.lp1 /\ r.st.p2 = i.p2 + r.lp2
 /\ r.excess = m - (r.lp1 + r.lp2) - (r.lf1 + r.lf2)
LEMMA LateOK == \A i,m : i.p1 \in Int /\ i.p2 \in Int /\ i.f1 \in Int /\ i.f2 \in Int /\ m \in Int =>
 FirstOK(i,m,F!LateProc(i,m))
<1>1. TAKE i,m
<1> QED BY MinFInt,SMTT(25) DEF F!LateProc,FirstOK
LEMMA EarlyOK == \A i,m : i.p1 \in Int /\ i.p2 \in Int /\ i.f1 \in Int /\ i.f2 \in Int /\ m \in Int =>
 FirstOK(i,m,F!EarlyProc(i,m))
<1>1. TAKE i,m
<1> QED BY MinFInt,SMTT(25) DEF F!EarlyProc,FirstOK
LEMMA MatchByLinks == \A i,j,m,r,t :
 Pair(i,j) /\ InstOK(j) /\ FirstOK(i,m,r) /\ ResOK(j,m,t) /\
 r.lp1 = t.lp1 /\ r.lp2 = t.lp2 /\ r.lf1 = t.lf1 /\ r.lf2 = t.lf2 => Matched(r,t)
BY SMT DEF Pair,InstOK,FirstOK,ResOK,Matched
LEMMA LateEqual == \A i,j,m : Pair(i,j) /\ InstOK(j) /\ m \in Int =>
 Matched(F!LateProc(i,m),T!Apply(j,m,TRUE))
<1>1. TAKE i,j,m
<1>2. Pair(i,j) /\ InstOK(j) /\ m \in Int => F!LateProc(i,m).lf1 = T!Apply(j,m,TRUE).lf1
 BY SMTT(20),SameMin,MinInt DEF InstOK,Pair,F!LateProc,T!Apply
<1>3. Pair(i,j) /\ InstOK(j) /\ m \in Int => F!LateProc(i,m).lp1 = T!Apply(j,m,TRUE).lp1
 BY SMTT(20),SameMin,MinInt DEF InstOK,Pair,F!LateProc,T!Apply
<1>4. Pair(i,j) /\ InstOK(j) /\ m \in Int => F!LateProc(i,m).lf2 = T!Apply(j,m,TRUE).lf2
 BY SMTT(20),SameMin,MinInt DEF InstOK,Pair,F!LateProc,T!Apply
<1>5. Pair(i,j) /\ InstOK(j) /\ m \in Int => F!LateProc(i,m).lp2 = T!Apply(j,m,TRUE).lp2
 BY SMTT(20),SameMin,MinInt DEF InstOK,Pair,F!LateProc,T!Apply
<1>6. Pair(i,j) /\ InstOK(j) /\ m \in Int => FirstOK(i,m,F!LateProc(i,m))
 BY LateOK DEF Pair,InstOK
<1>7. InstOK(j) /\ m \in Int => ResOK(j,m,T!Apply(j,m,TRUE)) BY Process
<1> QED BY <1>2,<1>3,<1>4,<1>5,<1>6,<1>7,MatchByLinks
LEMMA EarlyEqual == \A i,j,m : Pair(i,j) /\ InstOK(j) /\ m \in Int =>
 Matched(F!EarlyProc(i,m),T!Apply(j,m,FALSE))
<1>1. TAKE i,j,m
<1>2. Pair(i,j) /\ InstOK(j) /\ m \in Int => F!EarlyProc(i,m).lf1 = T!Apply(j,m,FALSE).lf1
 BY SMTT(20),SameMin,MinInt DEF InstOK,Pair,F!EarlyProc,T!Apply
<1>3. Pair(i,j) /\ InstOK(j) /\ m \in Int => F!EarlyProc(i,m).lp1 = T!Apply(j,m,FALSE).lp1
 BY SMTT(20),SameMin,MinInt DEF InstOK,Pair,F!EarlyProc,T!Apply
<1>4. Pair(i,j) /\ InstOK(j) /\ m \in Int => F!EarlyProc(i,m).lf2 = T!Apply(j,m,FALSE).lf2
 BY SMTT(20),SameMin,MinInt DEF InstOK,Pair,F!EarlyProc,T!Apply
<1>5. Pair(i,j) /\ InstOK(j) /\ m \in Int => F!EarlyProc(i,m).lp2 = T!Apply(j,m,FALSE).lp2
 BY SMTT(20),SameMin,MinInt DEF InstOK,Pair,F!EarlyProc,T!Apply
<1>6. Pair(i,j) /\ InstOK(j) /\ m \in Int => FirstOK(i,m,F!EarlyProc(i,m))
 BY EarlyOK DEF Pair,InstOK
<1>7. InstOK(j) /\ m \in Int => ResOK(j,m,T!Apply(j,m,FALSE)) BY Process
<1> QED BY <1>2,<1>3,<1>4,<1>5,<1>6,<1>7,MatchByLinks
LEMMA Both == \A i,j,m,d : Pair(i,j) /\ InstOK(j) /\ m \in Int /\ d \in BOOLEAN =>
   Matched(F!Proc(i,m,d),T!Apply(j,m,d))
BY LateEqual,EarlyEqual DEF F!Proc

LEMMA PayMatched == \A x,y,e : Same(x,y) /\ e.amount \in Int /\ e.late \in BOOLEAN =>
 Matched(F!Proc(x.inst,e.amount,e.late), T!PayRes(y,e))
BY Both DEF T!PayRes,Same,Good

LEMMA ReplayMatched == \A x,y,e : Remaining(x,y,e) /\ T!HasRem(y,e) =>
 Matched(F!Replay(x,e),T!UndoRes(y,e))
<1>1. Pair(F!Fresh,T!ZeroInst) /\ InstOK(T!ZeroInst) BY SMT DEF Pair,F!Fresh,T!ZeroInst,InstOK
<1> QED BY <1>1,Both DEF Remaining,T!UndoRes,F!Replay

LEMMA Each == \A x,y,e : Same(x,y) /\ e \in Events /\ F!Legal(x,e) =>
  /\ F!Effect(x,e) = T!Effect(y,e)
  /\ \A f : F!Shall(x,e,f) = T!Shall(y,e,f)
  /\ Same(F!After(x,e),T!After(y,e))
<1>1. TAKE x,y,e
<1>2. Same(x,y) /\ e \in Events /\ F!Legal(x,e) => Good(T!After(y,e))
  BY LegalEqual,GoodStep DEF Same
<1>3. CASE e.event = "pay" /\ e.amount \in Int /\ e.late \in BOOLEAN
 <2>1. Same(x,y) => Matched(F!Proc(x.inst,e.amount,e.late), T!PayRes(y,e))
   BY PayMatched,<1>3
 <2>2. Same(x,y) => F!Effect(x,e) = T!Effect(y,e)
   BY <1>3,<2>1,SMT DEF F!Effect,T!Effect,Matched,Pair,Same
 <2>3. DEFINE r == [amount |-> e.amount,late |-> e.late,live |-> TRUE]
 <2>4. Good(y) => /\ Len(Append(y.reps,r)) = Len(y.reps)+1
                   /\ Append(y.reps,r)[Len(y.reps)+1] = r
                   /\ \A k \in 1..Len(y.reps) : Append(y.reps,r)[k] = y.reps[k]
   BY App,<1>3,SMT DEF Good,RepSet,r
 <2>5. Same(x,y) /\ e \in Events /\ F!Legal(x,e) => Same(F!After(x,e),T!After(y,e))
   BY <1>2,<1>3,<2>1,<2>4,SMT DEF Same,Good,Matched,F!Legal,F!After,T!After,r
 <2> QED BY <2>2,<2>5,ShallEqual,<1>3
<1>4. CASE e.event = "undo" /\ e.which \in 1..2
 <2>1. Same(x,y) /\ F!Legal(x,e) => Remaining(x,y,e)
   BY OtherEqual,<1>4 DEF F!Legal
 <2>2. Remaining(x,y,e) /\ T!HasRem(y,e) => Matched(F!Replay(x,e),T!UndoRes(y,e))
   BY ReplayMatched
 <2>3. Remaining(x,y,e) /\ ~T!HasRem(y,e) => T!UndoRes(y,e) = T!NoRep
   BY DEF T!UndoRes
 <2>4. Remaining(x,y,e) => F!Effect(x,e) = T!Effect(y,e)
   BY <1>4,<2>2,<2>3,SMT DEF F!Effect,T!Effect,Remaining,Matched,Pair,T!NoRep,T!ZeroInst
 <2>5. Same(x,y) /\ F!Legal(x,e) => Len([y.reps EXCEPT ![e.which].live = FALSE]) = x.n
   BY Update,<1>4,SMT DEF Same,Good,F!Legal
 <2>6. Same(x,y) /\ e \in Events /\ F!Legal(x,e) => Same(F!After(x,e),T!After(y,e))
   BY <1>2,<1>4,<2>1,<2>2,<2>3,<2>5,SMT DEF Same,Good,Matched,Remaining,F!Legal,F!After,T!After,Pair,T!NoRep,T!ZeroInst,F!Fresh,RepSet
 <2> QED BY <2>1,<2>4,<2>6,ShallEqual,<1>4
<1> QED BY <1>3,<1>4,Ev

THEOREM AgreementProved == Agrees
<1>1. AgreeInit => Same(first,other) BY InitOK DEF AgreeInit
<1>2. Same(first,other) /\ [AgreeNext]_<<first,other>> => Same(first,other)'
 BY Each DEF AgreeNext
<1>3. Same(first,other) => AgreeAt(first,other)
 BY Each,LegalEqual DEF AgreeAt,F!When,T!When,F!While,T!While
<1> QED BY <1>1,<1>2,<1>3,PTL DEF Agrees,AgreeSpec
====
