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

Good(y) ==
  /\ DOMAIN y = {"product","april","pending","snapshot","early","credit","debit"}
  /\ (y.product = "" => y = T!Start)
  /\ (y.pending => y.product = "monthly")
  /\ (y.product = "monthly" =>
       /\ y.early \in {0,24}
       /\ y.debit = 0
       /\ y.credit \in {0,T!MonthCredit(y)}
       /\ y.snapshot \in {0,y.credit})
  /\ (y.product \in {"net","split"} => y.early = 0)

LEMMA StoreOK ==
  \A y : Good(y) /\ y.pending => T!StoredCredit(y) = T!MonthCredit(y)
BY SMT DEF Good, T!StoredCredit, T!MonthCredit, T!Reconcile

LEMMA Closed ==
  \A y,e : Good(y) /\ T!Legal(y,e) => Good(T!After(y,e))
BY SMT DEF Good, T!Start, T!Legal, T!After, T!MonthCredit, T!StoredCredit,
           T!Reconcile, T!NetRows, T!SplitRows

LEMMA Correct ==
  \A y,e,z : Good(y) /\ T!Legal(y,e) /\ T!When(e) /\ z = T!After(y,e)
             => T!Shall(y,e,T!Ledger(z))
BY SMT DEF Good, T!Start, T!Legal, T!When, T!Shall, T!RequiredRows,
    T!Ledger, T!After, T!MonthCredit, T!StoredCredit, T!Reconcile,
    T!NetRows, T!SplitRows

THEOREM RuleProved == KeepsRule
<1>1. RuleInit => Good(state) BY SMT DEF RuleInit, Good, T!Start
<1>2. Good(state) /\ [RuleNext]_state => Good(state)' BY Closed DEF RuleNext
<1>3. Good(state) => RuleAt(state) BY Correct, SMT DEF RuleAt, T!When, T!Effect
<1> QED BY <1>1, <1>2, <1>3, PTL DEF KeepsRule, RuleSpec

Same(x,y) ==
  /\ Good(y)
  /\ y.pending \in BOOLEAN
  /\ DOMAIN x = {"product","april","early","credit","debit","read"}
  /\ (x.product = "fresh") = (y.product = "")
  /\ (x.product = "ordinary") = (y.product = "monthly")
  /\ (x.product = "net") = (y.product = "net")
  /\ (x.product = "split") = (y.product = "split")
  /\ x.april = y.april
  /\ x.early = (y.early > 0)
  /\ y.early \in {0,24}
  /\ x.credit = y.credit
  /\ x.debit = y.debit
  /\ (x.read = "idle") = (~y.pending)
  /\ (y.pending => (x.read = "present") = (y.snapshot # 0))

LEMMA LegalSame ==
  \A x,y,e : Same(x,y) => F!Legal(x,e) = T!Legal(y,e)
BY SMT DEF Same, F!Legal, F!OrdinaryAvailable, T!Legal

LEMMA StoresSame ==
  \A x,y : Same(x,y) /\ y.pending => F!StoredCredit(x) = T!StoredCredit(y)
BY SMT DEF Same, Good, F!StoredCredit, T!StoredCredit, T!Reconcile,
           F!OrdinaryEarnings, T!MonthCredit

LEMMA Move ==
  \A x,y,e,u,v :
    Same(x,y) /\ T!Legal(y,e) /\ u = F!After(x,e) /\ v = T!After(y,e)
    /\ Good(v) /\ (y.pending => F!StoredCredit(x) = T!StoredCredit(y))
    /\ DOMAIN y = {"product","april","pending","snapshot","early","credit","debit"}
    => Same(u,v)
BY SMT DEF Same, T!Legal, F!After, T!After, F!Reconcile, T!Reconcile,
    F!NetRows, T!NetRows, F!SplitRows, T!SplitRows, F!OrdinaryEarnings,
    T!MonthCredit, F!ReadStatus

LEMMA StepSame ==
  \A x,y,e : Same(x,y) /\ T!Legal(y,e) => Same(F!After(x,e),T!After(y,e))
BY Move, Closed, StoresSame, SMT DEF Same, Good

LEMMA LedgerSame ==
  \A x,y : Same(x,y) => F!LedgerEffect(x) = T!Ledger(y)
BY SMT DEF Same, F!LedgerEffect, T!Ledger

LEMMA ShallSame ==
  \A x,y,e,f : Same(x,y) => F!Shall(x,e,f) = T!Shall(y,e,f)
BY SMT DEF Same, F!Shall, T!Shall, F!RequiredRows, T!RequiredRows

LEMMA Answers == \A x,y : Same(x,y) => AgreeAt(x,y)
BY LegalSame, StepSame, LedgerSame, ShallSame, SMT
   DEF AgreeAt, F!When, T!When, F!While, T!While, F!Effect, T!Effect

THEOREM AgreementProved == Agrees
<1>1. AgreeInit => Same(first,other)
  BY SMT DEF AgreeInit, Same, Good, F!Start, T!Start
<1>2. Same(first,other) /\ [AgreeNext]_<<first,other>> => Same(first,other)'
  BY StepSame DEF AgreeNext
<1>3. Same(first,other) => AgreeAt(first,other) BY Answers
<1> QED BY <1>1, <1>2, <1>3, PTL DEF Agrees, AgreeSpec
====
