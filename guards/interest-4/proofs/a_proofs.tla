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

SoundLedger(s) ==
  /\ DOMAIN s = {"product", "april", "early", "credit", "debit", "read"}
  /\ s.early \in BOOLEAN
  /\ (s.product = "fresh" => s = T!Start)
  /\ (s.product # "ordinary" => s.read = "idle" /\ ~s.early)
  /\ (s.product = "ordinary" =>
        /\ s.debit = 0
        /\ s.credit \in {0, T!OrdinaryEarnings(s)}
        /\ (s.read = "present" => s.credit # 0))

StepOK(s, e) ==
  SoundLedger(s) /\ T!Legal(s, e) =>
    /\ SoundLedger(T!After(s, e))
    /\ (T!When(e) /\ T!While(s, e) => T!Shall(s, e, T!Effect(s, e)))

LEMMA PostingStep == \A s : \A e \in Events : StepOK(s, e)
<1>1. TAKE s
<1>2. TAKE e \in Events
<1>3. CASE e.event = "manual"
  <2>1. DEFINE t == T!After(s, e)
  <2>2. SoundLedger(s) /\ T!Legal(s, e) =>
          /\ SoundLedger(t)
          /\ t.early = TRUE
          /\ t.credit = 0
          /\ t.debit = 0
    BY <1>3, SMT DEF t, SoundLedger, T!Start, T!Legal, T!OrdinaryAvailable,
      T!After, T!OrdinaryEarnings, T!Reconcile
  <2> QED BY <1>3, <2>2, SMT DEF t, StepOK, T!OrdinaryEarnings,
    T!Shall, T!RequiredRows, T!Effect, T!LedgerEffect
<1>4. CASE e.event = "monthly"
  <2>1. DEFINE t == T!After(s, e)
  <2>2. SoundLedger(s) /\ T!Legal(s, e) =>
          /\ SoundLedger(t)
          /\ t.early = s.early
          /\ t.credit = T!OrdinaryEarnings(s)
          /\ t.debit = 0
    BY <1>4, SMT DEF t, SoundLedger, T!Start, T!Legal, T!OrdinaryAvailable,
      T!After, T!OrdinaryEarnings, T!Reconcile
  <2> QED BY <1>4, <2>2, SMT DEF t, StepOK, T!OrdinaryEarnings,
    T!Shall, T!RequiredRows, T!Effect, T!LedgerEffect
<1>5. CASE e.event = "net"
  <2>1. DEFINE t == T!After(s, e)
  <2>2. SoundLedger(s) /\ T!Legal(s, e) =>
          /\ SoundLedger(t)
          /\ t.early = FALSE
          /\ t.credit = (IF e.negative THEN 0 ELSE 7)
          /\ t.debit = (IF e.negative THEN -5 ELSE 0)
    BY <1>5, SMT DEF t, SoundLedger, T!Start, T!Legal, T!OrdinaryAvailable,
      T!After, T!OrdinaryEarnings, T!Reconcile, T!NetRows
  <2> QED BY <1>5, <2>2, SMT DEF t, StepOK, T!OrdinaryEarnings,
    T!Shall, T!RequiredRows, T!Effect, T!LedgerEffect
<1>6. CASE e.event = "split"
  <2>1. DEFINE t == T!After(s, e)
  <2>2. SoundLedger(s) /\ T!Legal(s, e) =>
          /\ SoundLedger(t)
          /\ t.early = FALSE
          /\ t.credit = (IF e.earns THEN 7 ELSE 0)
          /\ t.debit = (IF e.owes THEN -5 ELSE 0)
    BY <1>6, SMT DEF t, SoundLedger, T!Start, T!Legal, T!OrdinaryAvailable,
      T!After, T!OrdinaryEarnings, T!Reconcile, T!SplitRows
  <2>3. CASE ~e.earns /\ ~e.owes
    BY <1>6, <2>2, <2>3, SMT DEF t, StepOK, T!Shall, T!RequiredRows,
      T!Effect, T!LedgerEffect
  <2>4. CASE ~e.earns /\ e.owes
    BY <1>6, <2>2, <2>4, SMT DEF t, StepOK, T!Shall, T!RequiredRows,
      T!Effect, T!LedgerEffect
  <2>5. CASE e.earns /\ ~e.owes
    BY <1>6, <2>2, <2>5, SMT DEF t, StepOK, T!Shall, T!RequiredRows,
      T!Effect, T!LedgerEffect
  <2>6. CASE e.earns /\ e.owes
    BY <1>6, <2>2, <2>6, SMT DEF t, StepOK, T!Shall, T!RequiredRows,
      T!Effect, T!LedgerEffect
  <2> QED BY <2>3, <2>4, <2>5, <2>6
<1>7. CASE e.event = "jobRead"
  BY <1>7, SMT DEF StepOK, SoundLedger, T!Start, T!Legal, T!OrdinaryAvailable,
    T!After, T!OrdinaryEarnings, T!When, T!While, T!ReadStatus
<1>8. CASE e.event = "postByHand"
  <2>1. DEFINE t == T!After(s, e)
  <2>2. SoundLedger(s) /\ T!Legal(s, e) =>
          /\ SoundLedger(t)
          /\ t.early = s.early
          /\ t.credit = T!OrdinaryEarnings(s)
          /\ t.debit = 0
    BY <1>8, SMT DEF t, SoundLedger, T!Start, T!Legal, T!OrdinaryAvailable,
      T!After, T!OrdinaryEarnings, T!Reconcile
  <2> QED BY <1>8, <2>2, SMT DEF t, StepOK, T!OrdinaryEarnings,
    T!Shall, T!RequiredRows, T!Effect, T!LedgerEffect
<1>9. CASE e.event = "jobStore"
  <2>1. DEFINE t == T!After(s, e)
  <2>2. SoundLedger(s) /\ T!Legal(s, e) =>
          /\ SoundLedger(t)
          /\ t.early = s.early
          /\ t.credit = T!OrdinaryEarnings(s)
          /\ t.debit = 0
    BY <1>9, SMT DEF t, SoundLedger, T!Start, T!Legal, T!OrdinaryAvailable,
      T!After, T!OrdinaryEarnings, T!Reconcile, T!StoredCredit
  <2> QED BY <1>9, <2>2, SMT DEF t, StepOK, T!OrdinaryEarnings,
    T!Shall, T!RequiredRows, T!Effect, T!LedgerEffect
<1> QED BY <1>3, <1>4, <1>5, <1>6, <1>7, <1>8, <1>9 DEF Events

THEOREM RuleProved == KeepsRule
<1>1. RuleInit => SoundLedger(state)
  BY SMT DEF RuleInit, SoundLedger, T!Start
<1>2. SoundLedger(state) /\ [RuleNext]_state => SoundLedger(state)'
  BY PostingStep DEF RuleNext, StepOK
<1>3. SoundLedger(state) => RuleAt(state)
  BY PostingStep DEF RuleAt, StepOK
<1> QED BY <1>1, <1>2, <1>3, PTL DEF KeepsRule, RuleSpec
====
