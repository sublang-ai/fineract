\* Not drafted independently: one agent drafted every translation of this guard.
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
\* Revised for the parent of FINERACT-2304 (e77f783609): at this revision the
\* handler's business write and the result of the command commit in separate
\* transactions, and both run inside the retried supplier of executeCommand.
\* The model follows that code at every step but one: the internal retry after
\* a failed result save, where it states what the rule requires instead, so
\* that the code is run against the rule there.
EXTENDS Declaration

\* The state of the model: the command rows of the fixture, by scope, and the
\* call paused at backoff.
\*   young  scopes whose command row is PROCESSED and was made at the current
\*          audit instant, so the purge criterion does not reach it yet;
\*   old    scopes whose command row is PROCESSED and was made one retention
\*          period or more before the current audit instant;
\*   stuck  scopes whose command row is UNDER_PROCESSING although the handler's
\*          business write is committed: the result save failed and rolled
\*          back on its own;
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
\* submit whose result save met an injected failure; the policy allows one
\* retry. submit, elapse and purge can always happen: calls are serialized.
Legal(s, e) ==
  IF e.event = "retry" THEN s.pend # Missing ELSE TRUE

Effect(s, e) ==
  CASE e.event = "submit" ->
         \* SynchronousCommandProcessingService.exceptionWhenTheRequestAlreadyProcessed,
         \* case PROCESSED: IdempotentCommandProcessSucceedException before the
         \* handler. Nothing is stored and the row keeps its result.
         IF e.target \in Processed(s)
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> TRUE]
         \* case UNDER_PROCESSING on a fresh request: its context holds no last
         \* exception, so IdempotentCommandProcessUnderProcessingException
         \* before the handler. Nothing is stored.
         ELSE IF e.target \in s.stuck
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> FALSE]
         \* No row: saveInitialNewTransaction commits it UNDER_PROCESSING, then
         \* CommandSourceService.processCommand runs the handler and commits
         \* the business write in its own transaction, and only then
         \* saveResultSameTransaction opens another one for the PROCESSED
         \* result. Failure 1 loses the acknowledgement after that commit;
         \* failure 2 fails the flush of the result, which rolls back alone:
         \* the business write is already committed.
         ELSE [invoked |-> TRUE, wrote |-> TRUE, receipt |-> e.failure # 2]
    [] e.event = "retry" ->
         \* executeCommand, second run of the supplier: COMMAND_SOURCE_ID is
         \* set, so isRetry. After a lost acknowledgement the row is PROCESSED
         \* and the attempt throws IdempotentCommandProcessSucceedException
         \* before the handler.
         IF s.pend \in Processed(s)
         THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> TRUE]
         \* After the failed result save the row is UNDER_PROCESSING and the
         \* business write is committed. This arm states what command-retries-1
         \* requires there and not what the code of this revision does: the
         \* retry is refused before the handler, as a fresh request is, and
         \* nothing is stored. (The code lets the attempt go on, see the commit
         \* before this one.)
         ELSE [invoked |-> FALSE, wrote |-> FALSE, receipt |-> FALSE]
    \* elapse and purge report nothing.
    [] e.event = "elapse" -> <<>>
    [] e.event = "purge" -> <<>>

After(s, e) ==
  CASE e.event = "submit" ->
         \* Rejected before the handler: nothing is written, no failure fires,
         \* and any paused call is abandoned.
         IF e.target \in Taken(s)
         THEN [s EXCEPT !.pend = Missing]
         \* Write and result committed normally.
         ELSE IF e.failure = 0
         THEN [s EXCEPT !.young = @ \cup {e.target}, !.pend = Missing]
         \* Both committed, acknowledgement lost: the call waits for its retry.
         ELSE IF e.failure = 1
         THEN [s EXCEPT !.young = @ \cup {e.target}, !.pend = e.target]
         \* Write committed, result rolled back: the row stays
         \* UNDER_PROCESSING and the call waits for its retry.
         ELSE [s EXCEPT !.stuck = @ \cup {e.target}, !.pend = e.target]
    [] e.event = "retry" ->
         \* Rejected as processed: the row is left as it was.
         IF s.pend \in Processed(s)
         THEN [s EXCEPT !.pend = Missing]
         \* Refused, as required: the row stays UNDER_PROCESSING.
         ELSE [s EXCEPT !.pend = Missing]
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
\* business write whose protection has not ended. Every scope with a PROCESSED
\* row has one, and so has every scope whose result save failed after the
\* handler's transaction committed. The only thing that ends the protection is
\* the cleanup's deletion of the processed record, at or after the configured
\* period from its creation; a scope without a processed record has none to
\* delete.
Guarded(s) == Processed(s) \cup s.stuck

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
