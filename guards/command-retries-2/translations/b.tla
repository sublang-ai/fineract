\* Not drafted independently: one agent drafted every translation of this guard.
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
\* Translation of command-retries-2 over the rule command-retries-1, from
\* SynchronousCommandProcessingService, CommandSourceService,
\* CommandSourceRepository, RetryConfigurationAssembler and
\* PurgeProcessedCommandsTasklet as they stand with FINERACT-2304 merged.
EXTENDS Declaration

\* The model state. Each scope holds at most one command row, found by
\* findByActionNameAndEntityNameAndIdempotencyKey in its tenant.
\*   young   - scopes whose row is PROCESSED and was made (madeOnDate_utc)
\*             less than one retention period ago
\*   old     - scopes whose row is PROCESSED and was made one retention
\*             period ago or more
\*   open    - scopes whose row saveInitialNewTransaction committed
\*             UNDER_PROCESSING, whose handler transaction (processCommand)
\*             committed, and whose result transaction rolled back
\*   pending - the scope of the executeCommand paused at the backoff of
\*             persistenceRetry, or Missing
Start == [young |-> {}, old |-> {}, open |-> {}, pending |-> Missing]

\* Rows that hold a successful persisted result.
Processed(s) == s.young \cup s.old

\* Scopes whose command has a committed business write: processCommand is
\* @Transactional on its own, so the write is durable before the result is
\* saved, with or without a PROCESSED row.
Written(s) == Processed(s) \cup s.open

\* The scope of an attempt: a submit names it; a retry resumes the paused call.
AttemptScope(s, e) == IF e.event = "submit" THEN e.target ELSE s.pending

\* Calls are serialized; any submit, elapse or purge can happen. A retry
\* exists only while a call is paused at backoff after an injected failure.
Legal(s, e) ==
  CASE e.event = "submit" -> TRUE
    [] e.event = "retry" -> s.pending \in Scope
    [] OTHER -> TRUE

Effect(s, e) ==
  CASE e.event = "submit" ->
         \* exceptionWhenTheRequestAlreadyProcessed: PROCESSED throws
         \* IdempotentCommandProcessSucceedException, which the policy does
         \* not retry; nothing is stored.
         IF e.target \in Processed(s)
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> TRUE]
         \* UNDER_PROCESSING in a fresh request, with no last exception
         \* recorded: IdempotentCommandProcessUnderProcessingException.
         ELSE IF e.target \in s.open
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> FALSE]
         \* No row: three transactions in turn, the initial row, the handler
         \* with its write, the result. Failures touch only the third:
         \* 1 commits it and loses the acknowledgement, 2 rolls it back.
         \* The third runs under persistenceRetry, which retries on either.
         ELSE [invoked |-> TRUE, wrote |-> TRUE, receipt |-> (e.failure # 2)]
    [] e.event = "retry" ->
         \* The retried supplier is the result save alone: it sets the
         \* PROCESSED result on the row and calls saveResultSameTransaction.
         \* The handler call precedes persistenceRetry and is not repeated.
         \* PROCESSED (lost acknowledgement): stored again, still a receipt.
         IF s.pending \in Processed(s)
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> TRUE]
         \* UNDER_PROCESSING after the rolled back save: with no further
         \* storage failure the result commits now.
         ELSE IF s.pending \in s.open
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> TRUE]
         \* No row: unreachable, as only the failed submit precedes a retry.
         ELSE [invoked |-> FALSE, wrote |-> FALSE, receipt |-> FALSE]
    [] OTHER -> <<>>

After(s, e) ==
  CASE e.event = "submit" ->
         \* Refused attempts change no row; a new submit ends any pending retry.
         IF e.target \in Processed(s) \cup s.open
         THEN [s EXCEPT !.pending = Missing]
         \* Failure 2: the result flush fails and its transaction rolls back,
         \* after the handler's write was committed; the call pauses at backoff.
         ELSE IF e.failure = 2
         THEN [s EXCEPT !.open = s.open \cup {e.target}, !.pending = e.target]
         \* Failure 0 or 1: write and result commit; 1 pauses at backoff.
         ELSE [s EXCEPT !.young = s.young \cup {e.target},
                        !.pending = IF e.failure = 1 THEN e.target ELSE Missing]
    [] e.event = "retry" ->
         IF s.pending \in Processed(s)
         THEN [s EXCEPT !.pending = Missing]
         \* The row keeps its original madeOnDate; no time has passed.
         ELSE IF s.pending \in s.open
         THEN [s EXCEPT !.open = s.open \ {s.pending},
                        !.young = s.young \cup {s.pending},
                        !.pending = Missing]
         ELSE [s EXCEPT !.pending = Missing]
    \* elapse: the audit clock moves by exactly the retention period; the
    \* paused call is abandoned.
    [] e.event = "elapse" ->
         [s EXCEPT !.young = {}, !.old = s.old \cup s.young, !.pending = Missing]
    \* purge: PurgeProcessedCommandsTasklet and deleteOlderEventsWithStatus
    \* delete PROCESSED rows with madeOnDate <= now - retention, the old ones;
    \* UNDER_PROCESSING rows are not matched; the paused call is abandoned.
    [] OTHER ->
         [s EXCEPT !.old = {}, !.pending = Missing]

\* command-retries-1: when another attempt starts for the same tenant,
\* action, entity and idempotency key, whether a fresh request or the
\* internal retry.
When(e) == e.event = "submit" \/ e.event = "retry"

\* command-retries-1: while a command in that scope has committed a business
\* write, and cleanup has not committed the deletion of its processed record
\* at or after the retention period from its original creation.
While(s, e) == AttemptScope(s, e) \in Written(s)

\* command-retries-1: neither invoke its handler nor commit another business
\* write.
Shall(s, e, f) == ~f.invoked /\ ~f.wrote
====
