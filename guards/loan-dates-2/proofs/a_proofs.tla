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

LEMMA KeptDates == \A c \in 0..2 :
  {i \in 1..3 : <<2, 3, 5>>[i] < <<0, 2, 3>>[c+1]} = (IF c = 2 THEN {1} ELSE {})
BY SMT

LEMMA FirstReplay == \A d :
  T!Replay(-3, TRUE, -2, d) = (IF 2 < d THEN 2 ELSE -3)
BY SMT DEF T!Replay, T!NextDue

LEMMA SecondReplay == \A d :
  T!Replay(-3, FALSE, -1, d) = (IF 1 < d THEN 1 ELSE -3)
BY SMT DEF T!Replay, T!NextDue

LEMMA NoReplay == \A d : \A i \in -1..2 : T!Replay(2, FALSE, i, d) = 2
BY SMT DEF T!Replay

LEMMA PrefixDates == \A e \in Events :
  /\ T!Prefix(e).ids = (IF e.cutoff = 2 THEN {1} ELSE {})
  /\ IF 1 \in T!Prefix(e).ids THEN T!Prefix(e).actual = 2 ELSE 2 > T!Prefix(e).actual
<1>1. TAKE e \in Events
<1>2. e.cutoff \in 0..2 BY SMT DEF Events
<1>3. {i \in 1..3 : <<2, 3, 5>>[i] < <<0, 2, 3>>[e.cutoff+1]} = (IF e.cutoff = 2 THEN {1} ELSE {})
  BY <1>2, KeptDates, SMT
<1>4. <<0, 2, 3>>[e.cutoff+1] = (IF e.cutoff = 2 THEN 3 ELSE IF e.cutoff = 1 THEN 2 ELSE 0)
  BY <1>2, SMT
<1> QED BY <1>3, <1>4, FirstReplay, SecondReplay, NoReplay, SMT DEF T!Prefix

LEMMA January == \A d, c :
  LET r == T!GenerateRow(d, 2 > d, c)
  IN 2 > d => (r.date = 2 /\ r.actual = 2 /\ r.pending = c /\ r.marks = 0)
<1>1. \A d : 2 > d => T!NextDue(d, 2 > d) = 2 BY SMT DEF T!NextDue
<1> QED BY <1>1, SMT DEF T!GenerateRow

LEMMA February == \A c :
  LET r == T!GenerateRow(2, FALSE, c)
  IN /\ r.date = (IF c = 0 THEN 3 ELSE 4)
     /\ r.actual = (IF c = 2 THEN 4 ELSE 3)
     /\ r.pending = 0
     /\ r.marks = (IF c = 0 THEN 0 ELSE 1)
<1>1. T!NextDue(2, FALSE) = 3 BY SMT DEF T!NextDue
<1> QED BY <1>1, SMT DEF T!GenerateRow

LEMMA March == \A c :
  LET r == T!GenerateRow(IF c = 2 THEN 4 ELSE 3, FALSE, 0)
  IN r.date = (IF c = 2 THEN 6 ELSE 5) /\ r.marks = 0
<1>1. T!NextDue(3, FALSE) = 5 BY SMT DEF T!NextDue
<1>2. T!NextDue(4, FALSE) = 6 BY SMT DEF T!NextDue
<1> QED BY <1>1, <1>2, SMT DEF T!GenerateRow

LEMMA RuleAnyState == \A s : RuleAt(s)
<1>1. TAKE s
<1>2. SUFFICES \A e \in Events : T!Shall(s, e, T!Effect(s, e)) BY DEF RuleAt
<1>3. TAKE e \in Events
<1>4. T!Prefix(e).ids = (IF e.cutoff = 2 THEN {1} ELSE {})
  BY PrefixDates, SMT
<1>5. IF 1 \in T!Prefix(e).ids THEN T!Prefix(e).actual = 2 ELSE 2 > T!Prefix(e).actual
  BY PrefixDates, SMT
<1>6. LET r == T!GenerateRow(T!Prefix(e).actual, 2 > T!Prefix(e).actual, e.change)
      IN 1 \notin T!Prefix(e).ids => (r.date = 2 /\ r.actual = 2 /\ r.pending = e.change /\ r.marks = 0)
  BY <1>5, January, SMT
<1>7. LET r == T!GenerateRow(2, FALSE, e.change)
      IN /\ r.date = (IF e.change = 0 THEN 3 ELSE 4)
         /\ r.actual = (IF e.change = 2 THEN 4 ELSE 3)
         /\ r.pending = 0
         /\ r.marks = (IF e.change = 0 THEN 0 ELSE 1)
  BY February, SMT
<1>8. LET r == T!GenerateRow(IF e.change = 2 THEN 4 ELSE 3, FALSE, 0)
      IN r.date = (IF e.change = 2 THEN 6 ELSE 5) /\ r.marks = 0
  BY March, SMT
<1> QED BY <1>4, <1>5, <1>6, <1>7, <1>8, SMT DEF T!Shall, T!Effect

THEOREM RuleProved == KeepsRule
<1>1. RuleAt(state) BY RuleAnyState
<1> QED BY <1>1, PTL DEF KeepsRule
====
