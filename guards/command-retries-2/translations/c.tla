---- MODULE c ----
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
EXTENDS Declaration, FiniteSets

\* The model's state:
\*   written - the scopes whose command row is PROCESSED. The handler's
\*             business write and the successful result commit in the same
\*             transaction (CommandSourceService.processCommandAndSaveResult),
\*             so this is also the set of scopes with a committed business write.
\*   under   - the scopes whose command row is UNDER_PROCESSING: saveInitial
\*             committed the row, but the transaction that would have
\*             processed it rolled back.
\*   pending - the scope of the internal retry that is waiting after an
\*             injected failure, or Missing when no retry is waiting.
Start == [written |-> {}, under |-> {}, pending |-> Missing]

\* A fresh submit can always happen. A retry can happen only right after an
\* injected failure (executeWithRetry: the retry policy fires only on those).
Legal(s, e) ==
  CASE e.event = "submit" -> TRUE
    [] e.event = "retry"  -> s.pending # Missing

\* SynchronousCommandProcessingService.exceptionWhenTheRequestAlreadyProcessed,
\* for a fresh request (no command id in context, no last exception):
\* PROCESSED throws Succeed, UNDER_PROCESSING throws UnderProcessing, so the
\* handler runs only when no row exists for the scope.
SubmitRuns(s, e) == e.target \notin s.written /\ e.target \notin s.under

\* On the retry the command id is in the request context (isRetry) and the
\* last exception is the injected failure: PROCESSED still throws Succeed,
\* UNDER_PROCESSING lets the attempt go on to the handler.
RetryRuns(s) == s.pending \notin s.written

After(s, e) ==
  CASE e.event = "submit" ->
         IF SubmitRuns(s, e)
         THEN
           \* failure 0: commit. failure 1: commit, ack lost, retry waits.
           \* failure 2: result flush fails, rollback, row stays
           \* UNDER_PROCESSING, retry waits.
           IF e.failure = 2
           THEN [written |-> s.written, under |-> s.under \cup {e.target},
                 pending |-> e.target]
           ELSE [written |-> s.written \cup {e.target}, under |-> s.under,
                 pending |-> IF e.failure = 1 THEN e.target ELSE Missing]
         \* Rejected before saveInitial; persistFinalErrorResult finds no
         \* command source in the context and stores nothing.
         ELSE [written |-> s.written, under |-> s.under, pending |-> Missing]
    [] e.event = "retry" ->
         IF RetryRuns(s)
         \* Retry after a rollback: handler runs, write and result commit.
         THEN [written |-> s.written \cup {s.pending},
               under |-> s.under \ {s.pending}, pending |-> Missing]
         \* Retry after a lost ack: Succeed is thrown; storing it hits the
         \* stale version, throwIfCommitted sees PROCESSED and rethrows
         \* Succeed, leaving the row as committed.
         ELSE [written |-> s.written, under |-> s.under, pending |-> Missing]

Effect(s, e) ==
  CASE e.event = "submit" ->
         IF SubmitRuns(s, e)
         THEN [invoked |-> TRUE,
               wrote |-> e.failure # 2,
               receipt |-> e.failure # 2]
         ELSE [invoked |-> FALSE,
               wrote |-> FALSE,
               receipt |-> e.target \in s.written]
    [] e.event = "retry" ->
         IF RetryRuns(s)
         THEN [invoked |-> TRUE, wrote |-> TRUE, receipt |-> TRUE]
         ELSE [invoked |-> FALSE, wrote |-> FALSE, receipt |-> TRUE]

\* command-retries-1: "when a command attempt starts" - a fresh request
\* (external retries included) or an internal retry.
When(e) == e.event = "submit" \/ e.event = "retry"

\* command-retries-1: "While a business write has already committed for the
\* same tenant, action, entity and idempotency key" - the scope of the
\* attempt: the request's target, or the scope of the waiting retry.
While(s, e) ==
  IF e.event = "submit"
  THEN e.target \in s.written
  ELSE s.pending \in s.written

\* command-retries-1: "shall neither invoke its handler nor commit another
\* business write".
Shall(s, e, f) == ~f.invoked /\ ~f.wrote
====
