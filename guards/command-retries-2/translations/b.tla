---- MODULE b ----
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
EXTENDS Declaration, Naturals, FiniteSets

\* The model's state:
\*   committed: the scopes whose command row is PROCESSED. The handler's
\*              business write and the receipt committed together.
\*   stuck:     the scopes whose command row stays UNDER_PROCESSING. saveInitial
\*              committed the row, but the transaction that held the handler's
\*              work rolled back.
\*   pf:        the injected failure that left an internal retry pending
\*              (0: none, 1: lost acknowledgement, 2: rolled back flush).
\*   pt:        the scope of the pending retry, or Missing.
Start == [committed |-> {}, stuck |-> {}, pf |-> 0, pt |-> Missing]

\* A fresh submit can always happen. A retry can happen only right after an
\* injected failure left one pending.
Legal(s, e) ==
  CASE e.event = "submit" -> TRUE
    [] e.event = "retry"  -> s.pf # 0

\* The scope the attempt works on.
Target(s, e) == IF e.event = "submit" THEN e.target ELSE s.pt

After(s, e) ==
  CASE e.event = "submit" ->
         \* SynchronousCommandProcessingService.exceptionWhenTheRequestAlreadyProcessed:
         \* the row is PROCESSED, so IdempotentCommandProcessSucceedException is thrown.
         \* The retry policy does not retry it, and nothing changes.
         IF e.target \in s.committed
         THEN [committed |-> s.committed, stuck |-> s.stuck, pf |-> 0, pt |-> Missing]
         \* The row is UNDER_PROCESSING and a fresh request has no last exception,
         \* so IdempotentCommandProcessUnderProcessingException is thrown. Nothing changes.
         ELSE IF e.target \in s.stuck
         THEN [committed |-> s.committed, stuck |-> s.stuck, pf |-> 0, pt |-> Missing]
         \* saveInitial, then CommandSourceService.processCommandAndSaveResult in one transaction
         ELSE IF e.failure = 0
         THEN [committed |-> s.committed \cup {e.target}, stuck |-> s.stuck, pf |-> 0, pt |-> Missing]
         \* The COMMIT succeeded but its acknowledgement was lost. The retry policy will retry.
         ELSE IF e.failure = 1
         THEN [committed |-> s.committed \cup {e.target}, stuck |-> s.stuck, pf |-> 1, pt |-> e.target]
         \* The result flush failed and the transaction rolled back. The initial row
         \* stays UNDER_PROCESSING, and the retry policy will retry.
         ELSE [committed |-> s.committed, stuck |-> s.stuck \cup {e.target}, pf |-> 2, pt |-> e.target]
    [] e.event = "retry" ->
         \* isRetry: the command id is in the request context. The row is PROCESSED, so
         \* IdempotentCommandProcessSucceedException is thrown. persistFinalErrorResult
         \* meets an optimistic lock conflict, and throwIfCommitted keeps the stored result.
         IF s.pf = 1
         THEN [committed |-> s.committed, stuck |-> s.stuck, pf |-> 0, pt |-> Missing]
         \* isRetry: the row is UNDER_PROCESSING and the last exception is the injected
         \* failure, so the attempt goes on. The handler runs, and the write and receipt commit.
         ELSE [committed |-> s.committed \cup {s.pt}, stuck |-> s.stuck \ {s.pt}, pf |-> 0, pt |-> Missing]

Effect(s, e) ==
  CASE e.event = "submit" ->
         IF e.target \in s.committed
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> TRUE]
         ELSE IF e.target \in s.stuck
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> FALSE]
         ELSE IF e.failure = 2
         THEN [invoked |-> TRUE, wrote |-> FALSE, receipt |-> FALSE]
         ELSE [invoked |-> TRUE, wrote |-> TRUE, receipt |-> TRUE]
    [] e.event = "retry" ->
         IF s.pf = 1
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> TRUE]
         ELSE [invoked |-> TRUE, wrote |-> TRUE, receipt |-> TRUE]

\* command-retries-1: "when a command attempt starts". A fresh submit and an
\* internal retry each start an attempt.
When(e) == e.event = "submit" \/ e.event = "retry"

\* command-retries-1: "While a business write has already committed for the same
\* tenant, action, entity and idempotency key"
While(s, e) == Target(s, e) \in s.committed

\* command-retries-1: "Fineract shall neither invoke its handler nor commit another
\* business write"
Shall(s, e, f) == ~f.invoked /\ ~f.wrote
====
