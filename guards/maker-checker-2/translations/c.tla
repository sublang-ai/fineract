\* Not drafted independently: one agent drafted every translation of this guard.
\* Revised for the replay of FINERACT-1977 by one agent from develop's translation: at this revision a change sent
\* again is never an approval. Nothing else differs from develop's translation.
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
EXTENDS Declaration, Naturals, FiniteSets

\* The model's state:
\*   sub     - whether the change has been submitted (a sequence has at most one submission)
\*   maker   - who submitted it (CommandSource.maker), Missing before the submission
\*   state   - the committed status of the change's row, Missing where no row is committed
\*   checker - the committed checker of the row (CommandSource.checker), Missing where none
\*   applied - whether the change's write on the client is committed
Start == [sub |-> FALSE, maker |-> Missing, state |-> Missing,
          checker |-> Missing, applied |-> FALSE]

\* A sequence follows one change: it is submitted once, and only a submitted
\* change can be approved, whatever state its row is in.
Legal(s, e) ==
  CASE e.event = "submit"  -> ~s.sub
    [] OTHER               -> s.sub

\* PortfolioCommandSourceWritePlatformServiceImpl.validateMakerCheckerTransaction
\* (inbox approval), and, for a resend, logCommandSource: the approver holds no
\* task permission, and the change is not an update of the approver's own
\* details, so validateHasPermissionTo refuses it (NoAuthorizationException)
\* before executeCommand, whatever else holds. From the inbox the approval is
\* accepted exactly when:
\*   the row awaits approval (isMarkedAsAwaitingApproval),
\*   the approver holds UPDATE_CLIENT_CHECKER or CHECKER_SUPER_USER
\*     (validateHasCheckerPermissionTo),
\*   and the same-maker-checker setting is on, or the approver is a checker
\*     super-user, or the approver is not the maker.
ApproveAccepted(s, e) ==
  IF e.resend
  THEN FALSE
  ELSE /\ s.state = "awaiting"
       /\ (e.taskChecker \/ e.superUser)
       /\ (e.sameMaker \/ e.superUser \/ e.approver # s.maker)

After(s, e) ==
  CASE e.event = "submit" ->
         \* SynchronousCommandProcessingService.executeCommand and
         \* CommandSourceService.processCommand: maker-checker is enabled for
         \* UPDATE_CLIENT; a checker super-user's change is marked as checked by
         \* the maker and committed; any other change is marked awaiting, its
         \* transaction rolled back, and the row saved again as awaiting
         \* (saveResultNewTransaction in the catch of executeCommand).
         IF e.superUser
         THEN [sub |-> TRUE, maker |-> e.maker, state |-> "processed",
               checker |-> e.maker, applied |-> TRUE]
         ELSE [sub |-> TRUE, maker |-> e.maker, state |-> "awaiting",
               checker |-> Missing, applied |-> FALSE]
    [] OTHER ->
         \* approveEntry -> executeCommand(..., true): markAsChecked(approver),
         \* the handler runs, committed.
         IF ApproveAccepted(s, e)
         THEN [sub |-> TRUE, maker |-> s.maker, state |-> "processed",
               checker |-> e.approver, applied |-> TRUE]
         \* Refused before executeCommand: nothing is written.
         ELSE s

Effect(s, e) ==
  CASE e.event = "submit" ->
         \* RollbackTransactionNotApprovedException is answered as a success;
         \* the handler runs in both branches.
         [refused |-> FALSE, dispatched |-> TRUE,
          applied |-> After(s, e).applied, state |-> After(s, e).state,
          checker |-> After(s, e).checker]
    [] OTHER ->
         IF ApproveAccepted(s, e)
         THEN [refused |-> FALSE, dispatched |-> TRUE,
               applied |-> After(s, e).applied, state |-> After(s, e).state,
               checker |-> After(s, e).checker]
         ELSE [refused |-> TRUE, dispatched |-> FALSE,
               applied |-> s.applied, state |-> s.state, checker |-> s.checker]

\* maker-checker-1: the releases it names.
Released(s, e) ==
  CASE e.event = "submit" ->
         \* its maker submits it while holding the checker super-user permission
         e.superUser
    [] OTHER ->
         \* while it waits for approval, a user approves it (from the inbox, or
         \* by sending it again with no task permission, which the declaration
         \* fixes: both routes count as a release), holding the task's checker permission or the checker
         \* super-user permission, and either is not its maker, holds the
         \* checker super-user permission, or the same-maker-checker setting is on
         /\ s.state = "awaiting"
         /\ (e.taskChecker \/ e.superUser)
         /\ (e.approver # s.maker \/ e.superUser \/ e.sameMaker)

\* maker-checker-1, clause by clause.
\* When: a change to the task is submitted or approved.
When(e) == e.event = "submit" \/ e.event = "approve"

\* While: the change is neither committed nor recorded as processed.
While(s, e) == ~s.applied /\ s.state # "processed"

\* Shall: it is committed, or recorded as processed, only when a release named
\* in the rule releases it.
Shall(s, e, f) == (f.applied \/ f.state = "processed") => Released(s, e)
====
