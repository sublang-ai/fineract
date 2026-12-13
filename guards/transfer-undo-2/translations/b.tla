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

\* transfer-undo-2: each call starts with a fresh pair of live transfers.
Start == <<>>
Legal(s, e) == TRUE
After(s, e) == Start

\* AccountTransfersWritePlatformServiceImpl.undo looks up command.entityId()
\* and calls undoTransaction once per linked savings row with its own
\* account ID, its movement ID and true. It never traverses the instruction.
Effect(s, e) ==
  LET selected == e.target
      fromOwners == {selected}
      toOwners == {selected}
  IN
    \* AccountTransferTransaction.reverse changes only the selected flag.
    [reversed |-> {selected},
     withdrawals |-> fromOwners,
     deposits |-> toOwners,
     \* SavingsAccount.undoTransaction matches by ID and calls reverse.
     \* reverseAccrualsFrom skips ordinary movements even on the same day.
     reversedWithdrawals |-> fromOwners,
     reversedDeposits |-> toOwners,
     extra |-> FALSE,
     intact |-> TRUE]

\* transfer-undo-1: the target names the owner of the public execution ID.
When(e) == e.event = "undo"

\* transfer-undo-1: office access, active accounts, isolation and absence
\* of charges and accruals are fixed by the event declaration.
While(s, e) == TRUE

\* transfer-undo-1: only the selected execution and its two movements,
\* one authorized request per leg, no other requests, all links preserved.
Shall(s, e, f) ==
  /\ f.reversed = {e.target}
  /\ f.withdrawals = {e.target}
  /\ f.deposits = {e.target}
  /\ ~f.extra
  /\ f.reversedWithdrawals = {e.target}
  /\ f.reversedDeposits = {e.target}
  /\ f.intact
====
