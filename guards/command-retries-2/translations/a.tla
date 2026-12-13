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
EXTENDS Declaration, FiniteSets

\* The model's state:
\*   done    - scopes whose command row is PROCESSED: the business write and the
\*             successful result committed together in one transaction
\*             (CommandSourceService.processCommandAndSaveResult).
\*   under   - scopes whose command row was saved by saveInitial as
\*             UNDER_PROCESSING, and whose transaction rolled back.
\*   pending - the scope of the executeCommand whose internal retry is pending
\*             after an injected failure, or Missing.
Start == [done |-> {}, under |-> {}, pending |-> Missing]

\* Calls are serialized, and a fresh submit can always arrive. A retry can only
\* resume an executeCommand whose attempt just hit an injected failure.
Legal(s, e) ==
  IF e.event = "submit"
  THEN TRUE
  ELSE s.pending # Missing

\* SynchronousCommandProcessingService.exceptionWhenTheRequestAlreadyProcessed,
\* on a fresh request (no COMMAND_SOURCE_ID, no last exception in the request
\* context): PROCESSED throws IdempotentCommandProcessSucceedException, and
\* UNDER_PROCESSING throws IdempotentCommandProcessUnderProcessingException.
\* In both cases the handler is not reached.
Refused(s, t) == t \in s.done \/ t \in s.under

After(s, e) ==
  IF e.event = "submit"
  THEN
    IF Refused(s, e.target)
    \* Refused before the transaction. The failure is not injected, and no retry follows.
    THEN [done |-> s.done, under |-> s.under, pending |-> Missing]
    \* saveInitial, then processCommandAndSaveResult in one transaction.
    ELSE IF e.failure = 0
    \* Normal commit.
    THEN [done |-> s.done \cup {e.target}, under |-> s.under, pending |-> Missing]
    ELSE IF e.failure = 1
    \* The commit succeeds but its acknowledgement is lost, so the retry policy is armed.
    THEN [done |-> s.done \cup {e.target}, under |-> s.under, pending |-> e.target]
    \* The result flush fails and the transaction rolls back. The row saved by
    \* saveInitial stays UNDER_PROCESSING, and the retry policy is armed.
    ELSE [done |-> s.done, under |-> s.under \cup {e.target}, pending |-> e.target]
  ELSE
    \* retry: executeCommandAttempt with isRetry (COMMAND_SOURCE_ID is in the context).
    IF s.pending \in s.done
    \* exceptionWhenTheRequestAlreadyProcessed: PROCESSED throws Succeed. The
    \* exception is not retried. persistFinalErrorResult then hits a version
    \* conflict with the stale row, and throwIfCommitted leaves the row PROCESSED.
    THEN [done |-> s.done, under |-> s.under, pending |-> Missing]
    \* UNDER_PROCESSING with a last exception that is not UnderProcessing: the
    \* attempt goes on, and the handler runs and commits with no further failure.
    ELSE [done |-> s.done \cup {s.pending}, under |-> s.under \ {s.pending}, pending |-> Missing]

Effect(s, e) ==
  IF e.event = "submit"
  THEN
    IF Refused(s, e.target)
    THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> e.target \in s.done]
    \* failure 2: the handler ran, but the rollback undid the write and the result.
    ELSE IF e.failure = 2
    THEN [invoked |-> TRUE, wrote |-> FALSE, receipt |-> FALSE]
    \* failure 0 or 1: the write and the result committed.
    ELSE [invoked |-> TRUE, wrote |-> TRUE, receipt |-> TRUE]
  ELSE
    IF s.pending \in s.done
    THEN [invoked |-> FALSE, wrote |-> FALSE, receipt |-> TRUE]
    ELSE [invoked |-> TRUE, wrote |-> TRUE, receipt |-> TRUE]

\* command-retries-1, clause by clause.
\* When a command attempt starts: a fresh submit, or the internal retry.
When(e) == e.event = "submit" \/ e.event = "retry"

\* While a business write has already committed for the same tenant, action,
\* entity and idempotency key. For a retry, the scope is the one of its executeCommand.
While(s, e) ==
  IF e.event = "submit"
  THEN e.target \in s.done
  ELSE s.pending \in s.done

\* Fineract shall neither invoke its handler nor commit another business write.
Shall(s, e, f) == ~f.invoked /\ ~f.wrote
====
