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

\* transfer-undo-2: each call starts with a fresh pair of live transfers.
Start == <<>>

\* AccountTransfersWritePlatformServiceImpl.undo accepts either execution ID.
Legal(s, e) == e.event = "undo"

\* AccountTransfersWritePlatformServiceImpl.undo looks up command.entityId()
\* by execution. The savings branch calls once per linked movement, using
\* that movement's account and ID with transfer authorization set to true.
\* SavingsAccount.undoTransaction selects by ID, and reverseAccrualsFrom
\* cannot affect ordinary withdrawals or deposits even on the same date.
\* SavingsAccountTransaction.reverse and AccountTransferTransaction.reverse
\* only set flags, leaving movement links and AccountTransferDetails intact.
Effect(s, e) ==
    LET execution == e.target
        fromRequests == {execution}
        toRequests == {execution}
    IN [reversed |-> {execution},
        withdrawals |-> fromRequests,
        deposits |-> toRequests,
        reversedWithdrawals |-> fromRequests,
        reversedDeposits |-> toRequests,
        extra |-> FALSE,
        intact |-> TRUE]

\* transfer-undo-2: no later call observes this pair.
After(s, e) == Start

\* transfer-undo-1: undo by public execution ID in isolation.
When(e) == e.event = "undo"

\* transfer-undo-1: the event supplies access to both offices and active
\* accounts without charges or accruals for both equal transfers.
While(s, e) == TRUE

\* transfer-undo-1: only the selected execution and its two movements
\* reverse. Each leg receives one correct request and all links survive.
Shall(s, e, f) ==
    /\ f.reversed = {e.target}
    /\ f.withdrawals = {e.target}
    /\ f.deposits = {e.target}
    /\ ~f.extra
    /\ f.reversedWithdrawals = {e.target}
    /\ f.reversedDeposits = {e.target}
    /\ f.intact
====
