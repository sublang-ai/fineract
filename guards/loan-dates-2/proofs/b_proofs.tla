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
EXTENDS SpexStatements_b, TLAPS, FiniteSetTheorems

LEMMA Shared == \A S :
  F!Cardinality(S) = Cardinality(S) /\ T!Cardinality(S) = Cardinality(S)
BY DEF F!Cardinality, T!Cardinality, Cardinality

LEMMA Counts == Cardinality({}) = 0 /\ Cardinality({1}) = 1
<1>1. Cardinality({}) = 0 BY FS_EmptySet
<1>2. Cardinality({1}) = 1 BY FS_Singleton
<1> QED BY <1>1, <1>2

LEMMA Dates ==
  /\ T!NextMonth(-1) = 1 /\ T!NextMonth(2) = 3
  /\ T!NextMonth(3) = 5 /\ T!NextMonth(4) = 6
  /\ F!NextDue(-3, FALSE) = 1 /\ F!NextDue(2, FALSE) = 3
  /\ F!NextDue(3, FALSE) = 5 /\ F!NextDue(4, FALSE) = 6
BY SMT DEF T!NextMonth, F!NextDue

LEMMA Bound == \A e \in Events :
  T!Boundary(e) = (IF e.cutoff = 2 THEN 3 ELSE IF e.cutoff = 1 THEN 2 ELSE 0)
BY SMT DEF Events, T!Boundary

LEMMA Strict == \A e \in Events :
  T!Kept(e) = (IF e.cutoff = 2 THEN {1} ELSE {})
BY SMT, Bound DEF Events, T!Kept

LEMMA Initial == \A d : F!NextDue(d, TRUE) = 2
BY DEF F!NextDue

LEMMA ReplayT == \A e \in Events :
  e.cutoff # 2 => T!Replay(e) \in {-1,1}
BY Dates, Bound, SMT DEF T!Replay

LEMMA ReplayF == \A e \in Events :
  F!Prefix(e).ids = T!Kept(e) /\
  (IF e.cutoff = 2 THEN F!Prefix(e).actual = 2 ELSE F!Prefix(e).actual \in {-3,1})
<1>1. \A e \in Events : F!Prefix(e).ids = T!Kept(e)
  BY DEF F!Prefix, T!Kept, T!Boundary
<1>2. \A e \in Events : e.cutoff = 2 => F!Prefix(e).actual = 2
  BY Initial, Dates, Strict, Bound, SMT DEF F!Prefix, F!Replay, T!Kept, T!Boundary
<1>3. \A e \in Events : e.cutoff # 2 => F!Prefix(e).actual \in {-3,1}
  BY Initial, Dates, Strict, Bound, SMT DEF F!Prefix, F!Replay, T!Kept, T!Boundary
<1> QED BY <1>1, <1>2, <1>3

LEMMA January == \A d,c :
  F!GenerateRow(d, TRUE, c) = [date |-> 2, actual |-> 2, pending |-> c, marks |-> 0]
BY Initial, SMT DEF F!GenerateRow

LEMMA February == \A c :
  F!GenerateRow(2, FALSE, c) =
    [date |-> IF c = 0 THEN 3 ELSE 4, actual |-> IF c = 2 THEN 4 ELSE 3,
     pending |-> 0, marks |-> IF c = 0 THEN 0 ELSE 1]
BY Dates, SMT DEF F!GenerateRow

LEMMA March == \A d \in {3,4} :
  F!GenerateRow(d, FALSE, 0).date = T!NextMonth(d) /\ F!GenerateRow(d, FALSE, 0).marks = 0
<1>1. \A d : F!GenerateRow(d, FALSE, 0).date = F!NextDue(d, FALSE)
  BY SMT DEF F!GenerateRow
<1>2. \A d : F!GenerateRow(d, FALSE, 0).marks = 0
  BY SMT DEF F!GenerateRow
<1>3. \A d \in {3,4} : F!NextDue(d, FALSE) = T!NextMonth(d)
  BY Dates, SMT
<1> QED BY <1>1, <1>2, <1>3

LEMMA Size == \A e \in Events :
  Cardinality(T!Kept(e)) = (IF e.cutoff = 2 THEN 1 ELSE 0)
BY Counts, Strict

Schedule(e) ==
  [retained |-> e.advances + Cardinality(T!Kept(e)), originals |-> T!Kept(e),
   first |-> 2, second |-> IF e.change = 0 THEN 3 ELSE 4,
   third |-> IF e.change = 2 THEN 6 ELSE 5, applications |-> IF e.change = 0 THEN 0 ELSE 1]

LEMMA ResultT == \A s : \A e \in Events : T!Effect(s,e) = Schedule(e)
BY Shared, Strict, ReplayT, Dates, SMT DEF T!Effect, Schedule

LEMMA RuleAny == \A s : RuleAt(s)
BY ResultT, Strict, Size, SMT DEF Schedule, RuleAt, T!Shall

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAny
<1> QED BY <1>1, PTL DEF KeepsRule

LEMMA SameEffect == \A x, y : \A e \in Events : F!Effect(x,e) = T!Effect(y,e)
<1>1. \A x : \A e \in Events : F!Effect(x,e) = Schedule(e)
  BY Shared, Strict, ReplayF, Dates, January, February, March, SMT DEF F!Effect, Schedule
<1> QED BY ResultT, <1>1

LEMMA SameRule == \A x, y : \A e \in Events : \A f :
  F!Shall(x,e,f) = T!Shall(y,e,f)
<1>1. \A f : \A e \in Events :
  f.originals = (IF e.cutoff = 2 THEN {1} ELSE {}) =>
  Cardinality(f.originals) = (IF e.cutoff = 2 THEN 1 ELSE 0)
  BY Counts
<1> QED BY Shared, <1>1, SMT DEF F!Shall, T!Shall

LEMMA AgreeAny == \A x, y : AgreeAt(x,y)
BY SameEffect, SameRule, SMT DEF AgreeAt, Events, F!Legal, T!Legal, F!When, T!When, F!While, T!While

THEOREM AgreementProved == Agrees
<1>1. AgreeAt(first, other) BY AgreeAny
<1> QED BY <1>1, PTL DEF Agrees
====
