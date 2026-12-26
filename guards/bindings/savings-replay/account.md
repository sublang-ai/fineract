## Held

### H1 Savings account
One tenant's account has an internal number identifying the record, an account number, external identifier, owner, office, product, currency, version, status, restrictions, activation and lock-in dates. The account carries its own rates, minimum and enforcement switch, overdraft permission and limit, lien permission and ceiling, charges and transfer fee choice. With neither minimum enforcement nor overdraft the spending floor is zero. An allowed overdraft subtracts its limit from the floor even with zero interest.

### H2 Book and opening amounts
One summary belongs to H1. It holds book balance (initially zero), deposit, withdrawal, withdrawal fee, annual fee, other fee and penalty totals, earned and posted interest, overdraft interest, withheld tax, last calculation date and posted-through date. Waiver totals and the opening amount used for pivot calculation live in memory. The latter starts at zero. The dates and individual saved row balances survive a reload.

### H3 Dated entries
An entry has its own identifier after insertion, an account, office, transaction date, optional time and offset, creation and submission dates, amount, kind, payment details, optional unique external identifier and possibly a shared reference. Deposit (1) credits, withdrawal (2), withdrawal fee (4), annual fee (5) and charge payment (7) debit. Hold (20) and release (21) are excluded from money movements. Reversed and reversal are independent flags. A reversal can carry an original identifier. A replacement is another entry. The account also keeps temporary original and replacement pairs. Each row can carry running balance, overdraft portion, end date, day count and accumulated balance. Monetary columns here are mapped with 19 digits including six decimal places.

### H4 Histories and settings
The account has an ordered collection of all entries and a separate initially empty working list for pivot processing. Both can refer to the same entry. A posting job uses separate copies of account, version, summary and rows. The tenant's backdating permission selects full history when enabled and pivot processing when disabled. A separate switch and number of days extend the window. A missing number gives zero. Some callers supply the mode directly.

### H5 Paid charges
Each account charge has an identity, kind, fee or penalty classification, active state, amount, payment and waiver history for its cycle, due date and outstanding amount. Withdrawal rules can specify payment type, free count, frequency and reset date. A payment link connects an entry and charge with an amount. One entry can have several links.

### H6 Reservations
Two separate account amounts hold savings reservations and other funds held, including guarantees. Missing amounts read as zero on the account. A savings hold can carry a reason, lien flag and release identifier. A release has its own row. Guarantee holds and releases have their own dated records with amount, direction, reversal state and funding links. Available balance is calculated for display or spending. It is also carried in a job's summary copy.

### H7 Work identity
A command has an action, target, user, request key, saved identity and result. A posting worker receives a group of account copies, tenant context and pivot choice. A transfer can identify related entries by payment routing code and receipt. These identities are separate from the order of dated entries.

## Operations

### O1 Accept a command
Resolve the request key or recover it from the saved command, run the previous-processing check, authenticate and create or reuse the command record. Run the selected handler and record its result in a transaction. Approval rollback can leave a recorded command result without the savings changes. The following operations describe changes in processing order. A refusal before changes leaves the account as read. A later exception stops the remaining steps. T1 and T6 describe which changes survive.

### O2 Load full history
For a full request find the account, load related collections and, on a scoped request, test office access. Missing account or denied access stops processing. Use the account's entries including both kinds of reversal. Full calculation starts at zero regardless of the previous summary.

### O3 Load pivot history
Lock and read the account, then apply any scope test. Without a posted-through date load all account entries. With a date and no extension load entries on or after it. Neither branch sets a new opening amount. With an extension subtract the configured days, load rows from that day inclusive and, if present, set the first row's account calculation start to that day. Separately read live rows on exactly the preceding day and take the last running balance by identifier if present. Append the selected rows to the working list. An empty selection adds nothing. Reusing this account instance retains earlier list contents and any opening amount not reassigned.

### O4 Replay from zero
The calculation request or a posting operation takes a sorted copy of O2. Start at zero. For each reversed original or reversal clear running and accumulated balances, end date and day count and continue without changing the running sum. Otherwise add a deposit, subtract a withdrawal or fee by kind, or carry the amount forward for a reservation. Assign that running sum to the row. Compute the part covering a previous negative balance for a credit, the debit amount when already negative, or the remaining deficit when the portion is empty and the row is not a hold. With both interest calculations off write the portion directly. Process all supplied dates even when a calculation end date was supplied. Finish with O6 then O7.

### O5 Replay from a pivot
Take a sorted copy of O3 and start at the working opening amount converted to account currency. Perform O4's row steps on each occurrence in that copy. Earlier rows outside the list are untouched. Run O6 then O8. Neither replay consults the original identifier or pairs to collapse entries. Each occurrence passing both flag tests participates.

### O6 Set daily amounts
Walk backwards starting with the requested end date. Skip reversed rows, reversals and live interest postings. For each other row, including a hold, store the later of the row date and supplied end when the supplied end precedes the row. Compute inclusive days using the supplied end itself and multiply running balance by those days. Pass the day before this row to the next iteration. This walk leaves book totals alone.

### O7 Refresh full totals
Read the supplied collection separately for each category. Exclude reversed rows and reversals. Sum deposits, withdrawals, posted interest, withdrawal fees, annual fees, linked paid fees, linked penalties, waivers, overdraft interest and tax. For an ordinary charge payment use the first link's classification and the whole transaction amount. Without a qualifying link neither linked total receives it. Zero category sums become absent. Write the categories and book amount from deposits plus posted interest less withdrawals, the four paid charge categories, overdraft interest and tax. Keep waivers apart. Take the last qualifying interest date encountered scanning backwards, retaining the previous date if none. This calculation reads amounts independently of row running balances and leaves both hold totals alone.

### O8 Refresh pivot totals
Read deposits and withdrawals from the working list, scan backwards for posted interest, overdraft interest and tax, then total the four paid categories as in O7. Set book to the opening plus deposits and interest less withdrawals, paid charges, tax and overdraft interest. Replace deposit, withdrawal and interest and tax totals from this list. Update the posting date only when found. Leave fee, penalty, waiver and reservation totals as held.

### O9 Apply one pivot movement
When adding a row in pivot mode skip reversal records and use the kind and live flag. Add a deposit to its total and book or add a withdrawal to its total and subtract it from book. A withdrawal or annual fee increases its own total and the general fee total and reduces book once. A linked charge payment increases the corresponding fee or penalty total and reduces book. A waiver changes waiver totals. Holds and releases do nothing here. O8 can subsequently replace the book and movement totals.

### O10 Calculate on request
Load O2 or O3, require an active owner, remember existing and reversed identifiers and run O4 or O5 through the business date. With both rates off there are no interest periods and the summary still refreshes. Save pivot rows explicitly when used, flush the account and book journal changes. Return the account identifier.

### O11 Post on request
For a specified posting day require a date within the account lifetime through today and no earlier than the entries examined. The posting service invoked by the command enters calculation only for a positive savings rate or enabled positive overdraft rate. At zero rates it skips that work. Close-of-business posting passes full mode to the same rate test. Movement callers invoking posting directly for an earlier period first run O4 or O5 and return when there are no periods.

### O12 Deposit
Validate the input and owner, load the selected account and enforce credit and account restrictions, permitted account type, active state, activation, business, transfer and pivot dates. Remember prior identifiers. Create a dated credit and shared reference, undo applicable accruals, append to the selected history, clear inactive or dormant substatus and apply O9 in pivot mode. Run O11's internal posting path for a date before the last posting period, otherwise calculate directly. Flush the credit for its identifier, flush any pivot entries, flush the account and book journal changes. The command saves its external identifier, updates any monitored parent amount and records any note. Return the credit identifier.

### O13 Withdraw
Read payment details, account and dates. Apply the debit equivalents of O12's restrictions and reject a locked withdrawal date. Append the debit before O15, clear inactive or dormant substatus and use O9 or, when testing for a new overdraft fee, O7. A transition into overdraft can add a charge. Run posting or calculation as in O12, then O16. Flush the withdrawal, then any pivot rows, save the account and book journals. Save external identification, subtract the withdrawal from any monitored parent and record any note. Return the withdrawal identifier.

### O14 Force a withdrawal
The separate request follows O13 with the force flag on the request and debit. O16 uses the tenant switch and signed limit. A positive configured limit is negated. Without permission or a limit the exception to the floor does not apply.

### O15 Charge for withdrawal
For each active withdrawal fee test any payment type restriction. A free allowance can advance the count or reset the period and suppress payment. Once exhausted the count branch pays in full-history mode. The ordinary branch uses the caller's mode. Compute the fee from the withdrawal, pay the outstanding amount through O17 and share the withdrawal reference. An applicable overdraft fee also uses a charge payment and shared reference.

### O16 Test spending
Recompute live credits and debits in order from zero or the opening. Apply separate guarantee holds and releases through each movement date since the last date. Test eligible debits against the adjusted floor unless exempt. With overdraft test withdrawals on their dates and the final amount. A forced row or current forced request can pass within O14's limit. Finally test a positive savings reservation against the closing amount, adding the floor to the reservation when enforced. Insufficiency throws before the withdrawal is saved. This pass assigns no row balances.

### O17 Record a charge payment
Update the charge's paid state. Choose a withdrawal fee, annual fee or general charge entry, attach any tax breakdown and add the payment link. Append to full history or append to the pivot list and apply O9. This step leaves replay and saving to the caller.

### O18 Pay a charge on demand
Find the account through the charge. Check access, blocks and applicable holiday and working-day restrictions. Use full history. Read the last live entry through the requested day. Without overdraft refuse if absent or its running amount cannot cover payment. Remember prior identifiers, apply O17, post for a prior period or calculate, run O19, flush the payment, flush the account and book journals. Save any note.

### O19 Test a correction or charge
Scan sorted rows from the chosen opening, apply live movements and dated guarantee adjustments and test eligible balances. Refuse a negative balance under the ordinary floor. With overdraft test applicable unforced withdrawals and the final floor. This variant has no final savings reservation test. It changes no amounts.

### O20 Collect due charges by identifier
The scheduled call starts a separate transaction, finds the account charge and pays one outstanding instalment through O18's internal payment steps on today's business date if due strictly before today. Return the next date if still due, otherwise no date. The automatic route omits the command's block and calendar tests.

### O21 Collect due charges at close of business
Require the charge to belong to the very account supplied. At the start of each further iteration while overdue and unpaid, require the due date to be later than the last paid due date. Stop on insufficient preliminary balance, retaining earlier payments in the unit. Otherwise pay today's outstanding amount as in O20. A later validation error or stationary date throws.

### O22 Collect annual fees by identifier
The scheduled call loads the charge and repeatedly pays its stated amount as of each due date strictly before today using full history and O18's internal payment steps. Return the charge identifier after the loop. A failed payment interrupts the call.

### O23 Collect annual fees at close of business
Use O21's identity and affordability tests. Check progress against the last paid due date only when the next annual due date is still before today. Use that date and the annual amount for payment. Return on insufficient preliminary balance or when no earlier date remains.

### O24 Put money on hold
Load the scoped account, read current book and require an active owner and account, positive amount, reason and date no earlier than the last selected row. Apply the lien permission and ceiling tests or the applicable withdrawal and overdraft tests. Create a hold, assign external identity, increase the savings reservation, copy book to the row and store the reason. Test the pivot date, flush the row, save any pivot list and flush the account. Return the row identifier without a replay.

### O25 Release a hold
Read the specified row first, clear its reason and reject an existing release link or inactive account. Build a business-day release copying the source amount, payment, reversed state, lien and reference. Load the scoped account, check owner, copy book to the release and test its date. Subtract its amount from the reservation, flush the release and set its identifier on the source. Save the pivot list or append to full history and save the account. Return the new identifier. The assembly test uses the release link and active status without a separate kind test.

### O26 Undo an entry
Load full history, remember identifiers, find the account's row and test the date, modification permission, active status and transfer or client-funding restrictions. An authorized related operation can use the internal route. Reject an already reversed row, forbidden transfer kind or activity before owner transfer. Mark the original reversed, reverse applicable accruals and undo linked payments or waivers. For recurring charges read later payments and waivers by I4, testing that they are not reversed without excluding reversal records and refuse an undo belonging to an earlier cycle or blocked by later activity. For withdrawals do O27. Check the owner, calculate or repost in full mode, run O19, reconsider closed status, flush the account and book journals. Return the account identifier. This route adds no separate reversal and makes no savings reservation adjustment.

### O27 Undo associated fees
With a shared reference, collect matching rows and undo every qualifying unreversed withdrawal or overdraft fee on this account. Without one, try only the next numeric identifier on the account and undo an unreversed withdrawal fee there. No match leaves the other entries alone.

### O28 Reverse one entry
Load the selected history and target. Check owner, active state, modification and funding restrictions. Copy the target as a reversal with its own reversed flag off, original identifier and payment links. Apply O26's original and charge reversal steps to the supplied row. Recalculate or repost, then test the date and refreshed book against the ordinary floor when overdraft is off and against positive savings reservations. Reconsider account status. Save the account, flush the separate reversal and pivot entries together and book journals. The separate reversal is prepared outside the replay list. Return its identifier.

### O29 Reverse a reference group
Start as O28 but fetch all rows sharing the target reference and test client funding restrictions for the group. Prepare copies and undo originals for the whole list first. For each target then run O28's calculation and validation on the initiating account. Save once and return the last reversal identifier. A refusal interrupts the group. The reference query itself has no account predicate or ordering.

### O30 Adjust a deposit
Read the old entry first. Require an unreversed deposit or withdrawal, no transfer or client funding, a modifiable active account and valid replacement details. For a deposit, load full history, undo the old row, run O27 and O7, append a new deposit with new reference and requested date and amount, assign external identity and flush it. If either date precedes the last posting period use internal posting, otherwise calculate. Run O19, reconsider status, flush and book journals. Return the new identifier.

### O31 Adjust a withdrawal
Follow O30 for an eligible withdrawal. After undoing the original and associated fees and refreshing the full totals, append a new withdrawal with automatic fees enabled. Flush the new debit before recalculating, validating and saving as in O30. These adjustment requests do not accept a paid fee as their target. A later fee payment uses O17.

### O32 Waive a charge
Read the charge and its account, test access, load the configured history and remember identifiers. Record the waiver and its link, post or calculate, run O19, save pivot rows if applicable, flush and book journals. The waiver itself carries no debit.

### O33 Inactivate a recurring charge
Reject an ineligible charge or dues that preclude inactivation. For overpayment repeatedly select the highest identified unreversed general payment for this charge and invoke O26, rereading the charge state after each. Then mark it inactive. The selection returns no row for an empty set and the caller uses the selected identifier directly.

### O34 Add a charge
The command builds an account charge from its definition and request, applies withdrawal and free-payment settings and due-date calendar checks, attaches it, saves it and flushes the account. A rejected definition or date stops the addition. This alone does not replay entries.

### O35 Edit a charge
The command loads the existing charge, processes requested changes, checks its due date against holiday and working-day settings and flushes the charge on acceptance. Existing running balances are not rewritten by this save.

### O36 Remove a charge
Load the scoped account and specified charge, check owner and refuse closed, active or approved accounts. Otherwise remove the charge from the collection and flush the account.

### O37 Activate
On activation a positive opening deposit uses the deposit path dated at activation. Advance charge dates and pay activation charges through O17 in full mode. When any apply, run full calculation or internal posting. Test balances with O19. The opening deposit is an entry in the history.

### O38 Close
Reject an active loan link, blocked account or positive savings reservation. When closing-day posting is requested require the corresponding posting. With the withdrawal option and positive book, withdraw that book amount in full mode without a withdrawal fee. Require a zero remaining book and a closure date from activation through today, no earlier than the last entry or owner transfer, and save changes and any note. A refused closure interrupts the command.

### O39 Mark inactive
The dormancy job or daily processing loads full history, sets inactive status, calculates each active inactivity charge from book and pays it today. Replay from zero, refresh full totals, flush and book journals.

### O40 Mark dormant
The dormancy path loads full history, changes substatus and flushes without recalculation.

### O41 Escheat
The dormancy path sets closed and escheated status, business date and system user. If book is positive append an escheat row. The movement classifier excludes this kind from debits. Replay from zero, refresh full totals, flush and book journals.

### O42 Delete an application
Require an active owner and a submitted application pending approval. Delete account notes, then delete the account through the cascading relationship. The application action refuses other states.

### O43 Import transactions
For each spreadsheet row check errors and account ownership. Remove the input kind, reversal and posting controls from the payload, submit a deposit or withdrawal command by kind and mark a returned submission imported. Catch a runtime failure, mark that row with its error and continue. Earlier submissions are separate from later row validation.

### O44 Deposit to monitored accounts
Validate the array before iterating. Invoke O12 for each child in request order inside the group command. Each successful identified deposit adds to the parent's monitored amount. An exception stops the loop.

### O45 Close monitored accounts
Find the monitored parent and iterate its child accounts through O38. Count returned results and update the parent on reaching its child count. A child refusal interrupts processing.

### O46 Transfer between savings accounts
A transfer command or internal transfer request locks both account identifiers in order, then loads or uses supplied accounts. Withdraw from the source with transfer fee options, then deposit to the destination and associate the entries with the transfer. Each side uses the corresponding movement and calculation steps. A failure on either side interrupts the enclosing transfer.

### O47 Transfer from savings to a loan
Load or use the source account and withdraw using the transfer details and applicable fees. The loan leg and transfer record use the resulting debit. There is no second savings credit.

### O48 Transfer into savings from a loan
Use the receiving savings account and credit the transfer amount through the deposit path. Associate the resulting entry with the loan transfer.

### O49 Refund by transfer
Reject a missing or zero overpayment or an amount exceeding it. The refund command checks currencies and loads the scoped destination, obtains the loan refund and deposits the refund amount on the savings side. Save the transfer association.

### O50 Undo a transfer
A transfer undo or reversal by related account or transaction finds the transfer legs. Invoke internal O26 for the corresponding savings debit and/or credit. A refusal stops the enclosing operation.

### O51 Fund a client charge
The caller separately requests the ordered funding account lock before calling withdrawal. Withdrawal requires withdrawal permission, scoped access, active owner and compatible account type, office, currency and accounting settings. Withdraw the charge funding amount in full mode, applying the transfer fee option. Return the debit identifier.

### O52 Undo client funding
The caller first calls the lock method, which checks undo permission, resolves the funding row to its account, requests the ordered lock and loads the scoped account. The separate undo call checks permission, resolves the funding account and loads it in scope again before invoking internal O26 for that debit. Missing funding identification stops the operation.

### O53 Reserve an external transfer
For a debit request look up the external account and currency, check restrictions, compute the total and reject insufficient available funds or an existing matching hold. Add a hold with payment routing details, book and daily amount, increase the reservation and save the account. A credit preparation creates no hold.

### O54 Commit an external debit
Reject a matching existing debit, absent hold, different total or insufficient funds after adding back the held amount. If still unreleased, flush a release, link it, reduce the reservation, append it and save. Withdraw the requested principal in full mode, then save any note. An already linked hold skips the release step.

### O55 Commit an external credit
Reject an existing matching credit. Deposit the requested amount in full mode using the routing details and save any note. No reservation is consumed.

### O56 Cancel an external reservation
Find the hold, refusing a missing or already released one. Create today's release, copy book and set daily amount, flush it, link it to the hold, reduce the reservation, append and save.

### O57 Assign a guarantee
For linked guarantor funding increase other held funds, test withdrawable balance and refuse insufficiency. Record and flush the separate dated guarantee hold. Savings book entries do not move.

### O58 Reserve on loan approval
Approval listeners validate guarantors and process active funding links. For an approved undisbursed loan first run O7 on rows through approval. Increase other held funds, prepare the dated hold and funding link, collect negative availability results, then run O7 on full history. Reject insufficiency or save the holds and funding records together.

### O59 Release a guarantee
An explicit release reduces other held funds and outstanding funding and saves the release and funding changes. Repayment listeners release amounts or complete funding. Write-off releases remaining guarantees. These operations use separate reservation records.

### O60 Reverse guarantee activity
Adjustment, undo of write-off, disbursement or approval selects associated funding movements. Reversing a separate hold subtracts its amount from other held funds and reversing a release adds it back. Mark the movement reversed and save associated changes. Adjustment can then apply the new repayment's release.

### O61 Initiate an office transfer
Refuse a later entry or one both dated and submitted on the transfer day. Set transfer-in-progress status after appending an initiation row, calculate through transfer date, save the row and flush the account. The status entry has no money direction.

### O62 Withdraw an office transfer
Append a withdrawal-of-transfer row, restore active status, calculate through transfer date, save the row and flush the account. This kind is distinct from a cash withdrawal.

### O63 Accept an office transfer
Append an acceptance row, restore active status and reassign any supplied officer, calculate through transfer date, save the row and flush the account.

### O64 Reject an office transfer
Save transfer-on-hold status without the preceding three paths' replay.

### O65 Read available funds
For spending convert the summary book amount to account currency first, then subtract the derived floor, other held funds and savings reservations. The lien variant uses the same expression. The variant omitting the floor subtracts only the two amounts. Account and posting views subtract each present reservation from a present book value. The account-details view first converts zero values to absent. None of these reads rebuilds the reservation from dated rows.

### O66 Prepare scheduled posting
Page active accounts by increasing identifier, excluding matured term accounts and restricting posted-through dates to yesterday or earlier or absent. In pivot mode restrict rows to the posting date or later, falling back to activation. Read rows in date and creation order. With pivot enabled and a posting date, remove the prefix through the first live interest posting and use its running balance as opening. If none appears the whole scanned prefix is removed. Otherwise the non-pivot setup sets opening to zero. Queue account groups for workers and prefetch more pages. An empty page ends fetching.

### O67 Calculate on a posting copy
The worker returns a zero-rate copy without invoking the calculation. When a rate qualifies, take zero or the copy's pivot amount, sort by date, submission date and identifiers and clear excluded balances or accumulate live movements as in O4. Update running amounts when unequal. A changed overdraft portion can reverse and copy a non-accrual row with payment links, then resort for daily amounts. A new row with positive overdraft takes the amount directly. Calculation refreshes the copy and posting can repeat the replay and refresh.

### O68 Refresh a full posting copy
Sum live categories independently. Here the withdrawal fee flag includes annual fees and general charge payments. Calculate annual fees separately. Assign fee and penalty payment totals, then overwrite those two fields with waived totals. Compute book from credits less withdrawals, the combined deduction, annual fees, the resulting fee and penalty fields, tax and overdraft interest. The available field is not reassigned here.

### O69 Refresh a pivot posting copy
Recompute deposits and withdrawals, derive changes in interest and tax from existing totals and the supplied rows and sum live charge deductions through the combined flag. Set book to the opening plus deposits and interest change less withdrawals, combined charges and tax and overdraft interest changes. Leave fee and available fields in place.

### O70 Write a posting group
Collect worker results. Any calculation error skips the group's writes and raises a job error. Otherwise keep only accounts with a new unreversed nonzero row without an identifier or a previously unreversed saved interest posting now reversed that is not a reversal record. Return before updating versions if none remain. For those retained prepare summaries and row changes, using the calculation date when the posting date is absent. Update summaries by account and version and increment the version. Skip accounts reporting zero affected rows. For the rest insert new unreversed nonzero rows with new references, update existing rows by identifier including flags, amount and balance fields, recover generated identifiers, write tax details and journals. A batch exception raises a job error. Retry and fallback apply at worker level. Other workers have separate units.

### O71 Save related entries
An account save carries the embedded summary and cascades to the full collection. Removing a child from that relationship invokes orphan removal. Explicit row saves and list flushes can persist the working list independently. For movement journals read existing and reversed identifiers and replacement pairs, identify transfers, create journal entries, follow each replacement chain to its last row and save changed transfer links. With no pairs there are no link changes.

### O72 Replace an overdraft allocation
With an interest calculation enabled, an existing non-accrual row with a nonzero saved overdraft portion that changes during replay is copied with applicable charge links. Reverse the old entry, optionally generate a separate reversal, remember the pair, assign the running amount and positive new portion and append to the selected collection. Resort for O6. With no interest O4 writes in place instead.

### O73 Accrue interest
The accrual job or daily step selects eligible accounts and computes periods. For a missing date or one with only reversed accruals prepare an accrual carrying the period closing balance. Append only for a nonzero amount. Save the account's accrual-through value and flush, then book journals. The job collects failures across accounts.

### O74 Submit an application
Validate submitted details, authenticate, build the account with product and owner settings and charges, validate state and product values and save. The account begins with an empty history. Invalid details stop creation.

### O75 Change an application
Validate input, load full history and check owner. Apply requested changes and test application and product constraints. Resolve changed references and replace the charge set when supplied. Flush when changes remain. This does not itself replay.

### O76 Activate a monitored group
Load the parent and its children. Invoke O37 in turn. Mark and save the parent active when returned activations reach the recorded child count. Return the last result or none for no children.

### O77 Collect mandatory savings
A collection sheet supplies dated payments. For each, persist unsaved payment details, load the scoped account by type and for ordinary savings use the full deposit path with the regular-transaction flag off. Read identifiers again and call journal processing. Collect returned deposit identifiers. Rethrow authorization refusal, catch other exceptions and continue. The loop does not decide whether an enclosing transaction marked for rollback commits.

### O78 Recover from a guarantor
The recovery request loads the loan and returns without movement for a nonpositive guarantee. For each active funding link reread the loan and take the remaining amount, scaling by principal divided by guarantee when the guarantee exceeds principal. Register the funding link during today's O47 with the balance exception flag, clear it even on failure and report insufficiency as a guarantor error.

### O79 Execute a standing instruction
For partial savings transfers load the source before execution. If due plus fee exceeds O65, subtract the fee on available funds from available funds and round down to currency places. Use this smaller amount only when positive and below the amount due. Otherwise attempt the full amount. Claim the instruction for the date. With zero affected rows skip it. Else transfer using O46, O47 or O48 and save full or partial history. Failure history has a separate transaction.

### O80 Quote an external transfer
Validate the external account and currency. For a debit compute the fee on the requested amount and reject a sum above O65. For a credit use zero fee. Return the quote without reserving money.

### O81 Prepare a savings message
The campaign builds message values from the owner, account, movement amount, date, identifier and O65. Reading them leaves the account unchanged.

### O82 Pay a share dividend
Load the dividend and full account. Credit today's amount via the deposit path with the dividend kind. O7 includes it with deposits. Mark the dividend posted with the returned identifier and flush. A missing dividend stops the call.

## Identification

### I1 Account and owner
A numeric account identifier selects zero or one. Where external identification is accepted, a supplied internal identifier takes precedence. Otherwise require a nonempty external value and resolve a single identifier. Missing values stop the request. Scoped reads also check office hierarchy. Collection-sheet reads include deposit type. Related charges, funding or supplied transfer objects can supply the account directly. A monitored parent identifier selects one parent or fails and zero to many children, all used.

### I2 History and order
Full history selects all zero or more rows belonging to the account. Pivot selection uses that same account and the inclusive date or all rows. The separate preceding-day query excludes both flags, orders by identifier and uses the last or leaves the opening alone. Replay sorts a copy by effective date, creation timestamp with missing last, then identifier if both exist. Otherwise a tie compares equal. Transaction time supplied for payment is not a sort key. The hold-date test takes the last sorted row including flagged rows, or no date. Summary scans use collection order for the last posting.

### I3 Target row
Resolve external transaction identification to one internal identifier if needed. The action reads by row and account identifiers together, with zero or one result. Missing rows throw. Undo by number also searches the account collection. A transfer funding lookup can start with just the row identifier. A reference can match zero to many across accounts. O27 filters these again, O29 uses the list. A reference-free withdrawal uses the exact successor number.

### I4 Charge and payment
Charge and account identifiers select at most one charge or fail. Automatic payment iterates applicable attached charges. The category test takes the first payment link in set iteration order or none. The affordability query takes one live row at or before payment date, latest by date then highest identifier. O33 selects the greatest payment identifier. Recurring undo checks rows for the same charge that are not marked reversed, including reversal records if they qualify. Exclude the same object or equal saved identifier. An unsaved row counts as later. A saved row counts as later only if both identifiers exist and its own is greater.

### I5 Reservations and transfers
O25 uses I3. External transfers take the first entry of the desired kind with matching payment routing and receipt code in account order, or none. They do not filter on reversal flags in that search. Guarantee processing takes all relevant funding links for the loan and associated dated movements. Balance tests fetch non-reversed other holds for the account in creation order when its other held total is positive. Transfer repair indexes pairs by old identifier and updates each matching side to its final replacement.

### I6 Scheduled work
O66 takes up to the page size of active account identifiers above the last one. The joined result is ordered by account, transaction date, creation fields and row identifier. The reader groups by account and remembers the last row, charge and tax identifiers while consuming joined results. O67 sorts copies by effective date, submission date and identifier when both exist. O70 targets one account by identifier and version, each existing row by identifier alone and inserted postings by generated references.

### I7 Requests and repeats
A saved command identifier retrieves one command and its request key. With either the recovered or newly resolved key, action, entity name and request key are used for a single previous result or none. The lookup does not include the savings account number separately. O79 uses instruction identifier and execution date. O82 looks up a single dividend identifier. The code expects one result for single-object lookups and supplies no tie selection for multiple results.

## Together

### T1 Account changes in one request
O1, O10–O19, O24–O38, O42, O44–O56 and O74–O78 when reached through the command handler share its transaction with nested O2–O9 and O71–O72. O82 declares its own transactional entry. Validation, journal and persistence exceptions escaping as runtime failures roll back the unit under R1. A flush can assign identifiers before that outcome. Account updates use a version. Concurrent full reads can proceed together. A later update using an obsolete version encounters a persistence conflict. The account version is on the parent, with no corresponding version declared on H3.

### T2 Pivot locks
O3 for O10–O14, O24–O25 and O28–O29 requests an account write lock and then write locks for selected rows and any exact preceding day. Another conflicting lock in a different transaction waits or fails under R2. After obtaining it the caller continues its queries. No list-wide lock is taken by O4–O9. The protection ends with the transaction containing the lock request.

### T3 Reads before protection
O25 reads and changes the source reason and assembles the release before O3. O30–O31 read the old entry before loading full history. O52 resolves funding before locking. O79 can supply an already read account to O46. Those earlier reads are not repeated by the lock step itself.

### T4 Related account locks
O46 and the separate lock calls made by the callers of O51 and O52 request account locks in ascending distinct non-null identifier order. Then read versions separately and throw a version conflict for any locked account without an equal result. Crossing requests use that same order. O47–O49 do not use the pair-lock step shown for O46. O32 reaches the account through the charge before loading any pivot rows. O57–O60 and O78 reach it through funding. None of these related reads itself invokes the ordered account lock.

### T5 No explicit account lock
O2, O18–O23, O26–O27, O30–O31, O33–O43, O53–O65, O73–O77 and O80–O82 on their full or ordinary read paths can overlap other reads and calculations. O65, O80 and O81 consume the values supplied or read. O61–O64 can run on an account already held by their caller. O71 can write a child independently of a parent update. These paths do not themselves request O3's account lock.

### T6 Scheduled units
O20 starts a new transaction per invocation. O21–O23 use their transaction or join the caller's. O39–O41 use the caller's processing context and repository saves. The O73 job starts a new transaction for each account. Its account-specific entry runs the work in the surrounding transactional method. O66 reads ahead of O67–O70. Worker groups run concurrently and the splitter extends boundaries for equal account identifiers. Workers request read-uncommitted access and rollback on exception. A concurrent account update can cause O70 to skip that account after the version test. A worker failure does not roll back another worker's completed transaction. O43 catches errors by row. O77 catches errors inside its loop.

### T7 Second runs
O1 stops for a processed key, a prior error outside retry or an in-progress key without a qualifying prior failure. A retry can reuse the initial command. Different keys can reach the same account. O79's second conditional claim skips a previously claimed day. Rollback undoes the claim. O10 can replay again, assigning balances from its opening. O26 and O28 reject an already reversed source. O25 rejects an observed release link. O53–O56 repeat their matching tests. O70 has a retry annotation and collects results in a worker field. A subsequent job reads pages again. There is no common request key spanning these routes.

## Relied on

### R1 Transaction boundaries and persistence
Sources are CommandSourceService.java, SavingsAccount.java and the transaction annotations listed below. Spring transaction interception and Jakarta persistence provide the requested boundaries, dirty tracking, cascading, orphan removal and version comparison for T1 and T6. Default participation joins an existing transaction. A new transaction suspends that participation. The worker explicitly names the JDBC manager and includes checked exceptions in rollback. Direct internal calls use the enclosing boundary. The annotations do not promise an independent commit at each flush, rollback for every caught exception or parent version comparison on a direct child update. No runtime provider contract was available here.

### R2 Storage and concurrency
Sources are application.properties, SavingsAccountRepository.java, SavingsAccountTransactionRepository.java and SavingsAccountRepositoryWrapper.java. The connection settings default to PostgreSQL and read committed and permit overrides. The ordered-lock source describes a fresh statement snapshot under read committed, a repeatable-read conflict on PostgreSQL and potentially different locking and snapshot reads on MySQL and MariaDB without snapshot isolation. T4 explicitly compares the two versions. T2 requests pessimistic write locks without that comparison. T6 requests read uncommitted separately. Actual lock duration depends on the surrounding transaction. No engine-specific promise for unselected rows, waiting time, isolation substitution or batch update counts was found. O70 treats exactly zero as a missed update.

### R3 Monetary precision
Money.java converts absent amounts to zero, strips trailing zeros, rounds positive values to configured multiples for zero-decimal currencies when enabled and scales using the monetary rounding mode. O4–O19 and O67–O69 use currency amounts. O65 account helpers subtract decimal amounts from the currency-converted book. Its projections subtract decimal fields directly and O79 specifies downward rounding for partial payment. Column mappings describe precision independently. They do not determine tenant rounding choices.

### R4 Dates, identifiers and order
DateUtils.java reads business date from the thread context and SavingsSchedularInterestPosterTask.java installs and clears worker context. O10–O25, O37–O41, O53–O56 and O66–O82 use supplied or business dates. Generated identifiers become available to callers after insertion. Shared references are generated for related movements and new scheduled entries. The comparators and Java list sort supply I2 and I6 ordering. Equal comparisons rely on input order. I4 relies on set iteration. No local promise ties identifier sequence to payment time, sets a unique order on every tie or fixes the deployed clock.

### R5 Callers and related writers
Sources are SavingsAccountAssembler.java, ConfigurationDomainServiceJpa.java and SavingsAccountDomainServiceJpa.java. O3–O9 use the history and opening supplied by the caller. O7 and O8 consume the charge links and reversal flags supplied. O65 consumes stored hold amounts. O66–O70 use versioned copies and a worker's supplied mode. The backdating switch and extension can vary by tenant, while full-mode callers bypass those choices. No local contract establishes a single producer for all these values, immutable settings during a run, exactly-once delivery across commands and jobs or the absence of external writers.

## Where read

Sources below identify production files by name and line range. The summary data source is the savings version under `fineract-core/src/main/java/org/apache/fineract/portfolio/savings/data/`. The properties source is `fineract-provider/src/main/resources/application.properties`.

- H1 `SavingsAccount.java:131-148,288-316,325-334,3160-3170`, `SavingsAccountAssembler.java:325-336`
- H2 `SavingsAccountSummary.java:34-88,96-128,235-249`
- H3 `SavingsAccountTransaction.java:65-155,405-426,673-689,873-887`, `SavingsAccountTransactionType.java:33-55,180-188`, `SavingsAccount.java:319-322`
- H4 `SavingsAccount.java:307-322,451-457`, `ConfigurationDomainServiceJpa.java:367-389`, `SavingAccountMapperForInterestPosting.java:382-418`
- H5 `SavingsAccountChargePaidBy.java:34-96`, `SavingsAccountCharge.java:597-603`, `SavingsAccount.java:1102-1138,2260-2306,2917-2966`
- H6 `SavingsAccount.java:288-301,343-345,3171-3195,3526-3536`, `SavingsAccountTransaction.java:139-154,405-419`, `DepositAccountOnHoldTransaction.java:55-72,108-119`, `SavingsAccountSummaryData.java:46-86`
- H7 `SynchronousCommandProcessingService.java:123-167`, `SavingsSchedularInterestPoster.java:62-95`, `InteropServiceImpl.java:624-630`
- O1 `SynchronousCommandProcessingService.java:123-193,345-372`, `CommandSourceService.java:165-174,203-229`, `SavingsAccountTransactionsApiResource.java:314-319,372-378`
- O2 `SavingsAccountAssembler.java:344-357`, `SavingsAccountRepositoryWrapper.java:64-70,105-125`, `SavingsAccount.java:307-309`
- O3 `SavingsAccountAssembler.java:344-392`, `SavingsAccountRepositoryWrapper.java:105-125,176-190`, `SavingsAccountTransactionRepository.java:44-55`, `SavingsAccount.java:451-457`
- O4 `SavingsAccountInterestCalculationServiceImpl.java:52-81`, `SavingsAccount.java:681-687,724-830`, `SavingsAccountTransaction.java:673-679,873-887`
- O5 `SavingsAccountInterestCalculationServiceImpl.java:52-81`, `SavingsAccount.java:724-830`, `SavingsAccountSummary.java:243-249`
- O6 `SavingsAccount.java:833-847`, `SavingsAccountTransaction.java:680-689`
- O7 `SavingsAccountTransactionSummaryWrapper.java:40-61,110-225`, `SavingsAccountSummary.java:96-112`, `SavingsAccountTransaction.java:633-638,930-948,971-976`
- O8 `SavingsAccountTransactionSummaryWrapper.java:67-118,121-225`, `SavingsAccountSummary.java:118-128`
- O9 `SavingsAccountSummary.java:130-197`, `SavingsAccount.java:916-929,1078-1082,2952-2966`
- O10 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:594-635`, `SavingsAccountInterestCalculationServiceImpl.java:52-82`
- O11 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:638-744`, `SavingsAccountPostInterestServiceImpl.java:51-61,166-187`, `PostInterestForSavingsBusinessStep.java:39`
- O12 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:363-425`, `SavingsAccountDomainServiceJpa.java:187-257`, `SavingsAccount.java:862-948`
- O13 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:437-500`, `SavingsAccountDomainServiceJpa.java:102-176`, `SavingsAccount.java:989-1088`
- O14 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:503-566`, `SavingsAccount.java:1051-1059,1360-1371`
- O15 `SavingsAccount.java:1102-1211,2917-2943`
- O16 `SavingsAccount.java:1237-1371`, `SavingsAccountTransaction.java:921-928`, `SavingsAccountDomainServiceJpa.java:147-158`
- O17 `SavingsAccount.java:2917-2966`
- O18 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1594-1657,1755-1810`, `SavingsAccount.java:1430-1446`, `SavingsAccountTransactionRepository.java:59-60`
- O19 `SavingsAccount.java:1374-1429`, `SavingsAccountTransaction.java:921-928`
- O20 `PayDueSavingsChargesTasklet.java:63`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1659-1674,1751-1809`
- O21 `PayDueSavingsChargesBusinessStep.java:53`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1675-1695,1718-1755`
- O22 `ApplyAnnualFeeForSavingsTasklet.java:50`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:570-593`
- O23 `ApplyAnnualFeeForSavingsBusinessStep.java:51`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1696-1750`
- O24 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:2118-2165`, `SavingsAccountTransactionDataValidator.java:92-107,238-324`, `SavingsAccount.java:3500-3532`, `SavingsAccountDomainServiceJpa.java:259-263`
- O25 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:2166-2212`, `SavingsAccountTransactionDataValidator.java:326-352`, `SavingsAccountTransaction.java:414-419`, `SavingsAccount.java:3534-3536`
- O26 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:888-965`, `SavingsAccount.java:2178-2207,2260-2311,2613-2617`, `SavingsAccountTransaction.java:421-426,649-650`
- O27 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1086-1100`, `SavingsAccountTransactionRepository.java:37-39,57`
- O28 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:827-885`, `SavingsAccountDomainServiceJpa.java:320-377`, `SavingsAccountTransaction.java:421-427`, `SavingsAccount.java:2240-2306,2333-2355`
- O29 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:827-885`, `SavingsAccountDomainServiceJpa.java:320-377`, `SavingsAccountTransactionRepository.java:57`
- O30 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:967-1079`, `SavingsAccount.java:2178-2207`
- O31 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:967-1100`, `SavingsAccount.java:1049-1088`
- O32 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1498-1564`, `SavingsAccount.java:2945-2966`
- O33 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1838-1903`
- O34 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1341-1402`
- O35 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1411-1458`
- O36 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1570-1591`, `SavingsAccount.java:2673-2693`
- O37 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:206-275`, `SavingsAccountActivationServiceImpl.java:42-85`
- O38 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1153-1221`, `SavingsAccountTransactionDataValidator.java:188-213`, `SavingsAccount.java:2530-2569`
- O39 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:2002-2012`, `SavingsAccount.java:3231-3244`, `UpdateSavingsDormantAccountsTasklet.java:49`, `UpdateSavingsDormantStatusBusinessStep.java:45`
- O40 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:2015-2020`, `SavingsAccount.java:3246-3249`
- O41 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:2022-2033`, `SavingsAccount.java:3253-3266`, `SavingsAccountTransactionType.java:185-188`, `UpdateSavingsDormantAccountsTasklet.java:63`, `UpdateSavingsDormantStatusBusinessStep.java:47`
- O42 `SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java:387-404`, `SavingsAccount.java:307-315`
- O43 `SavingsTransactionImportHandler.java:174-215`
- O44 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:277-290,320-329,395-412`
- O45 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1130-1150`
- O46 `AccountTransfersWritePlatformServiceImpl.java:105-165,401-444`
- O47 `AccountTransfersWritePlatformServiceImpl.java:166-184,330-365`
- O48 `AccountTransfersWritePlatformServiceImpl.java:202-219,451-481`
- O49 `AccountTransfersWritePlatformServiceImpl.java:631-676`
- O50 `AccountTransfersWritePlatformServiceImpl.java:253-325,540-589`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:888-958`
- O51 `ClientChargeSavingsFundingServiceImpl.java:53-72,95-108`, `ClientChargeWritePlatformServiceImpl.java:151,171`
- O52 `ClientChargeSavingsFundingServiceImpl.java:75-94`, `ClientTransactionWritePlatformServiceJpaRepositoryImpl.java:68,74`
- O53 `InteropServiceImpl.java:370-402,542-566,624-630`
- O54 `InteropServiceImpl.java:406-466`
- O55 `InteropServiceImpl.java:406-422,453-466`
- O56 `InteropServiceImpl.java:468-495`
- O57 `GuarantorDomainServiceImpl.java:166-185`
- O58 `GuarantorDomainServiceImpl.java:319-363,521-533`
- O59 `GuarantorDomainServiceImpl.java:191-206,413-454,489-514,539-547,600-604`
- O60 `GuarantorDomainServiceImpl.java:281-301,461-475,552-596`, `DepositAccountOnHoldTransaction.java:112-119`
- O61 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1239-1266,2316-2325`, `TransferWritePlatformServiceJpaRepositoryImpl.java:384`
- O62 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1272-1298`
- O63 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1308-1337`
- O64 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1302-1305`
- O65 `SavingsAccount.java:1455-1457,3160-3195`, `SavingsAccountSummary.java:215-220`, `SavingAccountMapper.java:296-329`, `SavingAccountMapperForInterestPosting.java:307-315`, `AccountDetailsReadPlatformServiceJpaRepositoryImpl.java:392-408`
- O66 `PostInterestForSavingTasklet.java:74-178`, `SavingsAccountInterestPostingReadServiceImpl.java:44-70`, `SavingsAccountAssembler.java:396-420`
- O67 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:769-806`, `SavingsAccountInterestPostingServiceImpl.java:163-186,258-270,380-389,460-466,535-605`
- O68 `SavingsAccountSummaryData.java:255-275`, `SavingsAccountTransactionDataSummaryWrapper.java:35-142`, `SavingsAccountTransactionData.java:395-405`, `SavingsAccountTransactionEnumData.java:64-66`
- O69 `SavingsAccountSummaryData.java:168-196`, `SavingsAccountTransactionDataSummaryWrapper.java:35-80`, `SavingsAccountTransactionEnumData.java:64-66`
- O70 `SavingsSchedularInterestPoster.java:78-120,246-255,335-453,488-507`
- O71 `SavingsAccountRepositoryWrapper.java:197-207`, `SavingsAccount.java:303-322`, `SavingsAccountDomainServiceJpa.java:283-317`, `SavingsAccountTransfersServiceImpl.java:68-103`
- O72 `SavingsAccount.java:744-749,781-830`, `SavingsAccountTransaction.java:421-427`
- O73 `SavingsAccrualWritePlatformServiceImpl.java:76-112,182-215`
- O74 `SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java:135-149`, `SavingsAccountAssembler.java:325-336`, `SavingsAccount.java:307-309`
- O75 `SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java:286-306,340-365`
- O76 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:183-204`
- O77 `CollectionSheetWritePlatformServiceJpaRepositoryImpl.java:172-191`, `DepositAccountTransactionWritePlatformService.java:335-359`, `DepositAccountDomainServiceJpa.java:150-163`
- O78 `LoanTransactionWritePlatformServiceImpl.java:631-636`, `GuarantorDomainServiceImpl.java:214-275`
- O79 `StandingInstructionItemWriter.java:62-112`, `StandingInstructionExecutionServiceImpl.java:50-71`
- O80 `InteropServiceImpl.java:330-353`
- O81 `SmsCampaignDomainServiceImpl.java:356-371`
- O82 `ShareAccountSchedularServiceImpl.java:41-50`, `SavingsAccountDomainServiceJpa.java:266-275`, `SavingsAccountTransactionSummaryWrapper.java:121-129`
- I1 `SavingsAccountTransactionsApiResource.java:420-444`, `SavingsAccountRepositoryWrapper.java:64-70,105-135,172-174`, `SavingsAccountRepository.java:60-61`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:185-198`
- I2 `SavingsAccount.java:307-309,724-739,3500-3525`, `SavingsAccountTransactionComparator.java:26-44`, `SavingsAccountTransactionRepository.java:44-55`, `SavingsAccountAssembler.java:354-390`, `SavingsAccountTransactionSummaryWrapper.java:110-119`
- I3 `SavingsAccountTransactionRepository.java:37-60`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:827-875,1086-1100`, `SavingsAccount.java:2178-2193`
- I4 `SavingsAccountChargeRepositoryWrapper.java:42-53`, `SavingsAccountTransactionRepository.java:59-60`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1740-1775,1871-1903`, `SavingsAccountTransaction.java:971-976`, `SavingsAccount.java:2260-2311`, `SavingsAccountTransaction.java:421-426,649-650,978-981`
- I5 `InteropServiceImpl.java:624-630`, `SavingsAccountDomainServiceJpa.java:147-151`, `GuarantorDomainServiceImpl.java:214-253,319-348`, `SavingsAccountTransfersServiceImpl.java:68-103`
- I6 `SavingsAccountInterestPostingReadServiceImpl.java:44-70`, `SavingAccountMapperForInterestPosting.java:199-211,400-488`, `SavingsAccountTransactionDataComparator.java:25-44`, `SavingsSchedularInterestPoster.java:380-447,496-507`
- I7 `CommandSourceService.java:165-168`, `SynchronousCommandProcessingService.java:129-149,345-351`, `StandingInstructionExecutionServiceImpl.java:50-61`, `ShareAccountSchedularServiceImpl.java:41-49`
- T1 `CommandSourceService.java:203-229`, `SynchronousCommandProcessingService.java:170-193`, `SavingsAccount.java:140-141,303-322`, `SavingsAccountTransaction.java:65-155`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:363-365,437-439,2118-2121`, `ShareAccountSchedularServiceImpl.java:40-50`
- T2 `SavingsAccountAssembler.java:344-390`, `SavingsAccountRepositoryWrapper.java:105-125,176-190`, `SavingsAccountRepository.java:43-45`, `SavingsAccountTransactionRepository.java:44-55`
- T3 `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:967-1019,2168-2194`, `ClientChargeSavingsFundingServiceImpl.java:75-88`, `StandingInstructionItemWriter.java:62-84`
- T4 `ClientChargeSavingsFundingServiceImpl.java:53-91`, `ClientChargeWritePlatformServiceImpl.java:151,171`, `ClientTransactionWritePlatformServiceJpaRepositoryImpl.java:68,74`, `SavingsAccountRepositoryWrapper.java:72-103`, `SavingsAccountRepository.java:51-58`, `AccountTransfersWritePlatformServiceImpl.java:139-159,405-439`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1500-1518`, `GuarantorDomainServiceImpl.java:319-346`
- T5 `SavingsAccountRepositoryWrapper.java:64-70,105-120`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1594-1643,2002-2032`, `InteropServiceImpl.java:542-566`, `SavingsAccount.java:724-741`
- T6 `SavingsAccrualWritePlatformServiceImpl.java:76-89,98-108`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1659-1715,2002-2032`, `PostInterestForSavingTasklet.java:104-178`, `SavingsSchedularInterestPoster.java:78-120,412-438`, `SavingsTransactionImportHandler.java:174-212`, `CollectionSheetWritePlatformServiceJpaRepositoryImpl.java:172-191`
- T7 `SynchronousCommandProcessingService.java:345-372`, `StandingInstructionExecutionServiceImpl.java:50-71`, `SavingsAccount.java:2186-2196,2240-2248`, `SavingsAccountTransactionDataValidator.java:326-350`, `InteropServiceImpl.java:378-384,412-445,476-494`, `SavingsSchedularInterestPoster.java:70-120`
- R1 `CommandSourceService.java:203-229`, `SavingsAccount.java:140-141,303-322`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1659-1678`, `SavingsSchedularInterestPoster.java:78-116`
- R2 `application.properties:526-540`, `SavingsAccountRepository.java:43-58`, `SavingsAccountRepositoryWrapper.java:72-103`, `SavingsAccountTransactionRepository.java:44-55`, `SavingsSchedularInterestPoster.java:82-84,412-429`
- R3 `Money.java:40-53,75-80,102-123`, `SavingsAccountTransaction.java:93-121`, `SavingsAccount.java:1455-1457,3183-3195`, `SavingsAccountSummary.java:215-220`, `SavingAccountMapper.java:296-317`, `StandingInstructionItemWriter.java:96-103`
- R4 `DateUtils.java:182-188,240-242`, `SavingsSchedularInterestPosterTask.java:39-54`, `SavingsAccountTransactionComparator.java:26-44`, `SavingsAccountDomainServiceJpa.java:128-132,283-289`, `SavingsSchedularInterestPoster.java:380-390`
- R5 `SavingsAccountAssembler.java:344-429`, `ConfigurationDomainServiceJpa.java:367-389`, `SavingsAccountDomainServiceJpa.java:119-165,226-250`, `SavingsAccountTransactionSummaryWrapper.java:40-104`, `SavingAccountMapper.java:296-329`

### Limits of the reading

I traced ordinary savings processing in the production sources. I did not trace every upstream loan, share, client, transfer, import or scheduler caller, every report or message consumer, every state and permission transition, or fixed and recurring deposit calculations beyond shared paths. I did not follow all retry, crash recovery, startup, migration, administrative SQL, extension or external integration paths. I did not search other accounts, project history or external documentation. I did not establish deployed tenant settings, database and driver behavior, provider flush ordering, the actual job schedule or independent writers from this snapshot. I did not run the application.
