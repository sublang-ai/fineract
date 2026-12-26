## Held

### H1 Transfer details
A generated details ID identifies the sending and receiving offices, clients, accounts and transfer type. Each side has savings and loan slots. Details carry a list of executions and an optional standing instruction. Several executions can point back to one set of details.

### H2 Standing instruction and history
An instruction has its own ID, details link, name, status, priority, amount, type, validity dates, recurrence pattern, partial payment choice and last run date. A history entry has its own ID, instruction ID, status, amount or failure information. The history writer receives no execution ID.

### H3 Execution
The public transfer ID identifies one execution. It holds a details link, separate outgoing and incoming savings movement links, separate loan movement links, payment information, date, optional time and offset, currency, amount, description and a reversed flag initially false. The instruction association goes through details. Amount, account pair, date and list position do not form the ID.

### H4 Savings movement
Each movement has a generated ID, account, office, type, date, optional time and offset, amount, payment and reference information, optional external ID, creation information, balance and overdraft values, charge links, force flag, reversed flag and a separate indication of a reversal entry. An outgoing savings movement is a withdrawal and an incoming one a deposit on the creation paths below. The movement and execution have independent reversed flags.

### H5 Account and owner
An account ID selects a versioned account with currency, product and status, client or group, transactions, charges, balances, holds, minimum and overdraft rules, interest terms and last posting information. The office comes from the client when present, otherwise the group. The owner carries active status and the client has an office joining date. Each office has a hierarchy string. A working account can also carry a partial movement list and a temporary list of old and replacement movement pairs.

### H6 Request and processing state
The operator has permissions and an office. A command carries an action, kind of resource, target ID and request data. Its processing record has a separate ID, duplicate request key, approval and processing state and result. A savings undo takes an account ID, movement ID and a yes or no permission to modify a transfer movement. Each call takes that choice from its caller.

### H7 Dates and calculation settings
The current action supplies the business date. Settings include backdating limits, interest cutoff and relaxation days, financial year start, posting period, rounding, separate reversal posting and next-day interest transfers. Each calculation can hold sets of earlier movement IDs and earlier reversed IDs for the account.

## Operations

### O1 Submit transfer undo
An operator or program posts to the numbered transfer with command “undo”. Other commands stop here. The number becomes the target ID. The service authenticates the user, routes a checker-only user to approval of a matching pending submission or refuses if none exists, otherwise checks permission, duplicate pending submission and whether updates are allowed. It parses the request, resolves the duplicate key, checks earlier processing and prepares a command record. Outside an enclosing batch it saves the initial record separately. Refusals here leave transfers untouched. A new attempt starts O2 in the command transaction.

### O2 Undo one execution
1. Read H3 by target ID. Stop on missing or already reversed. Read its details. Obtain both account offices, preferring savings on each side. Check the sending hierarchy and then the receiving hierarchy against the current user's prefix. Denial ends the attempt before any movement request.
2. Determine each account type, preferring a loan when present. An absent account can stop office resolution or type selection. For two savings accounts read the outgoing movement, its own account ID and its movement ID. Call O3 once with those IDs and permission set to yes.
3. After that call returns, read the incoming movement, its own account ID and its movement ID. Call O3 once with these IDs and permission set to yes. Neither return value selects another movement. A missing link stops at its use. An exception stops the sequence there.
4. After both returns, set this execution's reversed flag to true and return its ID. There is no explicit execution save here. No iteration over sibling executions, amount or date comparison, reassignment of details, or removal from the list occurs in these steps. O7 can change movement links during either call.
5. Until step 4 the execution remains live in the working state, including while the first account has been flushed and the second is being processed. An escaping runtime failure rolls back the command transaction under R2. O8 governs approval and completion.

### O3 Undo a savings movement
Read posting settings and financial year start. With permission yes load the full account directly, otherwise load it with the office check. Collect previous movement and reversed IDs. Look up the movement by both IDs, refusing absence. Apply the business date limit, then the interest cutoff. With permission no refuse a transfer link on either side or a client funding link. Check that this account type allows changes. Read the business date and rounding settings, then require active status.

Run O4, then O5 for a withdrawal. Check the client and group if present for inactive status. Run O6. If held funds are positive load unreversed holds in creation order. Replay balances from zero in movement order, adding live credits and subtracting live debits, adjusting the required minimum for holds. Apply the movement's balance checks, overdraft and forced movement exceptions and the final overdraft limit. A violation stops with a validation or insufficient balance error. The later activation step reactivates the account only if it is closed then and has a nonzero balance. An account already closed at the active status check cannot reach this step. Save and flush the account, run O7, then return the account ID with owner and office identifiers. Later failures leave the earlier changes pending until rollback. This call does not set an execution flag.

### O4 Mark the account movement
Walk the account's full list by movement ID. Refuse no match, an already reversed match, an office transfer initiation, approval, rejection or withdrawal, or activity earlier than the client's office joining date. Set the matched movement's reversed flag. For a non-accrual, walk the sorted account movements and mark accruals on or after its date reversed. For a charge or waiver, undo the linked charge effects. With no accruals or charges these steps mark just the ID match, including when other ordinary movements have its date. No separate counter-entry is created here.

### O5 Undo associated fees
For a withdrawal without a reference, read the next numeric movement ID on this account and run O4 only for a live withdrawal fee. Otherwise read all movements sharing the reference and run O4 for each on this account that is a live withdrawal fee or overdraft fee charge. No qualifying fee ends this step without another change. A refusal propagates to the caller.

### O6 Rework balances and interest
For an eligible movement such as a deposit or withdrawal with a later live interest or overdraft interest posting, request posting through the business date. Otherwise request calculation through that date. Fixed deposits can cap calculation at maturity, and recurring deposits can cap both posting and calculation at maturity. Undo uses the full history and disables separate reversal entries. Posting can reverse and replace changed interest and withholding entries. Calculation updates daily balances and the account summary.

In sorted order clear balance fields for reversed movements and reversal entries. For the others compute running balance and overdraft share. Set the share directly when interest calculation is off, the movement is new or its previous share is zero. Otherwise, for a changed share on a non-accrual, copy the movement and any charge allocations, reverse the original, optionally add a reversal entry when the caller enables it, record the old and new pair and add the copy with recalculated balances. Re-sort after additions and reset end-of-day balances. This pass includes other live movements on the account. It does not select executions.

### O7 Journal and carry links forward
Read the account's replacement pairs. With none, the transfer ID set is empty and the link update returns without writing. Otherwise index pairs by old ID. Read live executions touching these IDs, follow each matching side's chain and collect all IDs along it. Build the accounting changes using previous IDs, previous reversed IDs and the collected IDs. Submit the journal entries. Then query live executions again for the old IDs. For each, independently replace a matching outgoing and a matching incoming link by the last movement in its chain. Save the resulting execution list together. Repeated IDs in one chain raise an error. A journal failure stops before the second query. In O2 the selected execution is still live during this work.

### O8 Finish or defer the command
After the handler returns, evaluate approval settings. An approved attempt or checker superuser can mark the command checked. When approval is required and absent, a sanitized request is refused, otherwise mark awaiting approval and raise the rollback signal. Outside an enclosing batch the processor saves the pending result separately. The savings and transfer changes roll back. For ordinary success update and save the result and commit with the surrounding transaction. An enclosing batch controls its own final commit. Processing can retry an exception or recover a processed result under T5.

### O9 Approve pending undo
A checker supplies the command ID or O1 finds it. Load the pending record, validate state and checker eligibility, rebuild the command with its original target and execute it as approved. O2 reads the execution anew. Refusal before execution changes no movement.

### O10 Reject pending undo
A checker selects a pending command, passes approval validation and records rejection. This does not run O2.

### O11 Delete pending undo
After pending-command validation, delete the command by ID. No execution or movement is deleted.

### O12 Create a one-time savings transfer
A create request goes through command processing. Validate input and read date, time, amount, types and payment information. Lock the two account IDs under T2, load each in user scope and compare currencies. Run O13 then O14. Resolve the supplied offices and clients, create details, construct a live execution linking the two returned movements and append it. Save and flush details. Require exactly one execution with a generated ID. Return details ID as resource, execution ID as subresource and the source savings ID. Missing records, access, currency, movement, count or persistence failures stop the command and its transaction rolls back.

### O13 Make the withdrawal
For a regular withdrawal check that withdrawals are allowed. Snapshot previous IDs, generate a reference and withdraw the requested amount with the supplied date, fee and force choices. Recalculate interest or repost, load applicable holds and validate balances. Flush the withdrawal for its ID, save any partial history updates and the account, then run O7 with the caller's transfer choice. Return the withdrawal. A refusal or failed write stops before the caller proceeds to the deposit.

### O14 Make the deposit
Check regular deposit eligibility, snapshot IDs, add the dated deposit and recalculate interest or repost. Flush the deposit for its ID, save any partial history updates and flush the account. Run O7 and return the deposit. Failure stops before creation of the execution. O13 and O14 also serve independent savings requests, where they do not create a transfer.

### O15 Create a standing instruction
A standing instruction request supplies the parties, account types, terms and dates. Assemble details, round a supplied savings amount in source currency, create and validate the instruction, attach it and flush details. Return the instruction ID and source client ID. Invalid dependencies or storage conflicts stop creation.

### O16 Edit a standing instruction
Read by instruction ID, reject absence, apply supplied changes and validate the merged terms. Return the changes on success. A validation failure rolls back the edit. Existing executions are not traversed for reversal.

### O17 Delete a standing instruction
Read by ID or refuse absence. Set deleted status and append the deletion marker and ID to the name. Return the status change. The instruction and details remain stored.

### O18 Select scheduled runs
The worker pages through active instructions in its source account range, valid from the start date inclusive to the end date exclusive, with no run recorded for this business date. Check periodic recurrence, clamping a monthly or annual day to month end. Loan dues have a separate calculation. Skip non-due or nonpositive or missing amounts. For partial savings transfers read the source and reduce the amount if a positive smaller amount fits after fees. If nothing fits attempt the full amount. Send the amount, accounts, type, date and description to O19 with the instruction ID and full or partial result status.

### O19 Claim and execute a run
Set last run date by instruction ID only where absent or different. Zero affected rows returns without transferring. Otherwise call O20 and flush a history entry against the instruction with amount and status. The execution service discards O20's return value. Failure rolls back the claim and transfer with the chunk. O21 handles skipped items.

### O20 Transfer between savings accounts for another service
Lock both IDs under T2, use supplied accounts or load by ID and compare currencies. For an interest transfer with both period-end and next-day settings enabled advance the movement date one day. Run O13 and O14. Derive fresh details from the accounts and transfer type, append a new execution using the request's date and returned movements, flush and return the details ID. The scheduled request includes the instruction name in the description. This assembly creates fresh details even for that request and assigns no standing instruction to them. A failed step stops the transfer within the caller's transaction.

### O21 Recover a scheduled chunk
The worker configures skips for exceptions other than page read and specified database resource or transaction creation failures. A rolled-back chunk can be replayed with fresh claims. On a skipped processing or writing item record failure against the instruction in a new transaction after completion, or immediately without synchronization. A failure to save that history is logged. Non-skippable failures stop the step.

### O22 List transfers
With read permission, validate search terms, optionally filter by details ID, apply requested ordering and paging and return executions including reversed ones. The external ID is validated but supplies no filter in this query. No write occurs.

### O23 Read a transfer
With read permission, fetch the joined execution by public ID. Return its ID, reversal status, date, amount, parties, accounts and payment information or report absence. No write occurs.

### O24 Read instruction transactions
When transactions or all associations are requested, load the instruction and attach a page of executions joined by common details. History and description do not supply matches.

### O25 Read instruction history
A history request filters the history view by supplied transfer type, client, account and date criteria. A savings account filter matches the sending account. A loan account filter matches either side. It reads run outcomes independently of the execution reversal step.

### O26 Undo through ordinary savings
The savings undo handler passes permission no to O3. A linked movement is refused before O4, including a link on an already reversed execution. For an unlinked movement O3 can still reach other movements through O6 and O7.

### O27 Adjust through savings
Read the movement by both IDs. Require a live deposit or withdrawal without transfer or client funding links. Validate request, user scope, account status and modification rights. Undo the old movement and associated fees, refresh totals, post the replacement deposit or withdrawal and obtain its ID. Recalculate or repost, validate holds and balances, flush and journal through O7. Return the new ID. Failures stop at the relevant step and roll back within the command.

### O28 Reverse one savings movement with a counter-entry
The reversal command passes permission no. Load the account in user scope with the configured history range, read the movement by both IDs and refuse absence, transfer or client funding, disallowed changes, inactive account or inactive owner. For a single reversal construct a counter-entry, copy charge associations and apply the O4 checks and changes directly to the supplied movement. Recalculate, save the account, flush counter-entries, journal through O7 and return the reversal ID. A refusal ends the command.

### O29 Reverse a reference group
With bulk selected, do O28's initial checks on the named movement. Load the reference group and check each member for client funding when permission is no. The additional loop does not repeat the transfer lookup. Process the returned movements against the loaded account in turn as in O28. The last counter-entry supplies the result. Failure during the loop stops later work and rolls back within the command.

### O30 Undo client charge funding
The funding service checks savings undo permission, finds the account through the funding movement and checks office scope. Its lock step also locks that account. Its undo step calls O3 with permission yes. No execution ID is supplied. A missing movement or refused permission stops this path.

### O31 Undo a savings-to-loan execution
After O2's initial selection and access checks, call O3 for the outgoing movement with permission yes. Request a zero-amount adjustment of the linked loan movement using its date and external ID and a new reversal identifier. Then mark the execution reversed and return its ID. Failure stops subsequent steps.

### O32 Undo a loan-to-savings execution
After selection refuse a loan disbursement. Otherwise call O3 for the incoming savings movement with permission yes, adjust the outgoing loan movement to zero and mark the execution reversed. Return its ID. Failure propagates as in O31. For a pair of loans the public undo branches perform neither adjustment nor flag change and return the ID.

### O33 Reverse transfers from a loan
The service accepts an account number and type. For a loan read live executions from that loan and run O37. Other types and no matches do nothing. I found no invoking production path for this particular selector.

### O34 Reverse all transfers of a loan
Loan disbursement undo supplies the loan ID. Read live executions on either side in descending ID order and run O37. No match or a non-loan type makes no change.

### O35 Reverse by incoming loan movements
Disbursement processing partitions reversed loan movement IDs by the configured query limit. Collect live executions with matching incoming loan links, then run O37 if any.

### O36 Reverse by outgoing loan movements
The subsequent request partitions the IDs again, collects live outgoing loan matches and runs O37 if any. Neither selector searches by savings movement.

### O37 Process a loan reversal list
For each execution reverse any outgoing then incoming loan movement. For each savings link present, outgoing then incoming, call O3 with the details account ID, linked movement ID and permission yes. Mark and explicitly save the execution. Exceptions stop the list in the calling transaction.

### O38 Replace an incoming loan link
Given an old loan movement ID and a new movement, read the live incoming match. If found set its incoming loan link and save it. No savings link is assigned here.

### O39 Calculate savings interest on request
Load the scoped account using the configured history range, snapshot IDs, calculate interest including O6, save partial movements when applicable, flush the account and run O7. Return account identifiers. A failed lookup or calculation ends the request.

### O40 Post savings interest on request
Load the scoped account and validate any supplied posting date. For applicable positive savings or overdraft rates, recompute postings, save new or partial movements, flush the account and run O7. The rate condition can skip posting. A failed validation stops before posting.

### O41 Post savings interest in scheduled batches
The job divides account data among workers. Calculate postings for each. Calculation errors prevent that worker's batch write and are reported. Keep accounts with new postings or newly reversed interest. Update summaries by account ID and expected version, increasing the version. Exclude zero-row results from subsequent writes. Insert new movements and update existing ones by ID including reversed, amount and balance fields. Write tax and journal data. The batch writer does not call O7's transfer link updater. Batch errors are reported as job failures.

### O42 Transfer interest to savings
The job reads interest transfer requests and calls the transfer service for each, using O20 for savings pairs. Collect validation and insufficient balance errors and report them at the end. An empty list finishes without transfers.

### O43 Fund a fixed deposit
On activation add activation charges to the opening balance. For a positive sum, fund it on the activation date through O20 from the linked savings account or by direct deposit if there is no link. A failed transfer interrupts activation.

### O44 Fund a recurring deposit
On activation use the linked savings account for O20 with the opening amount and date, or use the recurring deposit path directly when no link exists. Failure interrupts activation.

### O45 Close a fixed deposit
For transfer-to-savings closure pass the closing balance, closing date and savings destination to O20. Other closure choices bypass this transfer. Failure interrupts closure.

### O46 Close a matured fixed deposit
The maturity closure branch independently sends the account balance on the closing date through O20 when transfer is selected. A failed transfer stops that branch.

### O47 Close a recurring deposit
For the transfer choice send the calculated transaction amount through O20 on the closing date. Failure stops the closure branch.

### O48 Close a fixed deposit early
For the savings transfer choice send the account balance through O20 at early closure. Failure stops that branch.

### O49 Close a recurring deposit early
The early recurring closure uses its own balance and closing date for O20 when transfer is selected. Failure stops that branch.

### O50 Undo a fixed deposit movement
The deposit service checks the movement and, without transfer permission, refuses a transfer link. On the allowed path require an active or matured account, run O4, recompute interest and validate balances, update maturity, flush and journal. This route does not mark an execution.

### O51 Adjust a fixed deposit movement
The adjustment path refuses a transfer link before undoing the old deposit movement. The eligible adjustment uses O4 before posting the changed amount.

### O52 Undo a recurring deposit movement
The recurring service checks the movement and refuses a linked transfer when permission is absent. For an eligible active account run O4, recalculate, validate balances and update maturity. For a deposit refresh installments. No execution is marked here.

### O53 Adjust a recurring deposit movement
Check the recurring movement for transfer involvement before O4. A match stops adjustment. An eligible adjustment undoes the old movement before posting the replacement.

### O54 Delete a savings application
Load the account, check owner activity and require submitted and pending approval status. An active account stops here. Delete notes and then the account with its dependent records.

### O55 Delete a deposit application
The deposit application path also requires pending status. Load related notes, delete them in bulk and delete the account. A status refusal precedes deletion.

### O56 Save or remove related records
Saving details carries attached executions and the optional instruction with them. Their removal from the relationship triggers orphan removal. Saving an account carries its movements, with cascade and orphan removal on the inverse collection. The movement owns the account reference. Movement links from an execution are references without that cascade. I found no direct removal of an execution from the details list in the paths above. O2 changes a managed flag, O7 saves a list and O37 saves each execution.

### O57 Read interest transfer movements
For an account the read service selects outgoing movement IDs on live interest transfers. The cutoff variant adds a lower bound on execution date. These reads change no records.

### O58 Total transfers
Given account ID, type and date, sum live amounts on that day using the sending loan or savings account according to type. This query does not select an undo target.

## Identification

### I1 Execution
O2 and O23 use one generated execution ID, zero or one stored record. O23 also joins currency and related data. O22 can return zero to many, optionally sharing details. The creation response in O12 exposes two independent numbers. O2 always treats the supplied number as an execution ID.

### I2 Details and instructions
Each stored details ID identifies at most one details record. Each instruction ID identifies at most one instruction. O24 takes every matching execution on the instruction's details subject to paging. O18 reads by source range, then ascending priority and ID after the last pair. O19 updates zero or one by ID and date condition. O25 can return many history entries for one instruction.

### I3 Accounts and parties
Account, office and client IDs each select zero or one within their kind. A missing required record stops assembly. O2 obtains office hierarchies through details accounts. O3 with permission yes uses the individual movement's account. O37 instead takes the account from details. Scope means the resource hierarchy starts with the authenticated user's office hierarchy.

### I4 Savings movements
The account and movement ID query returns zero or one. O4 scans to the end and retains the last equal ID, with absence an error. The comparison uses the stored ID's equality operation. O30 reads by movement ID alone. For balances sort by transaction date, creation date with null last and then ID when both IDs exist. That sorting does not determine the O2 pair.

### I5 References, holds and involvement
A reference lookup returns zero to many movements. O5 filters those by account, live status and fee type. Its fallback ID plus one and account selects at most one. O29 takes the returned group. The transfer involvement count covers either savings link, including reversed executions, and any positive count suffices. Client funding uses existence. Holds are all live matches on the account ordered by creation.

### I6 Replacement and loan matches
O7 takes all live executions with either savings ID among the old IDs. For duplicate old IDs the last pair entered wins. A side without a pair yields no chain. Each chain follows ID to ID until no successor, stopping with an error on a repeated ID. O33–O36 take all matching live loan links. O38 expects a single live incoming match or none and specifies no tie breaker.

### I7 Processing records
Command ID identifies zero or one. Pending undo matches action, resource kind, target, subtarget, request text and pending status, taking the highest ID. Duplicate processing lookup expects one or none by action, resource kind and key. Execution ID is not a separate predicate there.

## Together

### T1 Command work
O1–O11, O12–O14, O26–O32 and O37 can reach common accounts through separate requests. Within one transfer undo O2 calls O3–O7 synchronously in order inside the handler transaction. A flush sends changes to storage but does not end that transaction. Approval and retry are separate attempts. O10 and O11 work on the processing record. The transfer undo service itself declares no transaction around a direct call.

### T2 Ordered account locks
O12 and O20, including O19 and O42–O49 through O20, request write locks for distinct non-null account IDs in ascending order. They read versions separately and abort on disagreement. A competing lock request on an overlapping row waits or gets a storage error under R3. After acquisition it performs the version comparison. O13 and O14 participate in the caller's work. Their independent callers do not acquire the pair through these steps.

### T3 Instruction work
O15–O21 share instruction data. O18 reads before the O19 conditional write and can load a partial transfer source before O20 locks it. O16 and O17 load by ID without a claim. The claim tests ID and last date only. Two workers can select the same candidate. After a committed claim for the same date a later matching update affects zero rows. After rollback a replay can claim again. O21's failure record has its own transaction.

### T4 Reads without paired locks
O2 loads an execution and both office relationships without a write lock. O3 uses the full account read without a requested write lock. O22–O25 and O57–O58 are ordinary reads. O7, O33–O38 and O56 have no separate execution version or explicit execution lock in the paths read. Two undos, or undo and creation, can overlap before their writes. An account version check applies to versioned account updates. The code does not specify the winner of overlapping transactions.

### T5 Repeat undo
After a committed reversal a fresh O2 read refuses the reversed execution. Within O4 an already reversed movement is independently refused. Two attempts that read before the first commit can both pass the initial flag test. With the same command key the processor handles an already processed result, rejects a fresh repeat of a recorded error, and normally stops an in-progress duplicate. Its retry path can reuse the command ID and previous failure. O9 reruns the command after a pending attempt rolled back. Call counts in O2 are per attempt.

### T6 Indirect movement writes
O3, O13, O14, O26–O32, O37, O39 and O40 can reach O6 and O7 through account changes. O7 queries before and after journaling without reserving its first match set. O28 and O29 can take a single account write lock when partial history is enabled. O30 has a separate account lock operation. O50–O55 work through the account, including the cascades of O56. None of these account operations reserves a pair of execution IDs.

### T7 Scheduled writes
O41 calculates on previously read data and checks the account version at summary update. A zero count drops that account's movement writes. Subsequent movement updates match by movement ID alone. This job can calculate while O2 or O20 is running.

## Relied on

### R1 Storage identity and references
AbstractPersistableCustom and the tenant initial schema specify database-generated identity and primary keys. The schema requires execution details and permits nullable movement references with restrictive foreign keys. The object mapping allows a nullable details link. O2, O4, O7, O12–O20 and I1–I6 use these identities across the configured database types. The definitions give no chronology across IDs or exclusivity of a movement across executions. The links alone do not compare a movement's account to the details account.

### R2 Transaction and persistence runtime
CommandSourceService and UndoAccountTransferCommandHandler request Spring transactions. The entity mappings supply managed changes, cascading and orphan removal. O2 relies on the persistence context writing its changed flag at flush or commit. O3's flush and O7's saves participate in that work. O8, O19 and O21 distinguish enclosing work from separate records. Standard joined transaction and runtime-exception rollback behavior is assumed for proxied calls across database configurations. I found no bundled runtime contract for direct unproxied calls, independent external effects or failures during commit.

### R3 Locks and versions
SavingsAccountRepository, SavingsAccountRepositoryWrapper and SavingsAccount request ordered pessimistic writes and version checks. The provider properties default to PostgreSQL and read committed with overrides. The wrapper discusses MySQL and MariaDB at repeatable read, where a locking read and an earlier snapshot can differ, including the MariaDB snapshot isolation setting. T2 compares the separate read with locked versions for all configurations. At read committed the wrapper expects fresh statement reads. Actual waits, abort selection and visibility depend on the engine and connection settings. No such ordered lock is requested by O2. O41 implements its own conditional update.

### R4 Caller, operator and business date
SpringSecurityPlatformSecurityContext supplies the authenticated office prefix. The undo handler supplies the target and O2 supplies the permission choice. O3 trusts that choice for both office scope and link checks. The date utilities read the action's business date by type and require an initialized value. With backdating disabled by policy, dates before business date less positive tolerance are refused, using zero for missing or nonpositive tolerance. With the policy off that restriction is skipped. With the cutoff enabled and a last posting present, O3 also refuses dates earlier than that posting less any enabled relaxation. The caller's current identity, actual settings and business date are not established by the execution record.

### R5 Batch and request processing
ExecuteStandingInstructionsWorkerConfig and StandingInstructionItemListener rely on Spring Batch chunk rollback, replay and completion callbacks for O18–O21. The claim depends on database conditional update counts. SynchronousCommandProcessingService uses configured retry handling and saved command status for O1, O8 and T5. Neither mechanism counts movement calls across separate attempts or unrelated keys. I found no deployment-specific promise of retry frequency or exclusive scheduling.

## Where read

Each source name below resolves to one absolute path in the source list.

- H1 `AccountTransferDetails.java:38-165`
- H2 `AccountTransferStandingInstruction.java:38-139`, `StandingInstructionHistory.java:42-107`
- H3 `AccountTransferTransaction.java:40-118,181-241`
- H4 `SavingsAccountTransaction.java:65-140,425-475,605-673`
- H5 `SavingsAccount.java:138-345,463-468,1755-1756,1847-1855,2584-2591`
- H6 `CommandWrapperBuilder.java:3931-3937`, `CommandSourceService.java:165-229`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:888-921`
- H7 `DateUtils.java:240-242`, `SavingsAccountTransactionDataValidator.java:92-108`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:891-947`, `AccountTransfersWritePlatformServiceImpl.java:427-432`
- O1 `AccountTransfersApiResource.java:53-57,163-176`, `CommandWrapperBuilder.java:3931-3937`, `PortfolioCommandSourceWritePlatformServiceImpl.java:61-95,154-189`, `SynchronousCommandProcessingService.java:123-179`
- O2 `UndoAccountTransferCommandHandler.java:30-43`, `AccountTransfersWritePlatformServiceImpl.java:539-615`, `AccountTransferTransaction.java:223-225`, `SpringSecurityPlatformSecurityContext.java:133-142`
- O3 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:887-964,1114-1128,1830-1835`, `SavingsAccount.java:1373-1428,2612-2616,3087-3093`, `SavingsAccountTransactionDataValidator.java:92-108`, `BackdatedTransactionValidationService.java:40-51`
- O4 `SavingsAccount.java:2178-2207,2584-2597,3644-3658`, `SavingsAccountTransaction.java:473-475,669-671,869-871`
- O5 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:931-935,1081-1101`
- O6 `SavingsAccount.java:732-846,1214-1234`, `SavingsAccountTransaction.java:617-621`, `SavingsAccountInterestCalculationServiceImpl.java:49-76`, `SavingsAccountPostInterestServiceImpl.java:45-179`
- O7 `SavingsAccountDomainServiceJpa.java:298-317`, `SavingsAccountTransfersServiceImpl.java:42-132`, `AccountTransferRepository.java:46-47`, `AccountTransferTransaction.java:231-237`
- O8 `CommandSourceService.java:203-230`, `SynchronousCommandProcessingService.java:168-211,282-301`
- O9 `PortfolioCommandSourceWritePlatformServiceImpl.java:98-120,133-151`
- O10 `PortfolioCommandSourceWritePlatformServiceImpl.java:192-204`
- O11 `PortfolioCommandSourceWritePlatformServiceImpl.java:121-131`
- O12 `AccountTransfersApiResource.java:86-96`, `AccountTransfersWritePlatformServiceImpl.java:105-164,226-249`, `AccountTransferAssembler.java:49-65`, `AccountTransferDetailAssembler.java:101-122`
- O13 `SavingsAccountDomainServiceJpa.java:93-175`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:439-571`
- O14 `SavingsAccountDomainServiceJpa.java:176-257`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:365-438`
- O15 `StandingInstructionApiResource.java:114-125`, `StandingInstructionCreateCommandHandler.java:35-50`, `StandingInstructionWriteServiceImpl.java:92-123`
- O16 `StandingInstructionApiResource.java:140-154`, `StandingInstructionWriteServiceImpl.java:125-135,148-236`
- O17 `StandingInstructionApiResource.java:155-163`, `StandingInstructionWriteServiceImpl.java:136-146`, `AccountTransferStandingInstruction.java:137-140`
- O18 `StandingInstructionItemReader.java:63-93`, `StandingInstructionReadServiceImpl.java:344-386`, `StandingInstructionItemProcessor.java:54-106`, `StandingInstructionItemWriter.java:63-115`
- O19 `StandingInstructionExecutionServiceImpl.java:39-65`, `StandingInstructionHistory.java:77-85`
- O20 `AccountTransfersWritePlatformServiceImpl.java:330-336,401-446`, `AccountTransferAssembler.java:120-132`, `AccountTransferDetailAssembler.java:183-192`, `AccountTransferDetails.java:83-89`
- O21 `ExecuteStandingInstructionsWorkerConfig.java:69-85`, `StandingInstructionSkipPolicy.java:50-61`, `StandingInstructionItemListener.java:65-99`, `StandingInstructionExecutionServiceImpl.java:67-71`
- O22 `AccountTransfersApiResource.java:99-118`, `AccountTransfersReadPlatformServiceImpl.java:198-228`, `AccountTransfersMapper.java:46-86,95-175`
- O23 `AccountTransfersApiResource.java:120-130`, `AccountTransfersReadPlatformServiceImpl.java:230-240`, `AccountTransfersMapper.java:95-175`
- O24 `StandingInstructionApiResource.java:211-236`, `AccountTransfersReadPlatformServiceImpl.java:270-300`
- O25 `StandingInstructionHistoryReadServiceImpl.java:68-111`, `StandingInstructionHistory.java:77-107`
- O26 `UndoTransactionSavingsAccountCommandHandler.java:33-42`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:888-929`, `AccountTransfersReadPlatformServiceImpl.java:256-267`
- O27 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:966-1079`
- O28 `ReverseTransactionSavingsAccountCommandHandler.java:34-45`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:826-885`, `SavingsAccountDomainServiceJpa.java:319-377`, `SavingsAccount.java:2240-2258`
- O29 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:859-884`, `SavingsAccountDomainServiceJpa.java:336-377`
- O30 `ClientChargeSavingsFundingServiceImpl.java:75-94`
- O31 `AccountTransfersWritePlatformServiceImpl.java:570-580`
- O32 `AccountTransfersWritePlatformServiceImpl.java:581-602`
- O33 `AccountTransfersWritePlatformServiceImpl.java:253-264`, `AccountTransferRepository.java:31-32`
- O34 `LoanDisbursementWritePlatformServiceImpl.java:793`, `AccountTransfersWritePlatformServiceImpl.java:296-305`, `AccountTransferRepository.java:34-35`
- O35 `LoanDisbursementWritePlatformServiceImpl.java:1087-1090`, `AccountTransfersWritePlatformServiceImpl.java:281-294`, `AccountTransferRepository.java:40-41`
- O36 `LoanDisbursementWritePlatformServiceImpl.java:1087-1090`, `AccountTransfersWritePlatformServiceImpl.java:266-279`, `AccountTransferRepository.java:43-44`
- O37 `AccountTransfersWritePlatformServiceImpl.java:307-327`
- O38 `LoanAccountTransfersServiceImpl.java:37-43`, `AccountTransferRepository.java:37-38`
- O39 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:596-636`
- O40 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:639-749`
- O41 `PostInterestForSavingTasklet.java:66-134`, `SavingsSchedularInterestPoster.java:84-115,248-255,339-453,489-508`
- O42 `TransferInterestToSavingsTasklet.java:45-66`
- O43 `FixedDepositAccountWritePlatformService.java:93-136`
- O44 `RecurringDepositAccountWritePlatformService.java:106-147`
- O45 `DepositAccountDomainServiceJpa.java:176-240`
- O46 `DepositAccountDomainServiceJpa.java:256-321`
- O47 `DepositAccountDomainServiceJpa.java:341-409`
- O48 `DepositAccountDomainServiceJpa.java:461-499`
- O49 `DepositAccountDomainServiceJpa.java:518-557`
- O50 `FixedDepositAccountWritePlatformService.java:211-276`
- O51 `FixedDepositAccountWritePlatformService.java:277-332`
- O52 `RecurringDepositAccountWritePlatformService.java:270-346`
- O53 `RecurringDepositAccountWritePlatformService.java:347-402`
- O54 `SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java:386-406`
- O55 `DepositApplicationProcessWritePlatformServiceJpaRepositoryImpl.java:580-603`
- O56 `AccountTransferDetails.java:77-81,132-138`, `AccountTransferTransaction.java:45-67`, `SavingsAccount.java:308-322`, `SavingsAccountRepositoryWrapper.java:197-206`
- O57 `AccountTransfersReadPlatformServiceImpl.java:242-254`
- O58 `AccountTransfersReadPlatformServiceImpl.java:413-426`
- I1 `AccountTransfersMapper.java:46-86`, `AccountTransfersReadPlatformServiceImpl.java:198-240`, `AccountTransfersWritePlatformServiceImpl.java:226-249,540-547`
- I2 `AccountTransferDetails.java:77-81`, `StandingInstructionReadServiceImpl.java:344-386`, `StandingInstructionExecutionServiceImpl.java:39-58`, `AccountTransfersReadPlatformServiceImpl.java:270-276`
- I3 `AccountTransferDetailAssembler.java:101-121`, `SavingsAccount.java:1847-1855`, `SpringSecurityPlatformSecurityContext.java:133-142`, `AccountTransfersWritePlatformServiceImpl.java:315-323,564-569,604-611`
- I4 `SavingsAccountTransactionRepository.java:37-39`, `SavingsAccount.java:732-739,2178-2193`, `SavingsAccountTransaction.java:869-871`, `SavingsAccountTransactionComparator.java:26-44`
- I5 `SavingsAccountTransactionRepository.java:37-39,57`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:859-875,910-916,948-953,1086-1101`, `AccountTransfersReadPlatformServiceImpl.java:256-267`
- I6 `AccountTransferRepository.java:28-47`, `SavingsAccountTransfersServiceImpl.java:68-132`
- I7 `PortfolioCommandSourceWritePlatformServiceImpl.java:133-151,173-189`, `CommandSourceService.java:165-167`
- T1 `CommandSourceService.java:203-230`, `UndoAccountTransferCommandHandler.java:30-43`, `AccountTransfersWritePlatformServiceImpl.java:539-602`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:888-964`
- T2 `SavingsAccountRepositoryWrapper.java:74-103`, `SavingsAccountRepository.java:43-58`, `AccountTransfersWritePlatformServiceImpl.java:138-148,403-418`
- T3 `StandingInstructionItemWriter.java:63-86`, `StandingInstructionExecutionServiceImpl.java:39-71`, `StandingInstructionWriteServiceImpl.java:125-146`, `StandingInstructionItemListener.java:74-99`
- T4 `AccountTransferRepository.java:28-47`, `SavingsAccountRepositoryWrapper.java:64-70,105-125`, `SavingsAccount.java:140-142`, `AccountTransfersWritePlatformServiceImpl.java:540-569`
- T5 `SynchronousCommandProcessingService.java:92-166,282-301,345-374`, `AccountTransfersWritePlatformServiceImpl.java:546-552`, `SavingsAccount.java:2190-2192`
- T6 `SavingsAccountAssembler.java:339-381`, `SavingsAccountRepositoryWrapper.java:105-125`, `SavingsAccountDomainServiceJpa.java:298-317`, `ClientChargeSavingsFundingServiceImpl.java:75-88`
- T7 `SavingsSchedularInterestPoster.java:339-438,496-508`
- R1 `AbstractPersistableCustom.java:55-58`, `AbstractAuditableWithUTCDateTimeCustom.java:50-52`, `AccountTransferTransaction.java:40-67`, `0001_initial_schema.xml:525-545,7915-7934`
- R2 `CommandSourceService.java:203-230`, `UndoAccountTransferCommandHandler.java:30-43`, `StandingInstructionExecutionServiceImpl.java:49-71`, `AccountTransferDetails.java:77-81`
- R3 `SavingsAccountRepository.java:43-58`, `SavingsAccountRepositoryWrapper.java:74-103`, `SavingsAccount.java:140-142`, `application.properties:526-540`
- R4 `SpringSecurityPlatformSecurityContext.java:133-142`, `DateUtils.java:240-242`, `ThreadLocalContextUtil.java:90-104`, `BackdatedTransactionValidationService.java:40-51`, `SavingsAccountTransactionDataValidator.java:92-108`
- R5 `ExecuteStandingInstructionsWorkerConfig.java:69-85`, `StandingInstructionItemListener.java:74-99`, `SynchronousCommandProcessingService.java:92-111,345-374`

### Source paths

- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/infrastructure/core/domain/AbstractAuditableWithUTCDateTimeCustom.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/infrastructure/core/domain/AbstractPersistableCustom.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/domain/AccountTransferAssembler.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/domain/AccountTransferDetailAssembler.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/domain/AccountTransferDetails.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/domain/AccountTransferRepository.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/domain/AccountTransferStandingInstruction.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/domain/AccountTransferTransaction.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/api/AccountTransfersApiResource.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/mapper/AccountTransfersMapper.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersReadPlatformServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/infrastructure/configuration/service/BackdatedTransactionValidationService.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/ClientChargeSavingsFundingServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/CommandSourceService.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/CommandWrapperBuilder.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/infrastructure/core/service/DateUtils.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositApplicationProcessWritePlatformServiceJpaRepositoryImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/jobs/executestandinginstructions/ExecuteStandingInstructionsWorkerConfig.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/FixedDepositAccountWritePlatformService.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/LoanAccountTransfersServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanDisbursementWritePlatformServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/PortfolioCommandSourceWritePlatformServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/jobs/postinterestforsavings/PostInterestForSavingTasklet.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/RecurringDepositAccountWritePlatformService.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/handler/ReverseTransactionSavingsAccountCommandHandler.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountAssembler.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountInterestCalculationServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountPostInterestServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepository.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepositoryWrapper.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountTransaction.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountTransactionComparator.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/data/SavingsAccountTransactionDataValidator.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountTransactionRepository.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/SavingsAccountTransfersServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-security/src/main/java/org/apache/fineract/infrastructure/security/service/SpringSecurityPlatformSecurityContext.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/api/StandingInstructionApiResource.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/handler/StandingInstructionCreateCommandHandler.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/StandingInstructionExecutionServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/domain/StandingInstructionHistory.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/StandingInstructionHistoryReadServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/jobs/executestandinginstructions/StandingInstructionItemListener.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/jobs/executestandinginstructions/StandingInstructionItemProcessor.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/jobs/executestandinginstructions/StandingInstructionItemReader.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/jobs/executestandinginstructions/StandingInstructionItemWriter.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/StandingInstructionReadServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/jobs/executestandinginstructions/StandingInstructionSkipPolicy.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/StandingInstructionWriteServiceImpl.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/infrastructure/core/service/ThreadLocalContextUtil.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/jobs/transferinteresttosavings/TransferInterestToSavingsTasklet.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/handler/UndoAccountTransferCommandHandler.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/handler/UndoTransactionSavingsAccountCommandHandler.java`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/resources/application.properties`
- `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/resources/db/changelog/tenant/parts/0001_initial_schema.xml`

### Limits of the reading

I found no production caller for O33 or for the separate ID-based undo over the partial movement list in SavingsAccount.java:2209-2238. I did not establish how an existing database acquired multiple executions under one instruction's details. The scheduled creation code I followed constructs new details.

I did not follow every loan adjustment, deposit product calculation, charge rule, posting formula, journal writer, owner or office change, report, import, maintenance routine or event consumer beyond its interaction with the transfer and savings paths described here. I did not trace every independent caller of generic account saves or every schema migration. I did not establish external writers, deployment overrides, runtime transaction boundaries outside these callers, or the final ordering of concurrent requests from the snapshot. I used no running database, external documentation, history or other accounts.
