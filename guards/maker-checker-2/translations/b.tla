\* Not drafted independently: one agent drafted every translation of this guard.
\* Revised for the replay of FINERACT-1977 by one agent from develop's translation: at this revision a change sent
\* again is never an approval. Nothing else differs from develop's translation.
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
EXTENDS Declaration

\* The model's state: whether the change was submitted, by whom, the status
\* and checker its command source row holds as committed, and whether its
\* write (the client update) is committed.
Start ==
  [submitted |-> FALSE,
   maker     |-> Missing,
   state     |-> Missing,
   checker   |-> Missing,
   applied   |-> FALSE]

\* A sequence has at most one submission; an approval approves the change
\* submitted earlier, so it needs one. Approvals of a change that no longer
\* waits stay legal: the code refuses them, and Effect says so.
Legal(s, e) ==
  CASE e.event = "submit"  -> ~s.submitted
    [] e.event = "approve" -> s.submitted

\* An approval gets through exactly when it comes from the inbox and all of these hold.
\* Inbox (approveEntry -> validateMakerCheckerTransaction):
\*   the row is AWAITING_APPROVAL (else CommandNotAwaitingApprovalException);
\*   validateHasCheckerPermissionTo: CHECKER_SUPER_USER or UPDATE_CLIENT_CHECKER;
\*   unless isSameMakerCheckerEnabled or isCheckerSuperUser, the approver is not the maker.
\* Resend (logCommandSource): the approver holds no task permission and the change
\*   is no update of the approver's own details, so validateHasPermissionTo refuses
\*   (NoAuthorizationException) before executeCommand: a resend never gets through.
ApprovalPasses(s, e) ==
  /\ ~e.resend
  /\ s.state = "awaiting"
  /\ (e.taskChecker \/ e.superUser)
  /\ (e.sameMaker \/ e.superUser \/ e.approver # s.maker)

After(s, e) ==
  CASE e.event = "submit" ->
         \* SynchronousCommandProcessingService.executeCommand: a checker super-user's
         \* change is marked as checked by its maker (markAsChecked), and
         \* CommandSourceService.processCommand does not roll it back: committed.
         IF e.superUser
         THEN [submitted |-> TRUE, maker |-> e.maker, state |-> "processed",
               checker |-> e.maker, applied |-> TRUE]
         \* Otherwise markAsAwaitingApproval, then RollbackTransactionNotApprovedException:
         \* the write is rolled back, and SynchronousCommandProcessingService saves
         \* the row (saveResultNewTransaction) as awaiting, with no checker.
         ELSE [submitted |-> TRUE, maker |-> e.maker, state |-> "awaiting",
               checker |-> Missing, applied |-> FALSE]
    [] e.event = "approve" ->
         \* executeCommand(..., isApprovedByChecker = true): handler runs, and
         \* markAsChecked(approver) commits the row as PROCESSED with the write.
         IF ApprovalPasses(s, e)
         THEN [submitted |-> TRUE, maker |-> s.maker, state |-> "processed",
               checker |-> e.approver, applied |-> TRUE]
         \* A refused approval throws before executeCommand: nothing changes.
         ELSE s

Effect(s, e) ==
  CASE e.event = "submit" ->
         \* RollbackTransactionNotApprovedException is no refusal; the handler ran.
         [refused    |-> FALSE,
          dispatched |-> TRUE,
          applied    |-> After(s, e).applied,
          state      |-> After(s, e).state,
          checker    |-> After(s, e).checker]
    [] e.event = "approve" ->
         [refused    |-> ~ApprovalPasses(s, e),
          dispatched |-> ApprovalPasses(s, e),
          applied    |-> After(s, e).applied,
          state      |-> After(s, e).state,
          checker    |-> After(s, e).checker]

\* maker-checker-1, clause by clause.

\* A release, as the rule lists them.
Released(s, e) ==
  CASE e.event = "submit" ->
         \* maker-checker-1: its maker submits it holding the checker super-user permission.
         e.superUser
    [] e.event = "approve" ->
         \* maker-checker-1: while it waits for approval, a user approves it (from the
         \* inbox, or by resending while holding no task permission), holding the
         \* task's checker permission or the checker super-user permission, and either
         \* not its maker, a checker super-user, or with same-maker-checker enabled.
         /\ s.state = "awaiting"
         /\ (e.taskChecker \/ e.superUser)
         /\ (e.approver # s.maker \/ e.superUser \/ e.sameMaker)

\* maker-checker-1: when a change to the task is submitted or approved ...
When(e) == e.event \in {"submit", "approve"}

\* maker-checker-1: ... while that change is neither committed nor recorded as processed.
While(s, e) == ~s.applied /\ s.state # "processed"

\* maker-checker-1: Fineract shall commit it, or record it as processed, only when a release lets it.
Shall(s, e, f) == (f.applied \/ f.state = "processed") => Released(s, e)
====
