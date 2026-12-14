\* Not drafted independently: one agent drafted every translation of this guard.
\* Revised for the replay of FINERACT-1977 by one agent from develop's translation: at this revision a change sent
\* again is never an approval. Nothing else differs from develop's translation.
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
EXTENDS Declaration, Naturals, FiniteSets

\* The model's state, about the one change a sequence follows:
\*   maker   - the user who submitted it; Missing before the submission
\*   status  - the status of its committed row in the command source
\*             table; Missing while no row is committed
\*   checker - the checker its committed row records; Missing where none
\*   applied - whether its write (the client update) is committed
Start == [maker |-> Missing, status |-> Missing, checker |-> Missing, applied |-> FALSE]

\* The change waits for approval: its row is AWAITING_APPROVAL.
\* (CommandSource.isMarkedAsAwaitingApproval)
Waiting(s) == s.status = "awaiting"

\* The approver holds the task's checker permission or CHECKER_SUPER_USER.
\* (AppUser.validateHasCheckerPermissionTo)
HoldsCheckerPerm(e) == e.taskChecker \/ e.superUser

\* PortfolioCommandSourceWritePlatformServiceImpl.approveEntry ->
\* validateMakerCheckerTransaction: the row must be awaiting approval
\* (else CommandNotAwaitingApprovalException); the approver must hold a
\* checker permission (else NoAuthorizationException); and, unless the
\* same-maker-checker setting is on or the approver is a checker super-user,
\* the approver must not be the maker (else UnsupportedCommandException).
\* Then executeCommand(..., true) marks the row checked by the approver
\* (markAsChecked) and runs the handler, committed.
InboxApprovalRuns(s, e) ==
  /\ Waiting(s)
  /\ HoldsCheckerPerm(e)
  /\ (e.sameMaker \/ e.superUser \/ e.approver # s.maker)

\* logCommandSource by a user without the task permission: the change is no
\* update of the user's own details, so validateHasPermissionTo(task) throws
\* NoAuthorizationException before executeCommand, whatever checker
\* permission the user holds. Sending the change again never approves it.
ResendApprovalRuns(s, e) == FALSE

ApprovalRuns(s, e) ==
  IF e.resend THEN ResendApprovalRuns(s, e) ELSE InboxApprovalRuns(s, e)

\* There is at most one submission in a sequence, and every approval is of
\* the change submitted earlier. An approval can be sent whatever the
\* change's row holds.
Legal(s, e) ==
  CASE e.event = "submit"  -> s.maker = Missing
    [] e.event = "approve" -> s.maker # Missing

After(s, e) ==
  CASE e.event = "submit" ->
         \* SynchronousCommandProcessingService.executeCommand saves the row
         \* (saveInitialNewTransaction), then CommandSourceService.processCommand
         \* runs the handler in one transaction:
         IF e.superUser
         \* the maker is a checker super-user: markAsChecked(maker) in
         \* executeCommand, no rollback, PROCESSED, the transaction commits
         THEN [maker |-> e.maker, status |-> "processed", checker |-> e.maker, applied |-> TRUE]
         \* otherwise markAsAwaitingApproval and RollbackTransactionNotApprovedException:
         \* the write is rolled back, and the catch in executeCommand saves the
         \* row (saveResultNewTransaction) as AWAITING_APPROVAL with no checker
         ELSE [maker |-> e.maker, status |-> "awaiting", checker |-> Missing, applied |-> FALSE]
    [] e.event = "approve" ->
         IF ApprovalRuns(s, e)
         \* approved: handler runs, markAsChecked(approver), committed
         THEN [maker |-> s.maker, status |-> "processed", checker |-> e.approver, applied |-> TRUE]
         \* refused before the handler runs: nothing changes
         ELSE s

Effect(s, e) ==
  CASE e.event = "submit" ->
         \* RollbackTransactionNotApprovedException is answered as a success,
         \* so a submission is never refused here; its handler always runs.
         [refused    |-> FALSE,
          dispatched |-> TRUE,
          applied    |-> After(s, e).applied,
          state      |-> After(s, e).status,
          checker    |-> After(s, e).checker]
    [] e.event = "approve" ->
         [refused    |-> ~ApprovalRuns(s, e),
          dispatched |-> ApprovalRuns(s, e),
          applied    |-> After(s, e).applied,
          state      |-> After(s, e).status,
          checker    |-> After(s, e).checker]

\* ---------------------------------------------------------------------
\* The rule: maker-checker-1, clause by clause.

\* maker-checker-1: a release of the change takes place at a submission
\* or at an approval, so the rule is asked at every step.
When(e) == e.event = "submit" \/ e.event = "approve"

\* maker-checker-1: "while a change to that task is neither committed nor
\* recorded as processed".
While(s, e) == ~s.applied /\ s.status # "processed"

\* maker-checker-1, first release: "its maker submits it while holding the
\* checker super-user permission".
\* maker-checker-1, second release: "while it waits for approval, a user
\* approves it, from the approval inbox or by sending the same change again
\* while holding no permission for the task itself [both routes; the
\* approver never holds the task permission at an approval], and that user
\* holds the task's checker permission or the checker super-user permission
\* and either is not its maker, holds the checker super-user permission, or
\* approves it while the same-maker-checker setting is enabled".
Released(s, e) ==
  CASE e.event = "submit" -> e.superUser
    [] e.event = "approve" ->
         /\ Waiting(s)
         /\ (e.taskChecker \/ e.superUser)
         /\ (e.approver # s.maker \/ e.superUser \/ e.sameMaker)

\* maker-checker-1: "Fineract shall commit it, or record it as processed,
\* only when one of these releases it".
Shall(s, e, f) ==
  (f.applied \/ f.state = "processed") => Released(s, e)
====
