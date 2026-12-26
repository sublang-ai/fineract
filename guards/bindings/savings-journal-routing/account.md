## Held

### H1 Savings account and product
Within a tenant each has its own numeric ID. The account links the product, owner and office. It carries currency and precision, status, blocks, activation and lock dates, rates, overdraft permission and limit, minimum and held funds, fee settings, balance totals, interest dates, a version and a history. A shorter working history can start at a pivot with a carried balance. The product supplies the accounting choice. Cash, periodic accrual and upfront accrual are distinguished from disabled accounting.

### H2 Savings movement
Each saved row has an ID. A reference number can be shared with fees and copies. Fields include account, office, type, date, optional time and offset, creation and submission dates, external ID, payment details and type, amount, nullable overdraft amount, running and cumulative balances, balance dates, charge and tax details, manual and forced flags. A reversed original and a separate reversal have different flags. Deposits (1), interest (3) and dividends (8) credit the balance. Withdrawals (2), fees, charge payments, overdraft interest (17) and withholding (18) debit it. Accrual (10), holds, releases, escheat and office transfers do not add or subtract in the daily walk.

### H3 Interest and accrual
A calculated period has dates, balances, rates, signed earnings and a posting date. The job can distinguish overdraft periods. A saved accrual carries the absolute amount, signed earnings in the overdraft field at creation, and a closing balance. An interest posting or charge has its own ID. Neither booking path reads an outstanding amount from prior receivable entries to divide a charge.

### H4 Routes and closing dates
A product mapping has its own ID, product family and ID, role, ledger account ID and optional qualifiers including payment type and charge. Savings roles are reference 1, control 2, interest expense 3, overdraft portfolio control 11, interest income 12, payable 17 and receivable 18. Organization activity 200 links liability transfer to a ledger account independently of product. A closure has an ID, office, closing date and comments.

### H5 Transfer and funding links
One transfer detail can cover several occurrences. An occurrence has an ID, reversal flag and paying and receiving transaction links. A client payment can identify a funding withdrawal. During recalculation the account retains old and replacement pairs. Prior IDs and prior reversed IDs select the rows for the bridge. The bridge carries the selected rows, a transfer flag and optionally IDs from replacement chains.

### H6 Journal
Each row has a separate ID, ledger account, office, currency, date, side, amount, manual and reversal information, entity type and ID, audit and running balance fields. Savings rows share the letter S followed by the movement ID and carry that numeric ID separately. Direct entries identify savings as the entity type. The job puts the side code in that field and the savings account ID in the entity ID field.

### H7 Interest job work
A worker holds loaded accounts with versions, product ledger IDs, movements, previous and reversed ID sets and proposed changes. A new charge can carry proposed debit and credit accounts. The worker also holds an accumulating result list, per-account writes, generated references, fetched IDs and pending journal rows.

## Operations

### O1 Create a savings product
The product request supplies accounting choice and ledger IDs. After saving the product, cash and periodic accrual call the base, payment and charge mapping steps. The common helper skips a role with no ledger account ID. Fixed and recurring deposits omit the base overdraft control and interest income steps. Periodic accrual also requests receivable and payable mappings. Other choices leave this creation switch without writes. Invalid references or validation errors stop creation.

### O2 Change a product
The update reads the product and changes supplied terms. A changed accounting choice triggers validation, deletion of its savings mappings and O1 mapping creation. With the same choice it merges individual roles for cash and periodic accrual only. It then invokes O3 and charge mapping updates even for disabled and upfront accrual accounting. Existing journal rows stay in place.

### O3 Change payment routes
Read existing channel mappings. An absent list leaves them alone. A supplied list is indexed by payment type, last value winning. Empty deletes all. Otherwise update changed accounts, delete omitted types and insert new types. A failed account lookup stops the update.

### O4 Delete a product
The request loads the product by ID and submits it for deletion. This path does not dispatch a savings movement. A refused deletion leaves the product.

### O5 Assign liability transfer
An organization mapping request resolves the activity and ledger account, validates and saves a new link. Invalid or duplicate assignments can end in an error.

### O6 Edit an activity
Read the mapping by ID, compare the supplied activity and account, validate changes and save the changed link. Missing or rejected input leaves the old assignment.

### O7 Remove an activity
Find the assignment by its own ID and delete it or report failure. Later activity lookups use the remaining assignments.

### O8 Close an office period
Given office and date, read the most recent closing date. Reject a future date or one earlier than the latest closure. Otherwise try to save the closure. The unique constraint on office and closing date rejects an equal date. Editing comments reads the closure by ID and leaves its date intact.

### O9 Reopen a period
Read the requested closure and the office's latest one. Reject missing or superseded closures, otherwise delete the requested one.

### O10 Deposit
A request validates the amount, date, account and owner, saves supplied payment details and passes a non-transfer flag. The common deposit path also accepts O14–O17 and O19 callers. It checks account and credit blocks, captures both prior ID sets, refuses inactive accounts, future, pre-activation, disallowed pivot or owner-transfer dates, forms account money and a fresh reference, reverses accruals dated from the deposit onward and appends the credit. It clears inactive or dormant substatus, updates the pivot summary when used and runs O21. It flushes the deposit for its ID, saves pivot rows if used, flushes the account and runs O25. The request then saves the external ID and updates any group total. An error interrupts that sequence under T1.

### O11 Withdraw
The request supplies amount, date, optional time and payment, ordinary withdrawal fees enabled and transfer off. The shared path checks account and debit blocks, snapshots IDs and checks that transactions are allowed (including on matured fixed and recurring deposits) and requires the dates in O10 plus expiry of lock-in. It creates the debit, reverses accruals from that date, appends the debit, applies requested fees and clears dormancy. It updates the pivot summary or refreshes totals for an active overdraft fee and calls the overdraft fee step on crossing below zero. After O21 it reads active holds when funds are held and tests balance constraints. Refusal stops before booking. Otherwise it flushes the debit for its ID, flushes pivot rows if used, saves the account without an explicit account flush, runs O25 and announces withdrawal. The request saves the external ID and adjusts any group total.

### O12 Force a withdrawal
The separate request runs O11 with the force flag recorded. A minimum balance exception uses the current force request or a forced row, enabled setting and a configured limit. Positive limits become negative. Balances below that floor do not qualify. Success raises the forced withdrawal event.

### O13 Import movements
For each spreadsheet row the importer builds a withdrawal or deposit command from the row and submits it for O11 or O10. It records import status on success, catches runtime errors per row and records failures separately.

### O14 Activate savings
Activation and creation already active process an opening amount. A positive amount goes through O10 on activation day without payment or transfer. Refresh prior IDs after that deposit, process activation charges, validate balances, save and book remaining changes. Group activation repeats for children.

### O15 Deposit for group members
Check for a nonempty array of objects with readable child IDs before the loop. Validate each deposit as O10 runs in array order. A child error interrupts the loop even if earlier children have run. Return the last result on success.

### O16 Transfer between savings accounts
The transfer request sets transfer on and pivot off. Lock both IDs, read the two accounts in office scope and reject unequal currency codes. Run O11 for the payer using its transfer fee setting, then O10 for the receiver with the same amount, date, time and payment. Save and flush transfer details linking both IDs. Either leg or the link can stop the enclosing transaction.

### O17 Execute a supplied transfer
Standing instructions, term deposit funding, proceeds and interest transfers supply transfer details. The savings pair path locks ordered IDs, uses supplied accounts or loads them, checks currencies, applies the payer's fee choice and caller's balance exception. Period-end interest transfers can advance one day when enabled. It withdraws, deposits and saves the links with transfer on. A failed step stops this transfer.

### O18 Pay a loan from savings
Requested and programmatic loan transfers use the payer withdrawal path with transfer enabled and link the loan operation. Loan charges, scheduled fee collection and guarantor processing can supply the transfer. A loan-side error can stop the unit after the savings work.

### O19 Receive loan funds
Loan-to-savings transfers including disbursement use O10 with transfer enabled. The active-loan refund request checks currencies, creates the loan refund, deposits and flushes both links. Failed validation or either side stops completion.

### O20 Pay a client charge
Check withdrawal permission, account scope, active owner and funding terms including office, currency and accounting. Refusal stops funding. Otherwise O11 runs with transfer on, transfer fees as configured and no payment details. Its ID goes back to client accounting.

### O21 Recalculate the balance
A change strictly earlier than a live posting, or earlier than the posted-through date in pivot mode, invokes O23's posting calculation. Other changes calculate through the business day. Both walk the selected history starting at zero or the carried balance. Sort by date, creation time with missing times last, then ID when both exist. A tie retains list order.

Clear running and cumulative fields and balance dates on reversed originals and reversal rows, skipping their amounts. For a credit starting below zero take the lesser of the credit and the old deficit, then add the credit. For a debit starting below zero take the whole debit, then subtract the debit. Start other portions at zero. Store the resulting balance. If the portion is still zero and that balance is negative, use its magnitude except for a hold. This last step also runs on rows with no balance change.

Write the portion in place when interest calculation is off, the row is new or the prior portion is zero. The interest test uses a nonempty savings rate or allowed overdraft with nonempty limit and overdraft rate. Otherwise leave equal portions and accruals alone. For a changed portion copy the movement with payment, reference, time and force flag, copy charge links when applicable, reverse the original, optionally create a reversal row and remember the replacement. Give the copy the running balance and a positive portion if any. Append to the selected history. Re-sort after replacements and refresh end-of-day fields. An in-place change alone does not add an ID to O25.

### O22 Calculate interest on request
Read the scoped account, owner, period settings and prior IDs. Calculate through today with O21, save the selected pivot rows when used, flush the account and run O25 even without a request to create interest postings. A failed owner or account check ends before calculation.

### O23 Post interest directly
The request checks an optional as-of date against activation (submission if not activated), transaction history and today. With neither positive savings rate nor allowed positive overdraft rate, the posting step does nothing. Otherwise snapshot IDs and calculate periods using the business date, financial year, posting convention and requested cut-off. For each due period find I3. Add a nonnegative earning as interest or the magnitude of a negative earning as a charge. For an existing row compare against earnings for interest and negated earnings for a charge. Leave equal values. On change reverse the old row, optionally append a reversal, reverse matching withholding and create the replacement and applicable tax. Recalculate balances after changes. In pivot mode start this walk at zero without a last calculation date, otherwise at the carried balance. Direct requests disable separate reversals, assign the manual external ID where applicable, save new rows or the pivot list, flush and run O25.

### O24 Post at close of business
The savings close-of-business interest step passes its account to O23 with full history, business date and no as-of request. It returns that account on success. It uses the direct journal path.

### O25 Select rows for direct accounting
Read active transfer links for replaced IDs and follow both ends through I4. Take the account's office, product, accounting flags and currency. In the selected history skip separate reversals. Include reversed rows absent from the prior reversed set and otherwise rows absent from the prior ID set. Pass their stored amounts and payment types. With neither accounting flag, skip journal creation. Otherwise look up client funding IDs in groups of 1,000. For each movement take transfer status from the whole request, membership in the chain IDs, membership in funding IDs, or finally a positive transfer count. Cash takes precedence over accrual.

Read the latest account-office closure once. For each movement obtain its office reference. A date on or before closure stops processing, including reversals. Run O33 for reversed rows and O27–O32 or O35 for the corresponding originals. Flush the journal after the loop. Then reread active transfers, redirect each replaced end to its last copy and save all matching transfers, including when journal creation was skipped. Missing movement IDs or a circular chain interrupt processing. The separate deposit helpers send changes directly without this chain processing.

### O26 Write one direct pair
For each part, resolve the debit account first, then the credit account by I5. Save a system debit then a system credit for the same amount in account currency with H6 identifiers, movement date and office. A missing required route or failed write stops the sequence. Each subsequent part repeats the lookups. There is no combining of the two counterentries.

### O27 Book an ordinary deposit
For both modes, a non-null portion positive after conversion to double gives an O26 debit to savings reference and credit to overdraft portfolio control. If the difference is positive, repeat with savings control for that difference. Without a positive portion send the entire amount to the reference and savings control pair without a separate zero test.

### O28 Book a transfer deposit
For both modes debit liability transfer and credit overdraft portfolio control for the positive portion, then debit liability transfer and credit savings control for any positive remainder. Without that portion use the full amount for the second pair. O25 supplies the classification.

### O29 Book an ordinary withdrawal
For both modes debit overdraft portfolio control and credit savings reference for a positive portion, then debit savings control and credit reference for any positive remainder. Without that portion use the full amount for the second pair.

### O30 Book a transfer withdrawal
For both modes debit overdraft portfolio control and credit liability transfer for a positive portion. Then debit savings control and credit liability transfer for any positive remainder. Without that portion use the full amount for the second pair.

### O31 Book direct savings interest
Skip nonpositive amounts. Cash debits interest on savings, accrual debits interest payable. Use O26 to credit overdraft portfolio control for a positive stored portion first. Subtract that portion and credit savings control for any positive amount left, repeating the same debit role. The portion is taken as supplied.

### O32 Book a direct overdraft charge
Cash and accrual each take the positive stored portion or zero. For a positive portion debit overdraft portfolio control and credit interest income. If the amount exceeds the portion, debit savings control and credit interest income for the difference. Neither branch asks whether an accrual exists, has been settled or covers some of the charge.

### O33 Mirror a reversed movement
Read I6 in ID order. For each row append a system entry with the opposite side, retaining its account, office, currency, amount, payment information, identifiers and description, using the supplied transaction date. Leave original journal flags unchanged. No matches produce no rows.

### O34 Accrue savings interest
The accrual job reads I7 before starting a new transaction per selected account. The close-of-business accrual step passes an account and date and runs the selection within its transaction. Skip ordinary overdraft-enabled savings without a receivable match. Load full history. Calculate from the recorded accrued-through date or activation. Read all accrual dates and reversed accrual dates. Calculate each period and only add when its end date is absent or every matching accrual was reversed. Store H3 for nonzero earnings. Set accrued-through to the start variable, flush and run O25. The job collects failures across accounts.

### O35 Book an accrual
For a positive amount under accrual accounting, a positive signed overdraft field triggers an expense debit then payable credit. Otherwise debit interest receivable then credit interest income. Each side is for the full amount. Nonpositive amounts skip this branch. A later O10, O11 or undo can reverse these rows through O33.

### O36 Load the scheduled interest run
Read active accounts by increasing ID in limited pages, excluding deposits whose maturity has arrived. Restrict posted-through to missing or at most yesterday. In pivot mode take movements from posted-through or activation. Join product routes and tax data, assemble accounts and apply I8. In pivot mode with a posted-through date, remove rows through the first live interest or charge and carry its running balance. If none is found the loop removes the entire scanned list. Otherwise the non-pivot opening is zero. Divide pages among workers while fetching ahead. Empty results end paging. Collected errors end the job with an error.

### O37 Compute scheduled interest
For each loaded account test rates as in O23, capture IDs and calculate through today with O38, starting the first pivot walk at the carried balance. Overdraft-enabled accounts with a receivable mapping can build two linked periods from the positive and negative balance histories. Ordinary savings with those settings matches by type and date and omits zero earnings. Other matching uses either posting type on the date. Compare signs as in O23. Reverse changed postings and associated withholding, add applicable replacements and tax, then recalculate. For new charges select a provisional debit from the closing balance and a credit from cash income or noncash receivable. Retain results. Any calculation errors prevent this worker's write phase.

### O38 Recalculate the job's working history
Sort by transaction date, submission date and ID when both IDs exist. After a posting changes, the pivot walk starts at zero if the last calculation date is absent, otherwise at the carried balance. Apply O21 balance arithmetic and reversed-row clearing. A new row with positive portion receives it directly. Otherwise a changed amount of overdraft on a non-accrual causes a copy, charge link copying, reversal of the old row and addition of the copy with the new balance and positive portion if any. Re-sort after changes and refresh daily fields. These changes are still in memory.

### O39 Save job results
Retain accounts with a new live nonzero row or newly reversed original interest or charge. Prepare summary totals, dates and audit values. Give each new live nonzero movement a random reference. Prepare updates for every loaded row with an ID. Write summaries by ID and version, incrementing version. Discard accounts returning update count zero. If none remain, stop. Insert new movements including portions, then update old ones by ID including reversal, amount, portion and balances. Fetch inserted IDs by I9. Insert tax details before assigning fetched IDs for journal preparation.

For each new movement assign its fetched ID. Handle withholding separately. For other types proceed only with nonzero savings control and interest expense IDs. Then O40 or O41 prepares entries. Another type at this point throws. Process reversals by O42. Submit all prepared journal rows together if any. A missing fetched row or failed batch interrupts the worker, which collects errors and throws. T4 describes the write boundary.

### O40 Book scheduled savings interest
Use the O31 split, choosing expense for cash and payable otherwise. Translate roles to the account's previously loaded IDs. Queue credit first then debit for each part in account currency. Unknown roles stop preparation. This path does not query branch closure.

### O41 Book a scheduled overdraft charge
Use O37's credit for every part. Queue that credit then a debit to overdraft portfolio control for a positive stored portion. Subtract it and queue the same credit then a savings control debit for any positive balance of the charge. These debits use the portion independently of the provisional debit. The credit choice uses accounting mode alone for absent, partial and full prior accrual.

### O42 Reverse in the scheduled job
For a reversed original interest or charge present in the old IDs but absent from the old reversed IDs, read I6 and queue an opposite for each matching row with original identifiers and amount, using the movement date. Other reversed movements have no general mirror step here. Reversed withholding instead sums signed amounts by ledger account for the transaction key and offsets each nonzero net.

### O43 Undo one movement
Find the account and movement. Reject missing, already reversed, disallowed transfer or client funding, nonmodifiable or inactive cases. Mark the original reversed and for a non-accrual reverse accruals from its date. Undo related withdrawal fees by I10. Repost affected earlier interest or recalculate, check holds and balances, save and run O25. The original remains recorded.

### O44 Reverse with an explicit row
Apply account, movement, owner, modification and transfer checks. For the selected movement create a reversal with charge links and undo the original. Recalculate or repost, enforce pivot and minimum balance checks, save account and flush new rows, then O25. Return the reversal ID. Separate reversal rows stay outside the journal selection.

### O45 Reverse a reference group
After the initial O44 lookup, read all rows by reference. Unless modification is allowed, reject client funding found in that group. Build all reversals and undo originals before the second loop recalculates for each. Flush together and return the last reversal ID. An empty group supplies no last reversal.

### O46 Adjust a deposit or withdrawal
Reject other types, reversed rows, transfer or client funding links, forbidden status or blocked direction. Snapshot IDs. Create payment details, undo the original and related fees, refresh totals, enter the same type with new date, amount, payment, reference and external ID and obtain its ID. Repost if either date precedes a posting, otherwise recalculate. Validate held funds and balances, reactivate as applicable, flush and run O25.

### O47 Undo a transfer
Read a transfer occurrence by ID. Refuse missing, reversed, inaccessible or unsupported cases. For a savings pair undo payer then receiver with transfer modification permitted and reverse the link. Loan-related rollback paths can instead select groups by account or transaction IDs and undo linked movements.

### O48 Close savings
The request checks links and interest conditions. When withdrawing the balance it passes the closing date, balance and payment into O11 without transfer. Group closure repeats across children. A rejected closure or withdrawal stops processing.

### O49 Settle an interoperability payment
The paying path releases an unreleased hold, saves its link and account, then calls O11. Receipt calls O10. Both supply the payment channel and transfer code with the accounting transfer flag off. A note can follow settlement.

### O50 Post a dividend
The dividend caller uses deposit handling with a dividend type and transfer off. It contributes a credit to O21. Both accounting modes debit payable dividends and credit savings control for the full amount.

### O51 Pay charges
Manual payment, due-charge processing and annual fees supply charge and account IDs. Charge payments change the balance used by O21. The payment path saves changes then passes the difference to O25. Withdrawal and overdraft fees can also be generated within O11. The processors handle fees, penalties and tax separately from the movement pairs.

### O52 Waive a charge
The waiver request loads the charge and account, applies the waiver and processes interest and saved changes through O25. A waiver itself has no credit or debit in O21.

### O53 Move office responsibility
Initiation, withdrawal of the move and acceptance save their own transaction types and submit account changes to O25. Rejection changes account state. These types have no balance direction in O21.

### O54 Place a hold
The hold request records a hold and reserves funds used in withdrawal validation. The daily walk excludes the hold from debit arithmetic and the negative balance fallback.

### O55 Release a hold
Read the hold, record the release and update reserved funds. Missing transaction stops the request. Release is excluded from credit arithmetic.

### O56 Change dormancy
Inactive and escheat processing snapshot, save and submit account changes. Dormant status has its own update. Escheat uses a savings control debit and escheat liability credit. A later deposit or withdrawal clears inactive or dormant substatus.

### O57 Fund a fixed deposit
Activation can transfer funds through O17. A fixed deposit request validates terms and owner, creates payment details and invokes full-history O10 with transfer off. Activation uses a separate difference submission for remaining changes.

### O58 Fund a recurring deposit
Activation can use O17. A deposit changes the deposit amount and runs O10 with full history and transfer off. When activation charges are due snapshot again, process charges and flush. Apply installments, maturity and arrears updates, then submit additional charge changes if due.

### O59 Withdraw from a term deposit
The deposit service supplies the selected account, amount, payment and fee choice to O11 with full history and transfer off. Its date, block and balance checks apply.

### O60 Post term interest
The deposit request calculates or posts for the selected type. Fixed and recurring maturity calculations create interest rows and can reverse and replace earlier postings. The posting service passes changes to direct accounting. Closure may transfer proceeds by O17 or withdraw them through O59. The interest job excludes matured accounts at O36.

### O61 Undo a fixed deposit movement
Fixed deposit undo rejects missing movements, restricted transfers and accounts that do not allow transactions. Active and matured accounts pass the status check. Undo the row, recalculate through today or repost to the maturity-adjusted date, test balance, flush and submit the difference.

### O62 Undo a recurring deposit movement
Recurring deposit undo rejects missing, restricted transfer or inactive cases. Undo the row, recalculate or repost through today, check balances, flush and submit the difference.

### O63 Delete an application
Read account and owner. Savings deletion requires submitted and pending approval. Delete notes then the account. The account's managed transaction collection cascades deletion and removes orphans. Deposit applications also reach account deletion. No journal booking is called by the savings deletion steps.

### O64 Maintain ledger accounts
Ledger creation supplies IDs for mappings. Edits load the account and restrict changes involving parents, existing transactions and disabling. Deletion rejects children, recorded transactions and product mappings before removal. These steps do not reassign stored movement journals.

### O65 Update journal balances
Scheduled or requested running balance processing reads journal activity and writes organization or office balance and audit fields by row. Account, side and booked amount remain in place.

### O66 Reverse a manual journal
A manual request takes unreversed manual rows by transaction key and refuses fewer than two. System savings entries are outside that selection.

### O67 Adjust a fixed deposit
Reject missing, reversed, wrong-type, transfer or blocked changes. Active and matured accounts pass the status check. Undo and re-enter the same direction. Use the original transaction date to decide whether to repost to the maturity-adjusted date or recalculate through today. Flush and submit changes through the deposit helper.

### O68 Adjust a recurring deposit
Check eligibility and blocks, undo the original and enter the replacement. Recalculate or post through today. For a deposit pass the original transaction to installment processing. Flush and submit the difference.

### O69 Collect mandatory savings
A collection sheet supplies a payment and account type. Persist a new payment first. Load a recurring deposit for O58 or a savings or current account for full-history O10. The latter snapshots IDs again after deposit and submits differences against that snapshot.

### O70 Mature a fixed deposit
The maturity job or close-of-business step updates maturity status. Skip reinvestment for an archived product. For applicable mature reinvestment or transfer instructions flush and book maturity interest before closing and refresh prior IDs. Load any reinvestment, activate, pay applicable activation charges, add them to the opening amount and deposit on maturity day. Finally flush and submit remaining changes.

### O71 Mature a recurring deposit
The maturity job or close-of-business step updates recurring maturity with the reversal option, flushes and submits changes through the deposit helper.

### O72 Pay a term account charge
Validate the charge request, process payment, recalculate or post interest, flush and submit changed movements. Validation errors stop before the final writes.

### O73 Waive a term account charge
Read account and charge, process waiver and interest effects, flush and submit changed movements.

## Identification

### I1 Accounts and owners
Account ID selects zero or one, sometimes also requiring deposit type. Missing or out-of-scope accounts stop scoped operations. Product and office are links by ID. The direct office lookup obtains a reference, which need not load the office immediately. Multiple account lock requests discard missing input values and repeated IDs and order the remaining keys.

### I2 Movement history
Account and movement IDs select at most one for corrections. The full history can be empty or contain many rows. Pivot queries select all from the cutoff inclusive, ordered by transaction date, creation and ID. Relaxation moves the cutoff back the configured days and uses the last live non-reversal by ID on exactly the preceding day if present. Without a pivot date the assembler loads all.

### I3 Earlier postings
Scan the selected list for the first unreversed, non-reversal interest or charge on the posting date. No match permits creation. O37's typed search further requires the matching direction. O34 counts all accruals and reversed accruals at the period end.

### I4 Transfer status
Occurrence ID selects at most one for undo. Chain lookup takes every unreversed occurrence with either savings end in the old IDs. For a repeated old ID keep the last pair. Follow until no replacement, rejecting revisited IDs. Funding lookup takes every matching client funding ID. The final count checks either savings end including reversed transfers and any positive count suffices.

### I5 Direct ledger route
Organization activity number selects a single link or raises a missing-activity error. Other roles select by product ID, savings family and role with payment, charge, reasons and classifications absent. For reference the additional query names only product, family, role and payment ID, including a missing payment ID. It does not specify the other exclusions. Use that result if present, otherwise the base. A missing final mapping is dereferenced. Single-result searches have no tie breaker for multiple matches. Each mapping points to one ledger ID.

### I6 Journals and closures
Zero to many unreversed nonmanual rows match the S-prefixed key alone. Direct reversal orders by row ID. The job reads them without specified order. For office closure take the row at that office's maximum closing date, if any, using a single-result query with no tie breaker.

### I7 Accrual candidates
The caller supplies active status, periodic accrual, cutoff and optional account ID. The displayed selection filters status, positive nominal savings rate, product accounting and closed and accrued-through dates absent or no later than cutoff. Its conditions do not use the supplied account ID. It joins mapping by product ID and role 18 or null without a product family condition. Zero to many results are ordered by account ID. O34 processes the returned list.

### I8 Job mappings
Join savings family 2 and product ID independently for each H4 role, requiring absent payment and charge for reference. Missing joined IDs read as zero. Multiple matches can produce several joined rows. The first row of an account supplies its ledger IDs and version. Repeated adjacent transaction IDs share movement data. Sorting names account, transaction date, creation fields and movement ID, with no mapping preference.

### I9 Job inserts
Read all movements with a reference in the generated list. Index by reference alone, retaining the last row returned for each. No match leaves no fetched object for the ID assignment.

### I10 Fee companions and bulk reversal
A reference lookup can return many rows. O45 uses the returned list. O43 and O46 filter to the same account and live withdrawal or overdraft fees. Without a reference the fee lookup tries exactly the next ID in the same account and takes a live withdrawal fee if present.

## Together

### T1 Direct writes
O10–O12, O14–O24, O43–O62 and O67–O73 can reach the same account. O21–O33 and O35 execute as steps of the caller when invoked there. Transactional savings writes and journal creation participate in the enclosing transaction. Flushing sends changes to storage before completion. A propagated runtime failure under that boundary rolls back its changes including earlier pairs. Full-history reads can overlap. A versioned account update can reject a stale writer. A movement save or journal insert alone has no account version comparison in its own lookup. For methods without their own boundary the surrounding caller determines how much is undone.

### T2 Pivot locking
O10–O12, O22–O23 and pivot corrections can lock the account for writing and then the selected movements. Conflicting locking requests wait or receive a database error. A later successful reader works from rows returned by those queries. Full-history lookup does not request those locks. O36 reads separately.

### T3 Two accounts
O16 and O17 acquire write locks in ascending ID order before the two savings legs. They read versions again and throw on disagreement. A later overlapping transfer follows the same order. O17 can receive objects read before the locks. O47 takes the linked movements through undo without this pair-lock step.

### T4 Scheduled workers
O36 can overlap O37–O42 and T1. The account and mapping reads precede the worker transaction. O37–O42 share a worker transaction requesting read uncommitted and rollback on exceptions. O39's conditional summary write precedes movement writes. A later worker with the old version and zero affected rows skips that account. The remaining movement updates use only movement IDs. Other workers can finish separately. An error collected by the job does not itself roll back a different worker's completed transaction.

### T5 Repetition
A fresh O23 or O37 uses I3. A fresh O25 uses its caller's ID sets. Neither O26 nor O33 checks for an earlier execution of the same booking instruction. A mirror is itself a nonmanual unreversed row. O42 tests prior reversal membership. The job retry annotation applies to the worker, whose result list is an instance field and whose inputs have already been read. A later scheduled run loads accounts again.

### T6 Independent changes
O1–O9, O63–O66 can run alongside account work. O25 reads closure once and O26 looks up each side separately with automatic flushing deferred for mapping reads. O36 carries earlier selections into O40 and O41. These steps request no common write lock on mappings, closure and journal. O65 updates balance columns independently. O66 selects manual rows only.

### T7 Related records
O25 reads transfer links before booking and again afterward. O47 can also act on the links. No lock on the entire chain is expressed by I4. O34 loads candidates before per-account job transactions, so one account can finish even when another fails. Close-of-business accrual uses its surrounding transaction instead. O13 catches errors per row while O15 runs its child loop in one transaction.

## Relied on

### R1 Storage and transaction managers
The database selection distinguishes MySQL and PostgreSQL. The connection defaults specify PostgreSQL and read committed with overrides. The account lock documentation also describes MariaDB and repeatable read. At read committed it describes fresh statement snapshots. At repeatable read it describes current locking reads and an older ordinary view on MySQL and MariaDB without snapshot isolation. T3 compares the two. T4 requests read uncommitted through the separate connection manager. The annotations specify participation, rollback and fresh per-account units as described in T1–T4 and T7. I found no local driver guarantee about actual isolation substitution, waiting duration, batch counts or rollback outside those units.

### R2 Identity and persistence
The initial tenant schema declares generated numeric keys, decimal amounts and separate journal and movement records. Both database choices use the account version and persistence annotations for managed saves and collection removal. T4 supplies its own version comparison and bypasses managed saves. I found no promise of unique random references, one journal pair per key, deterministic selection among duplicate routes or exclusion of other database writers. I5 relies on single-result repository behavior. The sources here do not specify provider behavior for every ambiguous result.

### R3 Money and time
Both paths use currency decimal places and a rounding mode for account money. The direct movement calculation uses 16 significant digits, manual posting and the worker request ten significant digits, and the calculation request uses fifteen. Pair construction uses stored decimal amounts and subtraction. Business date, financial year, period-end convention and pivot settings are supplied by the runtime. I found no single clock snapshot spanning page reads, recalculation and audit writes or conversion between transfer currencies.

### R4 Scheduling and callers
The default worker and task definitions have prototype scope. Tasks install and clear the caller's context. Retry settings default to three attempts with one second initial wait and exponential backoff for listed concurrency and optimistic locking exceptions. O37 collects failures into a job exception. I found no promise that every wrapped error qualifies, that retries reload inputs or that independent jobs are mutually exclusive. O25 relies on caller snapshots and transfer flags. O37 relies on the loaded accounting choice and IDs. Neither has an outside assertion of how much interest is outstanding. No separate database-specific behavior for these callers appears in the sources read.


## Where read

- F1 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/resources/db/changelog/tenant/parts/0001_initial_schema.xml`
- F2 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/resources/application.properties`
- F3 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/producttoaccountmapping/domain/ProductToGLAccountMappingRepository.java`
- F4 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/domain/AccountTransferRepository.java`
- F5 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/producttoaccountmapping/service/SavingsProductToGLAccountMappingHelper.java`
- F6 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/producttoaccountmapping/service/ProductToGLAccountMappingHelper.java`
- F7 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/SavingsAccountTransfersServiceImpl.java`
- F8 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersReadPlatformServiceImpl.java`
- F9 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/StandingInstructionExecutionServiceImpl.java`
- F10 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/glaccount/service/GLAccountWritePlatformServiceJpaRepositoryImpl.java`
- F11 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/cob/savings/AddAccrualForSavingsBusinessStep.java`
- F12 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/cob/savings/UpdateDepositMaturityDetailsBusinessStep.java`
- F13 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/cob/savings/PostInterestForSavingsBusinessStep.java`
- F14 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/financialactivityaccount/domain/FinancialActivityAccountRepositoryWrapper.java`
- F15 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/financialactivityaccount/service/FinancialActivityAccountWritePlatformServiceImpl.java`
- F16 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/journalentry/domain/JournalEntry.java`
- F17 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/journalentry/domain/JournalEntryRepository.java`
- F18 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/journalentry/data/SavingsTransactionDTO.java`
- F19 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/closure/domain/GLClosureRepository.java`
- F20 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-accounting/src/main/java/org/apache/fineract/accounting/closure/service/GLClosureWritePlatformServiceJpaRepositoryImpl.java`
- F21 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepositoryWrapper.java`
- F22 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountTransactionDataComparator.java`
- F23 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsProduct.java`
- F24 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/FixedDepositAccount.java`
- F25 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java`
- F26 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/RecurringDepositAccount.java`
- F27 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepository.java`
- F28 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountTransactionRepository.java`
- F29 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountTransactionComparator.java`
- F30 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountTransaction.java`
- F31 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java`
- F32 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountInterestPostingServiceImpl.java`
- F33 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPosterTask.java`
- F34 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountInterestCalculationServiceImpl.java`
- F35 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/organisation/monetary/domain/Money.java`
- F36 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountPostInterestServiceImpl.java`
- F37 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/accounting/common/SavingsInterestPostingLegs.java`
- F38 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/accounting/common/AccountingConstants.java`
- F39 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/jobs/addaccrualtransactionforsavings/AddAccrualTransactionForSavingsTasklet.java`
- F40 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/infrastructure/core/service/database/DatabaseType.java`
- F41 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/portfolio/savings/SavingsAccountTransactionType.java`
- F42 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/portfolio/savings/data/SavingsAccountTransactionData.java`
- F43 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/portfolio/savings/data/SavingsAccountTransactionEnumData.java`
- F44 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/portfolio/savings/data/SavingsAccountData.java`
- F45 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/jobs/transferfeechargeforloans/TransferFeeChargeForLoansTasklet.java`
- F46 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/infrastructure/bulkimport/importhandler/savings/SavingsTransactionImportHandler.java`
- F47 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/guarantor/service/GuarantorDomainServiceImpl.java`
- F48 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/productaccountmapping/service/ProductToGLAccountMappingWritePlatformServiceImpl.java`
- F49 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorForSavingsFactory.java`
- F50 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/JournalEntryWritePlatformServiceImpl.java`
- F51 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/CashBasedAccountingProcessorForSavings.java`
- F52 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccountingProcessorHelperImpl.java`
- F53 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/JournalEntryRunningBalanceUpdateServiceImpl.java`
- F54 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccrualBasedAccountingProcessorForSavings.java`
- F55 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/interoperation/service/InteropServiceImpl.java`
- F56 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java`
- F57 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/DepositAccountDomainServiceJpa.java`
- F58 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountAssembler.java`
- F59 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountTransactionWritePlatformService.java`
- F60 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/RecurringDepositAccountWritePlatformService.java`
- F61 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java`
- F62 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingAccountMapperForInterestPosting.java`
- F63 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsProductWritePlatformServiceJpaRepositoryImpl.java`
- F64 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/FixedDepositAccountWritePlatformService.java`
- F65 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/ClientChargeSavingsFundingServiceImpl.java`
- F66 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java`
- F67 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccrualWritePlatformServiceImpl.java`
- F68 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountReadPlatformServiceImpl.java`
- F69 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountClosureWritePlatformService.java`
- F70 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountWriteHelper.java`
- F71 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountInterestPostingReadServiceImpl.java`
- F72 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountTransactionReadServiceImpl.java`
- F73 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositApplicationProcessWritePlatformServiceJpaRepositoryImpl.java`
- F74 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/DepositAccountWritePlatformServiceJpaRepositoryImpl.java`
- F75 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/starter/SavingsConfiguration.java`
- F76 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanDisbursementWritePlatformServiceImpl.java`
- F77 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/jobs/transferinteresttosavings/TransferInterestToSavingsTasklet.java`
- F78 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanChargePaymentWritePlatformService.java`
- F79 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/jobs/postinterestforsavings/PostInterestForSavingTasklet.java`
- F80 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/jobs/updatedepositsaccountmaturitydetails/UpdateDepositsAccountMaturityDetailsTasklet.java`
- F81 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java`
- F82 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/collectionsheet/service/CollectionSheetWritePlatformServiceJpaRepositoryImpl.java`
- F83 `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/client/domain/ClientTransactionRepository.java`

- **H1** F25 lines 140, 308-318, 681-687, 1707-1728, 1829-1834 · F23 lines 151, 481-484, 617-636 · F58 lines 350-418
- **H2** F30 lines 71-137, 396-402, 473-486, 707-721, 873-886 · F41 lines 36-54, 180-187 · F43 lines 59-89, 108-115 · F1 lines 3838-3862
- **H3** F67 lines 148-215 · F32 lines 83-112, 331-363 · F61 lines 809-824 · F54 lines 261-274
- **H4** F38 lines 269-278, 313-326, 440 · F1 lines 99-109, 178-188 · F20 lines 60-120 · F3 lines 30-39
- **H5** F81 lines 154-164, 540-569 · F4 lines 46-47 · F83 lines 34-35 · F25 lines 797-815, 1701-1756
- **H6** F1 lines 112-175 · F16 lines 45-107 · F52 lines 101, 963-978, 1077-1094 · F31 lines 64, 315-332
- **H7** F31 lines 66-100, 339-453 · F44 lines 145-146, 287-298, 939-947 · F61 lines 776-824
- **O1** F63 lines 90-115 · F48 lines 250-349
- **O2** F23 lines 481-484 · F63 lines 155-180 · F48 lines 432-455 · F5 lines 200-312
- **O3** F6 lines 364-425 · F3 lines 45-47
- **O4** F63 lines 201-213
- **O5** F15 lines 54-91
- **O6** F15 lines 93-130, 155-177
- **O7** F15 lines 132-154
- **O8** F20 lines 60-102
- **O9** F20 lines 106-120
- **O10** F61 lines 363-433 · F56 lines 176-255 · F25 lines 862-948, 3637-3658
- **O11** F61 lines 437-502 · F56 lines 100-173 · F25 lines 989-1087, 1236-1288, 3637-3658
- **O12** F61 lines 503-568 · F25 lines 1053-1055, 1266-1285, 1360-1371 · F56 lines 153-172
- **O13** F46 lines 182-210
- **O14** F61 lines 183-275 · F66 lines 657-681
- **O15** F61 lines 277-345, 395-414
- **O16** F81 lines 105-165
- **O17** F81 lines 330-335, 403-445 · F9 lines 61 · F77 lines 50 · F57 lines 239, 320, 408, 498, 556 · F64 lines 133 · F60 lines 145
- **O18** F81 lines 166-202, 331-402 · F78 lines 184 · F45 lines 119 · F47 lines 269
- **O19** F81 lines 203-237, 447-492, 631-675 · F76 lines 365, 400, 711, 845
- **O20** F65 lines 57-72 · F83 lines 34-35
- **O21** F25 lines 681-687, 724-848, 1214-1234 · F34 lines 57-67 · F29 lines 30-42 · F30 lines 396-402, 473-475, 673-678 · F56 lines 137-145, 231-243
- **O22** F61 lines 594-628
- **O23** F61 lines 638-744 · F36 lines 45-178 · F25 lines 525-549, 658-660
- **O24** F13 lines 35-42 · F61 lines 690-743
- **O25** F56 lines 298-316 · F25 lines 1701-1744 · F30 lines 707-721 · F7 lines 44-131 · F52 lines 230-307, 581-594, 918-920 · F50 lines 448-465 · F49 lines 36-48 · F51 lines 44-69 · F54 lines 45-70 · F57 lines 594-602 · F70 lines 108-110
- **O26** F52 lines 477-490, 613-620, 963-978, 1077-1094, 1329-1359, 1409-1414, 1510-1512
- **O27** F18 lines 46-52 · F51 lines 93-130 · F54 lines 97-135
- **O28** F51 lines 93-104, 120-124 · F54 lines 97-109, 125-129
- **O29** F51 lines 69-92, 139-149 · F54 lines 70-95, 145-155
- **O30** F51 lines 69-81, 139-143 · F54 lines 70-83, 145-149
- **O31** F37 lines 43-66 · F51 lines 157-163 · F54 lines 163-169
- **O32** F51 lines 233-246 · F54 lines 261-274 · F18 lines 46-52
- **O33** F52 lines 499-511 · F17 lines 33-34
- **O34** F39 lines 48 · F11 lines 41 · F67 lines 76-215 · F25 lines 689-692
- **O35** F54 lines 171-190 · F25 lines 2178-2199, 3637-3658
- **O36** F79 lines 77-151 · F71 lines 44-69 · F62 lines 131-176, 196-234, 391-437 · F58 lines 396-418
- **O37** F61 lines 769-824 · F32 lines 60-199, 258-270, 331-378, 644-667 · F44 lines 992-994 · F31 lines 82-114
- **O38** F32 lines 460-466, 535-603 · F22 lines 28-40 · F42 lines 304-312, 395-401, 544-549
- **O39** F31 lines 82-114, 123-177, 246-256, 339-453, 457-507
- **O40** F31 lines 141-153, 179-189, 208-215, 315-332 · F37 lines 43-66
- **O41** F31 lines 154-156, 193-215 · F61 lines 809-824
- **O42** F31 lines 165-175, 251-313 · F42 lines 708-710
- **O43** F61 lines 888-956, 1086-1101 · F25 lines 2178-2203 · F30 lines 617-631
- **O44** F61 lines 827-883 · F56 lines 320-377 · F25 lines 2240-2251, 1731-1739
- **O45** F61 lines 859-878 · F56 lines 336-377 · F28 lines 57
- **O46** F61 lines 967-1071
- **O47** F81 lines 253-327, 540-590
- **O48** F61 lines 1130-1236
- **O49** F55 lines 439-461
- **O50** F56 lines 266-275 · F41 lines 43 · F51 lines 132-137 · F54 lines 137-142
- **O51** F61 lines 572-593, 1594-1807 · F25 lines 1064-1086 · F51 lines 165-199 · F54 lines 192-208
- **O52** F61 lines 1500-1560 · F41 lines 41
- **O53** F61 lines 1239-1336 · F41 lines 45-48
- **O54** F61 lines 2120-2167 · F41 lines 180-187 · F25 lines 781-783
- **O55** F61 lines 2168-2215 · F41 lines 180-187
- **O56** F61 lines 2002-2031 · F25 lines 921-924, 1074-1077 · F51 lines 151-155 · F54 lines 157-161
- **O57** F64 lines 93-205 · F57 lines 103-112 · F70 lines 108-110
- **O58** F60 lines 106-194, 240-269 · F57 lines 116-145
- **O59** F59 lines 93-115 · F57 lines 90-101
- **O60** F59 lines 127-188 · F24 lines 466-517 · F26 lines 613-665 · F57 lines 176-243, 256-322, 341-422, 461-568 · F71 lines 48-54
- **O61** F64 lines 211-271, 277-373 · F70 lines 108-110
- **O62** F60 lines 270-336, 347-444 · F70 lines 108-110
- **O63** F66 lines 384-404 · F73 lines 599 · F25 lines 308-309 · F21 lines 197-205
- **O64** F10 lines 75-210
- **O65** F53 lines 76-90, 164-169, 212-215
- **O66** F50 lines 330-343 · F17 lines 30-34
- **O67** F64 lines 277-373
- **O68** F60 lines 347-444
- **O69** F82 lines 180 · F74 lines 144-145 · F59 lines 335-359 · F57 lines 150-161
- **O70** F80 lines 63 · F12 lines 42 · F69 lines 213-267
- **O71** F69 lines 262-267 · F26 lines 613-665
- **O72** F59 lines 246-332
- **O73** F59 lines 192-235
- **I1** F21 lines 65-69, 89-136 · F25 lines 1707-1717 · F52 lines 918-920
- **I2** F28 lines 37-57 · F58 lines 350-391
- **I3** F25 lines 525-549, 689-692 · F32 lines 98-112, 644-667 · F67 lines 185-207
- **I4** F4 lines 46-47 · F7 lines 44-131 · F83 lines 34-35 · F8 lines 256-266 · F81 lines 540-552
- **I5** F52 lines 1334-1359, 1412-1414 · F3 lines 30-39 · F14 lines 45-50
- **I6** F17 lines 30-34 · F31 lines 258-277 · F19 lines 28-29
- **I7** F68 lines 377-383 · F21 lines 238-241 · F27 lines 92-112 · F67 lines 98-125
- **I8** F62 lines 140-174, 196-242, 391-445 · F71 lines 51-65
- **I9** F72 lines 47-57 · F31 lines 134-137, 381-396, 439-453
- **I10** F28 lines 37-39, 57 · F61 lines 859-875, 1086-1101
- **T1** F25 lines 140, 308-309 · F56 lines 91-108, 158-165, 176-201, 243-252, 310-320 · F61 lines 363-365, 437-439, 503-505, 594-596, 638-639, 690-694, 826-834 · F50 lines 448-465
- **T2** F27 lines 43-58 · F21 lines 105-125 · F28 lines 44-55 · F58 lines 350-391
- **T3** F81 lines 105-165, 330-335, 403-445, 540-569 · F21 lines 73-103
- **T4** F79 lines 77-151 · F33 lines 44-59 · F31 lines 75-114, 412-453, 497-506
- **T5** F75 lines 582-598 · F31 lines 71-120, 246-277 · F25 lines 1730-1744 · F52 lines 499-511, 613-620 · F17 lines 33-34
- **T6** F52 lines 581-594, 613-620, 1329-1359, 1409-1414 · F31 lines 141-156 · F53 lines 164-169, 212-215 · F17 lines 30-34
- **T7** F7 lines 44-92 · F4 lines 46-47 · F67 lines 76-106 · F46 lines 182-205 · F61 lines 277-289
- **R1** F40 lines 21-33 · F2 lines 526-540 · F21 lines 73-103 · F31 lines 75-84 · F67 lines 76-88 · F50 lines 448-465
- **R2** F1 lines 99-188, 3838-3862 · F25 lines 140, 308-309 · F31 lines 381-448, 497-506 · F3 lines 30-39
- **R3** F35 lines 52, 102-114 · F56 lines 133-145, 229-240 · F61 lines 612-619, 714-724, 782-792 · F71 lines 46-65 · F81 lines 150, 420
- **R4** F75 lines 582-598 · F33 lines 44-59 · F2 lines 621-625 · F31 lines 82-120 · F52 lines 235-251, 295-305 · F61 lines 809-824

### Limits of the reading

I traced the production savings and accounting paths described above. I did not follow every command authorization, approval, message consumer, event listener, report, external integration, loan or share operation, or every caller of generic persistence. I did not trace every period formula, product validation, tax calculation, term closure variant, migration, startup or recovery script. I could not establish deployed database and driver behavior, effective runtime settings, surrounding transaction boundaries for every unannotated caller, the result of binding the unused account parameter in I7, or what other writers operate outside this snapshot. I did not run the application or tests.
