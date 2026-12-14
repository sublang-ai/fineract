---- MODULE a ----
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
EXTENDS Declaration

\* The state of the model: the command rows of the fixture, by scope, and the
\* call paused at backoff.
\*   young  scopes whose command row is PROCESSED and was made at the current
\*          audit instant, so the purge criterion does not reach it yet;
\*   old    scopes whose command row is PROCESSED and was made one retention
\*          period or more before the current audit instant;
\*   stuck  scopes whose command row stays UNDER_PROCESSING, left by a rolled
\*          back attempt whose call was abandoned before its retry;
\*   pend   the scope of the executeCommand call paused at backoff after an
\*          injected failure, or Missing when no call is paused.
\* A scope holds one command row at most: findCommandSource looks it up by
\* action, entity and idempotency key, and saveInitial refuses a second one.
\* The scope tuple carries the tenant, and the purge runs in each tenant.
Start == [young |-> {}, old |-> {}, stuck |-> {}, pend |-> Missing]

\* The scopes whose command row is PROCESSED.
Processed(s) == s.young \cup s.old

\* The scopes that hold a command row, whatever its status.
Taken(s) == Processed(s) \cup s.stuck

\* retry resumes the call paused at backoff, which exists only right after a
\* submit whose transaction reached result persistence with an injected
\* failure; the policy allows one retry. submit, elapse and purge can always
\* happen: calls are serialized.
Legal(s, e) ==
  IF e.event = "retry" THEN s.pend # Missing ELSE TRUE

Effect(s, e) ==
  CASE e.event = "submit" ->
         \* SynchronousCommandProcessingService.exceptionWhenTheRequestAlreadyProcessed,
         \* case PROCESSED: IdempotentCommandProcessSucceedException before the
         \* handler; persistFinalErrorResult finds no command source in the
         \* execution context and stores nothing, so the row keeps its result.
         IF e.target \in Processed(s)
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> TRUE]
         \* case UNDER_PROCESSING on a fresh request, with no failure recorded:
         \* IdempotentCommandProcessUnderProcessingException before the handler
         \* (were a failure recorded, saveInitial would meet the key conflict
         \* and throw the same exception). Nothing is stored.
         ELSE IF e.target \in s.stuck
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> FALSE]
         \* No row: saveInitial commits it UNDER_PROCESSING, then
         \* CommandSourceService.processCommandAndSaveResult runs the handler and
         \* saves the PROCESSED result in one transaction. Failure 1 loses the
         \* acknowledgement after the commit; failure 2 fails the flush of the
         \* result, and the business write rolls back with it.
         ELSE [invoked |-> TRUE, wrote |-> e.failure # 2, receipt |-> e.failure # 2]
    [] e.event = "retry" ->
         \* executeCommandAttempt, second attempt: COMMAND_SOURCE_ID is set, so
         \* isRetry. After a lost acknowledgement the row is PROCESSED: the
         \* attempt throws IdempotentCommandProcessSucceedException before the
         \* handler; persistFinalErrorResult saves the stale first-attempt row,
         \* meets a version conflict, and throwIfCommitted leaves the stored
         \* result in place.
         IF s.pend \in Processed(s)
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> TRUE]
         \* After the roll back the row is UNDER_PROCESSING and the last
         \* exception is the injected failure, so the attempt goes on with the
         \* same row, runs the handler and commits the write and the result.
         ELSE [invoked |-> TRUE, wrote |-> TRUE, receipt |-> TRUE]
    \* elapse and purge report nothing.
    [] e.event = "elapse" -> <<>>
    [] e.event = "purge" -> <<>>

After(s, e) ==
  CASE e.event = "submit" ->
         \* Rejected before the handler: nothing is written, no failure fires,
         \* and any paused call is abandoned.
         IF e.target \in Taken(s)
         THEN [s EXCEPT !.pend = Missing]
         \* Committed normally.
         ELSE IF e.failure = 0
         THEN [s EXCEPT !.young = @ \cup {e.target}, !.pend = Missing]
         \* Committed, acknowledgement lost: the call waits for its retry.
         ELSE IF e.failure = 1
         THEN [s EXCEPT !.young = @ \cup {e.target}, !.pend = e.target]
         \* Rolled back: the row stays UNDER_PROCESSING, the call waits.
         ELSE [s EXCEPT !.stuck = @ \cup {e.target}, !.pend = e.target]
    [] e.event = "retry" ->
         \* Rejected as processed: the row is left as it was.
         IF s.pend \in Processed(s)
         THEN [s EXCEPT !.pend = Missing]
         \* The same row turns PROCESSED; it was made at this same instant.
         ELSE [s EXCEPT !.young = @ \cup {s.pend}, !.stuck = @ \ {s.pend}, !.pend = Missing]
    \* The audit clock moves by exactly the 30 days of the period: every
    \* PROCESSED row is now at least one period old. A paused call is dropped.
    [] e.event = "elapse" ->
         [young |-> {}, old |-> s.old \cup s.young, stuck |-> s.stuck, pend |-> Missing]
    \* PurgeProcessedCommandsTasklet: deleteOlderEventsWithStatus deletes the
    \* PROCESSED rows whose madeOnDate <= now minus 30 days, which are the old
    \* ones; UNDER_PROCESSING rows stay. A paused call is dropped.
    [] e.event = "purge" ->
         [young |-> s.young, old |-> {}, stuck |-> s.stuck, pend |-> Missing]

\* command-retries-1, clause by clause.

\* The scopes in which a standalone legacy synchronous command has committed a
\* business write whose protection has not ended. The business write and the
\* PROCESSED row commit in one transaction, and the only deletion of a
\* PROCESSED row is the cleanup, at or after the configured period from its
\* creation, which is what ends the protection.
Guarded(s) == Processed(s)

\* command-retries-1: when another attempt starts, a fresh request or the
\* internal retry.
When(e) == e.event = "submit" \/ e.event = "retry"

\* command-retries-1: while a command has committed a business write for the
\* same tenant, action, entity and idempotency key as the attempt, until
\* eligible cleanup deletes its processed record.
While(s, e) ==
  IF e.event = "submit"
  THEN e.target \in Guarded(s)
  ELSE s.pend \in Guarded(s)

\* command-retries-1: neither invoke its handler nor commit another business
\* write.
Shall(s, e, f) == ~f.invoked /\ ~f.wrote
====
