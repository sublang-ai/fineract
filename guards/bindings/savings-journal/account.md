<!-- SPDX-License-Identifier: Apache-2.0 -->

## Held

### H1 Savings account and deposit terms

Each account has a numeric ID, version, product, deposit kind, currency and precision, office, client or group, status, activation and closure details, blocks, lock-in and holds. Its totals include balance, interest earned and posted, overdraft interest, withdrawals, taxes, fees and calculation and posting dates. A fixed deposit also carries principal, term, maturity date and amount, rate chart, early withdrawal penalty basis and closure instruction. A transfer can name a second account.

### H2 Savings movement

Each saved movement has its own numeric ID. An unsaved one can have none. It carries account, office, kind, date, optional time, amount, running and cumulative balances, balance dates and days, overdraft portion, optional payment channel, tax and charge details, reference and external ID. A reversed original and a separate reversal movement have distinct flags. Manual posting, forced withdrawal and transfer links are separate facts. Several movements can share a date or reference.

### H3 Working history

An operation uses the full account history or a list loaded from a cutoff, with an opening balance. Two sets hold all IDs seen and those already reversed. These are copies of numbers, not copies of amounts or journal rows. Replacements link an old movement to a copy. Each job worker holds account copies, their versions, selected ledger numbers, movement lists, accumulated ID sets and a list of results.

### H4 Posting instructions

Product accounting can be cash, accrual or neither. Ledger roles include savings control, savings reference, interest expense, overdraft control, interest income, payable and receivable. A payment channel can select a different reference account. Transfers also use an organization liability account. The branch has dated accounting closures. Interest depends on business date, rates, overdraft permission, calculation and compounding periods, year basis and starting month, posting dates, rounding, cutoff settings and tax instructions.

### H5 Journal row

A separate row ID distinguishes even equal entries. Rows carry ledger account, office, currency, debit or credit, amount, entry and transaction dates, transaction label, savings movement ID, entity kind and ID, manual and reversed flags, optional reversal link, payment, reference, description, audit and running balance fields. The savings label is S followed by the decimal movement ID. Several rows share it. There is no separate posting set record in these writers.

### H6 Request and execution state

A command can have its own ID, retry key, actor, approval status and stored result. A job has a business date, page and worker sizes, account selection and per-worker errors. Neither key identifies a journal leg.

## Operations

### O1 Accept or replay a command

The account or transaction action supplies the ID, action and request fields. The processor resolves a command or retry key, looks up earlier work and authenticates. A processed key returns the saved outcome through the replay handler. An in-progress key can stop the request, and an error stops a fresh request with that key. An internal retry can proceed. It records the request, invokes the selected action, then evaluates approval and saves the result. Pending approval rolls back the action and can retain the request for later approval. A failed attempt can retain error information. After a conflicting failure update it rereads the command and reports a stored success if already processed.

For O2–O15 and O23–O44 when reached through this route, a refusal before changes leaves the account and journal alone. A propagated failure after changes, including a failed lookup, save, flush, approval or version check, rolls back the participating work under R1. A flush sends changes to storage within that work. A later enclosing batch failure can still roll them back. Successful changes described below become durable at commit.

### O2 Begin early fixed deposit closure

The early closure action authenticates, validates the fixed deposit request and saves supplied payment details. It loads the fixed deposit and history, checks office access and rejects an inactive client or group. It reads posting settings, takes both full-history sets, parses the closing date and format, then runs O3. It reads the closure instruction after interest. A savings transfer goes to O23. Otherwise it passes the updated balance, date and payment to O4. Both paths then run O6. It saves a nonblank note and returns account, owner, office and change details.

### O3 Post the balance of early interest

Calculate through the day before closure using ordered movements excluding interest postings, the deposit rate and early closure terms. Subtract total posted interest. Append a nonmanual interest movement dated on closure for any nonzero difference, including a negative difference. Apply deposit withholding using the updated posted total. When requested by either change, recalculate daily balances from zero without separate reversal movements. Refresh totals and set maturity amount and date to the resulting balance and closing date. No journal write occurs here.

### O4 Hand the balance to the withdrawal writer

Save and flush the account including O3. Read all IDs and reversed IDs again into two local sets. Call O5 with regular withdrawal, transfer, interest transfer, withdrawal fee and cutoff mode all off. After it returns, add to the opening all-ID set only IDs absent from the local all-ID set. Independently add to the opening reversed set only IDs absent from the local reversed set. Return the withdrawal. The caller reads its ID. An exception in O5 stops both additions.

### O5 Withdraw funds

Authenticate, check account and debit blocks and, for regular requests, withdrawal permission. Read settings and take independent sets from the selected history. Reject disallowed status, future or pre-activation date, lock-in, cutoff or owner transfer date violations. Create a withdrawal with a fresh reference, process applicable accrual reversals, append the withdrawal and apply a withdrawal fee only when requested. Crossing from a nonnegative balance to a negative one can also trigger an overdraft fee independently. For a date before the last posting period run O11, otherwise O10. Read active holds when funds are held and validate the balance including applicable force limits. Flush the withdrawal to obtain its ID, save cutoff movements separately if used, save the account, run O12 and issue the withdrawal event. The caller receives the withdrawal after this journal pass.

### O6 Finish early closure

Require active status. Reject a closing date before activation, during lock-in, after the current maturity date or business date, earlier than the last ordered transaction or before the permitted owner transfer date. O3 has already updated the maturity date. Set early closure status, instruction, closing user and date, clear rejection and withdrawal-of-application details, recompute totals and save. Run O12 on full history using O2's sets as amended by O4 or O23. Thus the withdrawal pass sees closing interest among its opening IDs and this pass sees the added withdrawal IDs among its exclusions.

### O7 Post interest by account command

Ordinary and group savings actions supply an account ID. Validate the request, read the cutoff setting, load the authorized account and selected history, check owner activity and validate the date against the cutoff. Either manual flag invokes O8's date restrictions. Run O9, emit the interest event and return account details even when the rate test skipped calculation.

### O8 Post interest as of a date

The transaction action resolves a savings ID and sends the request to the same posting service. With either manual flag set, require a date on or after submission or activation and every loaded movement date and no later than business date. Pass that date as an additional posting date to O9. Without those flags the service passes no additional date. The outer calculation limit remains business date.

### O9 Update a managed savings account

Read period-end and financial-year settings. Stop without saving here unless the ordinary rate is positive or overdraft is allowed with positive overdraft rate. Snapshot the selected history. Use business date, ten-digit precision and configured rounding, no interest transfer and no separate reversal record in O11. For a supplied external ID choose a new manual interest movement as in I3. Save each unidentified full-history movement or save the entire cutoff list. Flush the account, then run O12.

### O10 Calculate periods and balances

Use the account's calculation limit and zero or the cutoff opening balance. Walk ordered movements. Clear balance fields on reversed and reversal entries. For a credit against a negative balance record the smaller of the credit and prior deficit. For a debit while negative record the whole debit. Apply the signed movement. With no portion and a remaining deficit use that deficit except on holds. Update running balances. When interest calculation is disabled, the ID absent or the stored portion zero, set the portion directly. Otherwise a changed portion on a non-accrual movement causes a copy with charge links, reversal of the old movement, optional separate reversal and a replacement link. Add the copy to the selected history and refresh balance details. Calculate applicable periods using manual dates, rates, compounding and transfer history. Refresh earned interest and account totals. Calculation alone does not append the earned interest as a payment.

### O11 Reconcile managed interest

Apply the account's posting limit and O10. With no periods return. For each due period find the first live posting on its date. Compare the earned amount with the stored credit or the negative of a stored overdraft charge. Leave equal amounts alone. For a difference mark the posting reversed, optionally create a reversal movement and reverse matching withholding. For missing or changed interest append a credit for nonnegative earnings or an overdraft charge for the magnitude of negative earnings. Apply withholding on new eligible postings or replace previously matched tax. Recalculate balances if changed and refresh full or cutoff totals. The caller saves and selects journal movements.

### O12 Select movements for account posting

The savings route first finds transfers linked to replaced movements. The deposit route supplies the account history directly. Read account, product, currency, office and accounting flags. Walk the selected list, skipping separate reversal records. Include a reversed movement absent from the opening reversed set. Otherwise include a movement absent from the opening all-ID set. There is no amount comparison in this selection. With neither accounting mode enabled skip ledger processing. Otherwise convert IDs to strings, read payment, tax, charge and overdraft details and classify transfers from caller flags, replacement IDs, client funding and transfer records. A missing numeric ID stops conversion. Cash takes priority, otherwise the accrual processor runs.

For cash read the latest account branch closure once. Resolve each movement's office and reject dates on or before that closure. Send reversed movements to O15 before considering kind. Send live withdrawals to O13 and interest credits to O14. Charges, deposits, tax and overdraft interest have separate rules. Flush the journal after the pass. On the savings route reread affected transfers, move their source or destination links to the last replacement and save them.

### O13 Book a withdrawal

For a cash withdrawal without an overdraft portion resolve savings control then savings reference, including the channel override. Save a debit then a credit for the full amount. A transfer uses transfer liability as credit. A withdrawal using overdraft first debits overdraft control for the recorded portion and uses savings control for any positive remainder. Each pair uses the same movement label, numeric link, savings entity, account, currency, office and date. The writer makes new system rows without looking for equal entries.

### O14 Book a managed interest credit

Return no pairs for nonpositive interest. For a positive overdraft portion use that amount first and subtract it from interest. Use any positive remainder second. Resolve both accounts for each portion, save an expense debit then an equal credit to overdraft control for the first portion or savings control for the remainder. Each pair uses O13's identification. Accrual selects payable as the debit in the shared calculation.

### O15 Reverse through the account writer

Read I5 once for the movement. For every returned row create and flush a new system entry with debit and credit interchanged, using the movement date and copying ledger, office, payment, currency, label, amount, description, entity, reference and transaction links. Do not update the source row or mark the new one reversed. No matches means no writes. A later lookup by the same criteria also includes qualifying opposite entries.

### O16 Select scheduled interest work

The savings interest job reads page size, worker settings and cutoff mode. Read active IDs after the page cursor in ascending order, excluding deposits maturing by business date. Join history and mappings, require no posted-through date or one through yesterday, and in cutoff mode include movements from the posted-through date or activation. Load tax groups separately. The assembler rereads the cutoff setting. With cutoff enabled, a supplied list and a posted-through date, it takes the running balance from the first live ordinary or overdraft interest posting excluding reversal records and removes the list through that posting. With no match it removes the entire list. When the cutoff conditions do not hold it sets the opening balance to zero. An empty result ends fetching. Advance by the last returned account ID. Queue more pages while workers process adjacent groups, keeping equal adjacent account IDs together. Each task installs the calling context, invokes O17 and clears the context. Collect worker errors and report job failure if present.

### O17 Calculate a worker's interest

For each supplied account use O9's rate test and both ID sets from the loaded list. Start from the cutoff and posted total when applicable. Calculate periods through business date with no manual date. For ordinary savings with overdraft and a receivable mapping distinguish credit and overdraft periods on the same date. Otherwise accept either kind. Compare signed amounts as in O11, reverse changed postings and matching tax, append missing or corrected movements and applicable withholding. Suppress zero replacements and new zeros for separate typed periods. Other zero movements can remain in memory.

Recalculate balances using the credit and debit arithmetic in O10. Set a positive portion directly on an unidentified movement. Otherwise a changed portion on a non-accrual movement causes a copy, reversal and addition of the copy, including when the earlier portion was zero. Refresh totals, select accounts for new overdraft charges and merge the opening IDs into the working sets. Collect successful results. Any calculation exception is collected and prevents O18 for this attempt. Empty input returns. Otherwise run O18 and report accumulated failures.

### O18 Save a worker batch

Keep accounts containing an unidentified, unreversed nonzero movement or an identified reversed interest movement meeting O20. Return if none. Prepare totals, dates, audit values and expected versions. Give each qualifying new movement a random reference. Prepare updates for every identified movement including amount, reversal flags, overdraft portion and balance fields. Update summaries by ID and version, incrementing version. Discard accounts with a reported count of zero and continue with the others. Return if all were discarded.

Insert new movements, update identified ones by ID, read back new IDs by reference and insert matching tax details. Run O19–O21 over successful accounts, then insert the accumulated journal rows in one batch if nonempty. A calculation or write error reported out of the worker rolls back its database work under R2. The in-memory objects are separate from that rollback.

### O19 Book scheduled interest

For each new movement in O18 assign the fetched ID. Route withholding to O21. For other movements skip journal generation if savings control or interest expense has number zero. For interest use O14's portions and accounting choice with the loaded ledger numbers. Queue credit before debit for each portion. Use S plus ID, numeric savings link, savings account ID, account office and currency, movement date and the entry side's numeric value as entity kind. Initialize balances to zero and both manual and reversed flags to false. For overdraft charges debit overdraft control for its positive share and savings control for a positive remainder, crediting income under cash accounting. An unsupported kind after the mapping test stops the batch. This path does not call the branch closure lookup.

### O20 Reverse scheduled interest

For an identified reversed credit or overdraft interest charge, exclude separate reversal records and require membership in the opening all-ID set and absence from the opening reversed set. Read I5. For each match queue its opposite using the stored ledger, office, currency, label, savings link, amount, description, entity, reference and payment, with movement date and new audit values. Leave earlier rows untouched. Zero matches or a failed selection queues nothing. This branch also runs without a replacement insertion.

### O21 Book or unwind scheduled withholding

For a new tax movement with savings control, queue a debit for total tax and credits per component using its credit account or the savings reference when absent. Skip absent or zero credit numbers. For an identified reversed tax movement in a selected account read all rows by label, sum debit less credit per ledger and queue the opposite of each nonzero net. This path does not use the opening reversed set.

### O22 Post at close of business

The configured savings close-of-business step receives an account and invokes O9 with full history, business date, no manual date and no external ID. It returns that account to the step sequence. It does not run the paged worker.

### O23 Transfer early closure proceeds

After O3 the transfer instruction loads the destination savings account and sends the entire balance through the transfer service. The savings sides use O5 and O27. On return scan backward adding trailing withdrawals and withdrawal fees to the opening ID set until another kind occurs. O6 then uses those sets. This route does not take O4's two differences.

### O24 Post fixed deposit interest

The fixed deposit posting command loads the scoped account by kind and checks owner activity. Take full sets, run O11 through business date at ten-digit precision without separate reversal movements, flush and run the deposit version of O12. Return account details. This entry has no O9 rate gate before O11.

### O25 Post recurring deposit interest

The recurring deposit command selects the recurring kind and checks owner activity. Snapshot full history, call O11 with the deposit's posting limit, flush and run deposit O12. Return account details.

### O26 Calculate savings interest on request

Load scoped history, check owner activity and snapshot it. Run O10 through business date at fifteen-digit precision. Save cutoff movements when selected, flush the account and run O12 on the changes from calculation.

### O27 Deposit funds

A deposit command, opening deposit, transfer or payment integration supplies a date, amount and payment. Check blocks and regular deposit permission, snapshot selected history, append the deposit with a fresh reference, run O11 for an earlier posting period or O10 otherwise. Flush the deposit, save cutoff changes if applicable, flush the account and run O12. Return the movement. Recurring deposits additionally update installments, maturity and overdue amounts and can snapshot again for activation charges.

### O28 Reverse a savings transaction explicitly

Load the scoped account and movement, reject the missing or disallowed cases listed in O49, take selected history sets, build separate reversal movements with charge links and undo the originals. For each affected movement run O11 when required for a prior period or O10 otherwise. Validate dates and balances and update activity status. Save the account and flush reversal and cutoff records, then run O12. Separate reversal records are skipped there.

### O29 Undo a savings transaction

Snapshot full history and find the movement by account and ID. Reject missing, disallowed transfer or client funding modifications, invalid cutoff, unsupported account type or inactive account. Undo the movement and associated withdrawal fee where applicable. Check owner activity, repost prior-period interest when required or recalculate, validate holds and balance, update activity, flush and run O12. A transfer undo can supply permission to modify its related movement.

### O30 Adjust a savings transaction

Resolve the account and movement. Reject missing, reversed, ineligible or transfer-linked movements and inactive or nonmodifiable accounts. Take full sets, undo the earlier movement and create the adjusted deposit or withdrawal. Use the affected dates to repost or calculate interest, validate the resulting balance, save and run O12 against the earlier sets.

### O31 Waive a savings charge

Load the account and charge and snapshot the selected history. Apply the waiver, use the due date to choose O11 or O10, check holds and balance, save and run O12.

### O32 Pay a savings charge

The payment or fee process snapshots full IDs, applies the amount on the payment date and uses that date for the prior-period decision. The posting call passes cutoff mode off. Calculation and O12 use the mode supplied to the payment method, which the payment and fee callers examined set to off. Validate funds and save before O12.

### O33 Activate savings

Validate and load the scoped account, snapshot, activate and run product checks. On a change, post a positive opening amount through O27 and extend both sets. Process activation charges, using O11 or O10 when charged. Validate the balance, flush and run O12, then issue the activation event.

### O34 Activate a fixed deposit

Load and activate the fixed deposit, process opening funding and charges, repost earlier interest using a maturity-adjusted date or recalculate, extend the sets in that branch, refresh maturity, validate funds, flush and run deposit O12.

### O35 Activate a recurring deposit

The recurring activation command processes initial funding and charges, calculates or posts interest according to the activation period, updates the account and runs the deposit journal pass on the collected sets.

### O36 Undo a fixed deposit transaction

The fixed deposit undo action loads the movement and account, records earlier IDs, undoes the movement and calculates or reposts with the fixed deposit date adjustment. Save the account and pass the changes to deposit O12.

### O37 Adjust a fixed deposit transaction

The fixed deposit adjustment action takes the earlier sets, undoes and replaces the selected movement, calculates or reposts using the maturity adjustment, saves and invokes deposit O12.

### O38 Undo a recurring deposit transaction

The recurring undo action loads the account and movement, captures earlier IDs, undoes the movement and revises interest and deposit details. Save and run deposit O12 with those sets.

### O39 Adjust a recurring deposit transaction

The recurring adjustment action captures earlier IDs, replaces the selected movement and updates interest and deposit details before saving and running deposit O12.

### O40 Waive a deposit charge

The deposit waiver action takes full sets, applies the waiver, uses its date to post or calculate interest, saves the resulting account and calls deposit O12.

### O41 Pay a deposit charge

The deposit payment action records full sets and pays the requested amount. It posts or calculates interest for the payment date, saves the account and calls deposit O12.

### O42 Calculate deposit interest

The calculation action loads by deposit kind, checks the owner, runs O10 through business date at fifteen-digit precision and saves the account. It returns account details without a journal pass here.

### O43 Mature a fixed deposit

A maturity job or close-of-business step loads the deposit and snapshots history. Update maturity status and due interest. For transfer or eligible reinvestment flush and post O12 before applying closure instructions. Refresh the sets after closure. An archived product can skip reinvestment. A new deposit can receive opening funds through O27. Finally flush and run deposit O12 with the current sets. The maturity job runs separate account transactions and records failures.

### O44 Mature a recurring deposit

The maturity job or business step loads the recurring deposit and snapshots history. Update maturity status and interest without separate reversal movements. Flush the account and post through deposit O12.

### O45 Rebuild organization journal balances

The balance job or command without office finds the earliest uncalculated date, reads prior totals and ordered entries, accumulates ledger and office balances and updates balance, calculation and audit fields by row ID in batches. It does not generate savings movements.

### O46 Rebuild one office's balances

A balance command with an office validates it and finds that office's first uncalculated date. It reads the office history, updates office balances and audit fields by ID and returns the office. A missing result is logged.

### O47 Delete a savings application

Load by savings ID and check owner activity. Reject unless submitted and pending approval. Delete related notes then the account, with cascading movement removal. This action issues no savings journal delete.

### O48 Delete a deposit application

Load by account ID and deposit kind. Require active owners and pending approval. Fetch and batch-delete the notes then delete the account with its dependent movements. No journal delete is requested here.

### O49 Reverse a group of movements

A bulk reversal starts with the account and movement ID. As for O28, reject a missing movement, prohibited transfer or funding change, unsupported modification, inactive account or inactive owner. Read all movements with the selected reference. When transfer modification is disabled reject client funding among them. Run O28's reversal sequence over the list and return the resulting reversal ID.

### O50 Withdraw through another service

Ordinary, forced, closing, transfer, client charge funding and payment integration requests can pass a loaded account to O5. A force request marks the movement and uses the force limits and event. Transfer and funding links affect O12. A savings closure can withdraw its remaining balance before closing. Each nested call takes its own movement sets.

### O51 Close a recurring deposit early

Snapshot full history, post recurring early interest, then transfer the balance and extend trailing withdrawal IDs or call O4. Set recurring closure details, save and use the amended sets in deposit O12.

### O52 Close a recurring deposit at term

Take both sets and apply the chosen reinvestment, transfer or withdrawal instructions. Reinvestment can create a deposit and calendar and fund it with the selected amount. O4 withdraws the whole closing balance even for principal-only reinvestment. A transfer extends the trailing withdrawal IDs. A cash payout uses O4. Save the closing account and run deposit O12.

### O53 Apply fixed maturity instructions

O43 supplies the matured account and closing instructions only for reinvestment or transfer. Take fresh sets and post maturity interest again before applying the instruction. Reinvestment creates a replacement deposit and uses O4. Transfer moves funds, extends trailing IDs and runs the deposit journal pass. The cash branch uses O4 but O43 does not take it. Save the closed account and return to O43.

### O54 Close a fixed deposit normally

The normal close command snapshots the fixed deposit and posts maturity interest before applying the instruction. Reinvestment creates the new deposit and withdraws the old balance through the ordinary withdrawal service. Transfer extends trailing withdrawal IDs and calls the deposit journal pass. Cash uses the ordinary withdrawal service. Save the closing account. This operation does not perform O6's final unconditional journal pass.

## Identification

### I1 Account and history

An ID selects zero or one account within the tenant. Deposit reads additionally match kind. Missing or inaccessible accounts stop scoped actions. Full history contains zero to many movements ordered on load by date, creation and ID. Cutoff reads use the posted-through date, optionally backed up by configured days, or load all when no date exists. For a nonempty relaxed cutoff history the balance lookup takes the last row in ID order on the exact day before the adjusted cutoff, excluding reversed movements and reversal records, if any match. O16 applies its own date filter and can then remove a prefix or the whole list before the worker takes its sets. The job groups adjacent rows by account and movement ID and reads the mapping numbers with the account.

### I2 Movement and related records

Account plus movement ID selects at most one target for O28–O30 and O49. Bulk selection by reference alone can return many and uses all. The two sets use ID membership independently, including any null present when collected. Active holds are taken together in creation order. Transfer lookup uses all replaced IDs on either side, follows the replacement chain and updates each matching endpoint. A client funding match also classifies a transfer.

### I3 Posting and tax matches

On a given date there may be no match or several. O11 and untyped O17 take the first nonreversed ordinary or overdraft interest movement excluding reversal records. Typed O17 also requires the corresponding kind. Withholding uses the first same-date item in its candidate list. O9 assigns a supplied external ID to the first matching-date new manual interest posting, otherwise the last eligible new manual posting encountered, if any.

### I4 Office, period and ledger roles

O12 obtains the movement office by ID and one closure at the maximum closing date for the account office. No closure means no date refusal. O13–O14 request a single core mapping by product, savings kind and role. A matching payment-channel mapping supersedes the reference mapping. Organization roles use the activity number. Missing required mappings stop resolution and single-result reads do not choose among duplicates. O16 uses left joins for savings product roles, including control 2, expense 3 and overdraft control 11. Missing numeric values read as zero. Repeated join rows are grouped as in I1.

### I5 Stored postings

O15 and O20 select every nonmanual row with reversed flag false and matching S label, with no additional account, entity kind, currency, amount or side filter. O15 reads ascending row IDs. O20 specifies no order. O21 reads all rows by label without either flag filter. O45–O46 update each selected row by its own ID.

### I6 Newly inserted batch movements

O18 reads all movements with a reference in the submitted list. Results are indexed by reference alone, last returned match winning. An absent match skips the tax detail insertion for it and fails when O19 needs the ID. Account updates use ID plus loaded version. Movement updates use ID alone.

### I7 Saved command

O1 retrieves a known command by ID or looks up the request and key. It consumes a single stored status when found. Without a match it starts work. This lookup is separate from any savings movement identity.

## Together

### T1 Managed account changes

O1–O15, O22–O44 and O47–O54 can reach the same account across requests or jobs. Within one command its nested reads, saves and journal passes participate in the command transaction. Separate full-history reads can overlap. The account version is checked when a managed account versioned update is written. A stale update can fail and roll back. A child save or journal insertion alone has no explicit parent version predicate in these paths. O43–O44 in the maturity job use one transaction per account, so another account's completed work remains after a failure.

### T2 Cutoff account lock

O7–O9, O26, O28 and O49 using the scoped cutoff load request a write lock on the account before loading movements. Another conflicting lock waits for release or fails according to storage. After acquiring it the reader loads the history. O31 takes the account from the charge and loads movements without this scoped account lookup. Cutoff movement queries themselves request write locks, including the prior balance query and the all-movements query when no cutoff date exists. Ordinary full-history and deposit-kind account lookups use plain reads. Calling O9 or O5 with an already loaded account acquires no such lock there.

### T3 Nested withdrawals

O2–O6 execute in order on one account. O4 flushes before reading its local sets. O5 takes a fresh snapshot and finishes O12 before O4 extends the outer sets. No independent commit separates the two passes. O51–O53 also use O4. O54 uses O5 directly. Neither set protects against another request.

### T4 Scheduled work and account changes

O16–O21 can overlap T1 and each other across runs. O16 reads account versions, movements and mappings before the worker transaction. O17 calculates before O18's conditional write. Two workers presenting the same version contend at that update. A reported zero skips that account's remaining writes. A database exception can stop the worker instead. Other workers have separate transactions. O22 uses T1 even when the scheduled worker is active.

### T5 Journal reads and maintenance

O12–O15, O19–O21 and O45–O46 take no explicit shared lock by savings label. O15 reads before flushing each opposite. O20 and O21 read before the pending journal batch is inserted. Concurrent visibility follows the transaction settings. Maintenance changes row balances independently of the savings account version.

### T6 Repeated execution

O1 gates command replay by request key. Another key can execute again. O2 checks status on the account it loads. O9 and a fresh O16 recompute opening sets from loaded records. An existing unchanged ID or an already reversed ID present in both sets does not alone select an interest reversal. A retry on the same O17 worker retains its result list and mutable account objects. The ID setters add to existing sets. A new task normally receives a fresh worker.

### T7 Transfer through related accounts

Savings-to-savings transfers can request both account locks in ascending distinct ID order, then read versions again and fail on a difference. O23 supplies the loaded source and destination objects with both IDs null in the transfer request. The wrapper filters out both nulls, so this call takes no ordered account locks and makes no second version comparison. O12 reads replacement links before posting and updates them afterward. The cash branch does not request the two-account lock.

## Relied on

### R1 Command transactions and persistence

CommandSourceService and the transactional savings services place O1's handler and approval within the same transaction. SavingsAccount declares a version and cascading persistence and orphan removal for movements. These rely on Spring interception, the persistence provider and transactional storage for rollback, version conflict reporting and assignment of IDs on flush in O4, O5, O9 and O12. The declarations apply across configured databases. They do not promise a version change for every child write, roll back a previously committed job or prevent direct database writers. No provider implementation establishing those details was found here.

### R2 Worker storage

JdbcTransactionConfig and SavingsSchedularInterestPoster request a routed JDBC transaction for O17–O21 at read uncommitted with rollback for exceptions. The code expects matching updates and inserts on that connection, visibility of its own inserts and per-account batch counts in submission order. Only zero is treated as a missed version. The transaction excludes O16's reads and other workers. README describes PostgreSQL as the standard driver and deprecated MySQL and MariaDB with separate drivers. No local driver promise was found for effective isolation, lock waits or exact batch counts across those configurations.

### R3 Lock and snapshot behavior

SavingsAccountRepository and its wrapper request pessimistic writes for scoped cutoff account loads in T2 and supplied account IDs in T7. SavingsAccountTransactionRepository requests pessimistic writes for cutoff movement reads. The wrapper describes fresh reads at read committed and differences at repeatable read. It describes PostgreSQL rejecting a conflicting change and MySQL or MariaDB without snapshot isolation potentially returning a newer locked version than the plain snapshot. T7 explicitly compares versions for supplied IDs. O23 supplies neither ID and gets no such lock or comparison. T2 does not perform that second comparison. No corresponding lock request covers T5's label queries or O16.

### R4 Identity and row selection

SavingsAccountTransaction, JournalEntry and the worker use generated movement and row IDs and random references. O12–O15 and O18–O21 rely on stable movement IDs, unambiguous returned references and the S label convention across writers. No source found promises a unique reference for every movement, a separate unique journal key per portion, or exclusion of other label writers. O49 explicitly uses a shared reference. O15 and O20 copy what their queries return regardless of current product mappings.

### R5 Scheduling and retries

SavingsConfiguration supplies separate task and worker instances unless replaced. The task installs tenant context. The retry settings default to three attempts, one second initial wait and exponential factor two for configured concurrency and optimistic locking errors. These are configurable. O17 wraps collected failures in a job exception and the fallback maps the failure. No source found establishes retries for every wrapped cause or exclusivity between the job and close of business. A retry does not itself reload O16.

### R6 Dates, amounts and configuration

The posting services and calculator read the tenant business date, financial year, period settings, currency and rounding supplied at execution. O3 uses closure minus one day, O9 and O17 use business date, O16 also uses yesterday and O43 uses maturity. Audit timestamps are read separately. Cutoff and full-history configurations change both the input list and opening balance. No common frozen clock or configuration snapshot across the command, page fetch and worker was found.

### R7 Request identity and outside writers

SynchronousCommandProcessingService uses a resolved key and saved status for O1 and T6. It depends on the caller and key resolver for repeat identity. Jobs and separate command keys bypass that comparison. The application code read here does not establish that all database changes come from these entry points.

## Where read

- H1 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:130-310`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/FixedDepositAccount.java:97-195,262-344,508-548`
- H2 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountTransaction.java:65-175,469-478,581-630,704-725`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:989-1073`
- H3 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:305-310,1701-1796`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/portfolio/savings/data/SavingsAccountData.java:145-146,382-402,939-949`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:62-84`
- H4 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountInterestCalculator.java:50-144`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorHelperImpl.java:1329-1359`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingAccountMapperForInterestPosting.java:140-175`
- H5 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/journalentry/domain/JournalEntry.java:38-124`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorHelperImpl.java:964-978,1077-1094`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:315-332`
- H6 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java:123-167`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/jobs/postinterestforsavings/PostInterestForSavingTasklet.java:65-100`
- O1 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java:123-209,285-321,345-373`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/CommandSourceService.java:203-232`
- O2 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/api/FixedDepositAccountsApiResource.java:422-432`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/handler/PrematureCloseFixedDepositAccountCommandHandler.java:35-41`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountWritePlatformServiceJpaRepositoryImpl.java:116-118`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountClosureWritePlatformService.java:140-169`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:461-513`
- O3 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountInterestCalculationServiceImpl.java:185-198`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/FixedDepositAccount.java:153-195,508-548`
- O4 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:90-101,572-592`
- O5 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java:91-174,283-286`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:989-1073`
- O6 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/FixedDepositAccount.java:262-344`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:499-513,594-602`
- O7 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/api/SavingsAccountsApiResource.java:300-306,545-553`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/handler/PostInterestSavingsAccountCommandHandler.java:35-41`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:638-689`
- O8 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:314-320`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/handler/PostSavingsAccountInterestAsOnDateCommandHandler.java:35-41`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:639-678`
- O9 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:690-767,1812-1836`
- O10 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountInterestCalculationServiceImpl.java:49-84`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountInterestCalculator.java:50-144`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:741-835`
- O11 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountPostInterestServiceImpl.java:45-190`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:525-562`
- O12 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java:298-317`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:594-602`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountWriteHelper.java:98-111`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:1701-1745`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorHelperImpl.java:230-310,581-594`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/JournalEntryWritePlatformServiceImpl.java:450-465`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorForSavingsFactory.java:40-46`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/CashBasedAccountingProcessorForSavings.java:44-69,164-245`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/SavingsAccountTransfersServiceImpl.java:43-101`
- O13 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/CashBasedAccountingProcessorForSavings.java:69-95,138-150`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorHelperImpl.java:613-621,964-978,1077-1094,1329-1359,1509-1512`
- O14 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/CashBasedAccountingProcessorForSavings.java:156-164`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/accounting/common/SavingsInterestPostingLegs.java:32-67`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorHelperImpl.java:613-621`
- O15 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorHelperImpl.java:499-512,1491-1502`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/journalentry/domain/JournalEntryRepository.java:33-34`
- O16 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/jobs/postinterestforsavings/PostInterestForSavingTasklet.java:65-180`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountInterestPostingReadServiceImpl.java:44-71`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPosterTask.java:42-61`
- O17 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:82-121`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:769-825`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountInterestPostingServiceImpl.java:60-211,252-310,540-605,644-670`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/portfolio/savings/data/SavingsAccountData.java:939-949`
- O18 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:339-508`
- O19 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:123-215,246-249,315-332`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/accounting/common/SavingsInterestPostingLegs.java:42-67`
- O20 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:165-176,251-278`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/portfolio/savings/data/SavingsAccountTransactionData.java:708-710`
- O21 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:217-244,286-313,448-477`
- O22 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/cob/savings/PostInterestForSavingsBusinessStep.java:35-52`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:690-744`
- O23 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:485-500,604-615`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java:405-440`
- O24 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/handler/PostInterestFixedDepositAccountCommandHandler.java:36-42`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountWritePlatformServiceJpaRepositoryImpl.java:78-80`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountTransactionWritePlatformService.java:156-190`
- O25 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/handler/PostInterestRecurringDepositAccountCommandHandler.java:36-42`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountTransactionWritePlatformService.java:156-190`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountPostInterestServiceImpl.java:45-54`
- O26 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:594-632`
- O27 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java:176-255`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:105-145`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:363-398`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/interoperation/service/InteropServiceImpl.java:450-457`
- O28 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:827-883`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java:320-376`
- O29 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:888-957`
- O30 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:967-1072`
- O31 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1500-1561`
- O32 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:572-593,1594-1612,1774-1808`
- O33 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:206-275`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountActivationServiceImpl.java:60-83`
- O34 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/FixedDepositAccountWritePlatformService.java:93-168`
- O35 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/RecurringDepositAccountWritePlatformService.java:106-194`
- O36 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/FixedDepositAccountWritePlatformService.java:211-272`
- O37 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/FixedDepositAccountWritePlatformService.java:277-374`
- O38 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/RecurringDepositAccountWritePlatformService.java:270-336`
- O39 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/RecurringDepositAccountWritePlatformService.java:347-444`
- O40 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountTransactionWritePlatformService.java:192-235`
- O41 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountTransactionWritePlatformService.java:246-333`
- O42 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountTransactionWritePlatformService.java:127-154`
- O43 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/jobs/updatedepositsaccountmaturitydetails/UpdateDepositsAccountMaturityDetailsTasklet.java:44-68`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/cob/savings/UpdateDepositMaturityDetailsBusinessStep.java:35-45`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountClosureWritePlatformService.java:213-268`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountInterestCalculationServiceImpl.java:133-166`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/FixedDepositAccount.java:445-499`
- O44 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/jobs/updatedepositsaccountmaturitydetails/UpdateDepositsAccountMaturityDetailsTasklet.java:44-68`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountClosureWritePlatformService.java:259-268`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountInterestCalculationServiceImpl.java:141-149,168-183`
- O45 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/JournalEntryRunningBalanceUpdateServiceImpl.java:76-82,104-190`
- O46 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/JournalEntryRunningBalanceUpdateServiceImpl.java:84-102,192-220`
- O47 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java:385-407`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepositoryWrapper.java:201-203`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:307-309`
- O48 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositApplicationProcessWritePlatformServiceJpaRepositoryImpl.java:578-602`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:307-309`
- O49 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:827-884`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java:320-376`
- O50 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:437-545,1153-1215`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/ClientChargeSavingsFundingServiceImpl.java:65-72`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/interoperation/service/InteropServiceImpl.java:450-457`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java:139-158,434-440`
- O51 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:518-570`
- O52 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:341-424`
- O53 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:256-336`
- O54 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:176-251`
- I1 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepositoryWrapper.java:105-136`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountAssembler.java:390-398`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountAssembler.java:349-390`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:307-309`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingAccountMapperForInterestPosting.java:184-226,391-440`
- I2 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:827-880,894-914`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java:149-158`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/SavingsAccountTransfersServiceImpl.java:43-101`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorHelperImpl.java:243-255,295-305`
- I3 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:525-562`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountInterestPostingServiceImpl.java:202-211,644-670`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:746-767`
- I4 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/closure/domain/GLClosureRepository.java:28-29`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorHelperImpl.java:592-594,918-920,1329-1359`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingAccountMapperForInterestPosting.java:148-175,225-234`
- I5 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/journalentry/domain/JournalEntryRepository.java:33-34`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:258-277,311-313`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/JournalEntryRunningBalanceUpdateServiceImpl.java:164-166,212-217`
- I6 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountTransactionReadServiceImpl.java:47-58`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:405-446,491-508`
- I7 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java:123-167,345-373`
- T1 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/CommandSourceService.java:203-232`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:140-143,307-309`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:459-474`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java:91-105`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:638-644,690-697`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/jobs/updatedepositsaccountmaturitydetails/UpdateDepositsAccountMaturityDetailsTasklet.java:44-68`
- T2 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepository.java:43-45`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepositoryWrapper.java:105-136`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountAssembler.java:349-390`
- T3 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:461-513,572-592`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java:100-174`
- T4 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/jobs/postinterestforsavings/PostInterestForSavingTasklet.java:74-179`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:82-114,339-446,491-508`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/cob/savings/PostInterestForSavingsBusinessStep.java:35-41`
- T5 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/journalentry/domain/JournalEntryRepository.java:33-34`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorHelperImpl.java:499-512`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:165-176,258-278`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/JournalEntryRunningBalanceUpdateServiceImpl.java:160-166,212-217`
- T6 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java:345-373`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/starter/SavingsConfiguration.java:581-598`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:71-114`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/portfolio/savings/data/SavingsAccountData.java:939-949`
- T7 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java:139-158,405-440`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepositoryWrapper.java:75-103`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:485-500`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java:298-308`
- R1 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/CommandSourceService.java:203-232`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java:140-143,307-309`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java:100-105,283-286`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java:459-462,572-585`
- R2 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/infrastructure/core/config/JdbcTransactionConfig.java:39-50`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:75-114,405-446`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/README.md:61,137-143,219-220`
- R3 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepository.java:43-58`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepositoryWrapper.java:75-125`
- R4 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountTransaction.java:65-175`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/journalentry/domain/JournalEntry.java:38-102`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorHelperImpl.java:499-512,964-978`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:258-277,375-446`
- R5 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/starter/SavingsConfiguration.java:581-598`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPosterTask.java:42-61`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java:71-121`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/resources/application.properties:621-625`
- R6 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:697-726,769-796`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountInterestCalculator.java:50-144`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountInterestCalculationServiceImpl.java:151-198`, `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountInterestPostingReadServiceImpl.java:44-67`
- R7 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java:123-167,345-373`

### Limits of the reading

- I followed production savings posting, journal selection, worker writes, command processing and the related entry points cited above. I did not trace every upstream importer, message consumer, custom extension, startup or recovery script, or every caller of generic repository operations.
- I did not fully trace all validations and refusal branches in the secondary deposit, charge and transfer actions, the full rate and tax arithmetic, every alternative accounting processor, close-of-business lock lifetime, or every reporting and maintenance reader.
- I did not reconstruct the installed schema from all migrations, inspect database triggers or external writers, or establish deployed driver, transaction, scheduling, retry and identifier behavior beyond the cited code and configuration. No runtime execution was performed.
