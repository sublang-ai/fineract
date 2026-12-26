## Held

### H1 Loan

A tenant's loan has an internal number, account number, office, borrower or group, version, status and substatus, disbursement date and amount, currency, repayment strategy, schedule type, recalculation settings, active charges, installments, transactions and balance summary including overpayment. Collections load in installment number order and transaction date, creation time, number order respectively. They can change order during processing.

### H2 Installment

Each has its own stored number identifying the record, a position within the loan, start and due dates, additional and down payment flags, amounts due, credited, paid, waived and written off, early and late totals, completion flag and date, installment charges and links. Principal left is principal less completed and written off. Fees left are charged less paid, waived and written off. Completion uses total outstanding including interest and penalties, both zero in the principal and fee case.

### H3 Receipt

A transaction has its own number once saved, loan, office, type, effective and submission dates, creation time, payment details, external reference, amount, principal, interest, fee, penalty and excess portions, outstanding balance, reversal flag, date and external reference, manual adjustment flag, charge payments, installment links and relations to other transactions. An ordinary live receipt has repayment type and its reversal flag clear. Several receipts can share a date and amount.

### H4 Installment link

A link has its own generated number, one transaction and one installment, four component amounts and their total. Zero components normally become empty. Each end has a set of links. The set distinguishes separate link objects even with identical endpoints. There is no excess field on a link.

### H5 Charge and amount paid toward it

A charge belongs to a loan and has an identifier, kind, timing, due date, amount or calculation basis, paid, waived, written-off and outstanding amounts and status. A recurring fee has individual installment amounts. A separate payment record associates a receipt, charge, amount and optional installment number. Its contents are distinct from H4.

### H6 Work during one allocation

The caller supplies a loan currency, ordered periods, charges and overpayment balance. Each allocation has a receipt, remaining amount and fresh ordered list of proposed links. Replay also has a sequence of transactions and a list of old and new transaction pairs. These values live for the call, with the balance shared across its replay steps.

### H7 Command and calendar

The command has an action, account and optional target number, request data, user, command number when recorded, repeat-request key, approval state and result. The business date, office holidays, working days and policies for backdating and closed accounts participate in processing.

## Operations

### O1 Submit a repayment

The loan transaction request resolves the loan number and submits a repayment command through O2. Its handler validates the type and request, including supported fields, date, backdating and positive amount. It reads payment details, note and external reference, loads the loan with office access control, persists payment details and calls O3. After O3 it updates individual collateral and returns loan and receipt identifiers. Invalid input, missing loan or denied access stops before allocation.

### O2 Execute a command

The synchronous route uses the existing command key on retry or resolves a key, checks prior processing, records or reuses the command and invokes its handler with the approval decision. It records success with the result. An approval rollback leaves the loan changes uncommitted and can save the command outcome separately. Retry policy can run execution again. Final errors can be recorded separately from the loan work. A conflict saving an error leads to a reread of the command.

### O3 Book the payment

1. Check borrower or group activity and the configured closed or overpaid restriction. Notify listeners and form the dated receipt in loan currency.
2. Construct schedule and calendar inputs. Unless already validated, apply holiday and working-day restrictions. Check account state and transfer date. For cumulative loans with interest recalculation or guarantee funds held, an earlier date than the last user transaction is refused. A later live charge refund also stops creation.
3. Run O4. For interest recalculation process accruals and income. Flush the receipt, then the loan through O22. Save any note, process accruals, tag delinquency, post accounting entries, notify listeners and disable standing orders on closure.
4. On individual accounts run O23. Return the receipt. Later failures follow T1 even after a flush.

### O4 Choose latest processing or replay

Associate the candidate with the loan, read the latest qualifying saved date and append the candidate only for a nonzero amount. Reject an unsupported type, future effective date or failed amount limit. Find the installment due on the receipt date. Use O5 when the date is at least the saved maximum or there is none, there is no adjusted transaction, the loan is outside foreclosure and no affected backdated charge forces replay.

Without interest-bearing recalculation the remaining latest test passes. With it, require today, exclude repayment-frequency rest with calculation to preclosure and daily rest with calculation to rest frequency, then require an exact outstanding amount on the due installment for a cumulative loan or a valid dated model for progressive. After latest processing a recalculating cumulative loan also replays if the period is missing or incomplete or the next period has advance payments.

Otherwise, or on that second pass, regenerate the schedule for recalculating cumulative or progressive loans and run O14. Reassess loan status using the last user date on adjustment or the receipt date otherwise. On a partly disbursed multi-tranche loan, principal repaid above disbursed principal plus adjustments and capitalized income raises an error here, after allocation.

### O5 Start a latest allocation

Select the strategy by I1. Clear receipt portions, excess and outstanding balance. Start with the receipt amount and no proposed links. Walk the supplied schedule once. Skip a period when no positive money remains or its completion flag is set. Compare the payment date to that period's due date and use O6, O7 or O8. Each returns the remaining money to the outer walk. After the walk, even with no allocations, run O11, O12 and O13 in order.

### O6 Pay before the due date

Use O7 on this future period with the current remainder and the same list. This can reach a period whose principal O8 already paid while its fee remains open. O9 records the portions as advance amounts.

### O7 Pay on the due date

Apply penalty, fee, interest and principal to this period in that order by O9, subtracting each returned amount before the next. Add these amounts to the receipt's existing components. If their sum is positive use O10. Return the remainder. On the due date neither early nor late totals increase.

### O8 Pay after the due date

1. Select the nearest period by I4. Scan the entire list. For each overdue period or one with that selected position, if interest, fees or penalties remain due, pay penalties, fees then interest by O9. Subtract each payment, add the three portions with zero principal to the receipt and append a new proposed link for a positive sum.
2. Scan the entire list again, including future periods. Wherever principal outstanding is nonzero and money remains positive, apply O9 to principal, subtract it and add just this principal to the receipt. For positive principal call O10 with zero charges and interest.
3. Resume O5 at the next position. Between two due dates this can pay the later principal before the later fee. If money runs out after that principal the later fee stays outstanding.

### O9 Apply one component

Zero available returns zero. Otherwise read the component still due, add the smaller of it and available money to its paid amount, then read total outstanding. Set completion and the payment date for zero outstanding, otherwise clear completion and its date. Increase the advance or late total for a strictly earlier or later date. Return the amount applied.

### O10 Combine a second visit

Search proposed links from the start by I5. Add all four incoming portions to the first match, treating empty as zero, empty zero portions and recalculate the total. Stop there. With no match append a link naming this receipt and this installment with those portions and their sum.

### O11 Replace a receipt's links

For each incoming link find the first stored-set match by I6. Overwrite its four amounts and recompute its total, leaving its endpoints alone. If absent, construct a separate link naming the receiving receipt and incoming installment, set the components and total and insert it. Record the chosen link for retention and discard zero or empty totals from the retention list each time. Finally retain only listed links. Empty input clears the set. This step does not separately edit the installment's set or recalculate receipt portions.

### O12 Apply the receipt's fee to charge records

Extract fees separately from penalties. For a positive ordinary fee portion repeatedly choose I7. Update the unpaid installment charge first for recurring fees, cap the charge payment at outstanding, update paid and outstanding and the full-payment or waiver flag. For a nonzero payment add a charge payment to the receipt with no specified period and subtract it. Remember a zero return and remove that charge from the working set on reselection before attempting it again. Stop at zero remainder or no candidate. This step leaves H4 and the receipt's fee portion as allocated.

### O13 Record excess

For an ordinary receipt with positive money left, store it as overpayment and add it to the running overpayment balance. Otherwise set the running balance to zero. The cleared receipt excess stays empty in that case. No installment receives the remainder.

### O14 Select and reset for replay

1. Take I3 from the loan. Reset paid amounts of charges except those due at disbursement. Add a charge-only period if required.
2. Clear each period's payments, write-offs, waivers, early and late totals and completion. Subtract recorded credits from billed components and clear credits. Reassess completion as of disbursement.
3. Rebuild charges, waivers and write-offs by period from the supplied charges. Down payments use their own fees. Ordinary periods use applicable installment fees and charges due within the period, including capped percentages on the applicable principal or interest base.
4. Process specific charge payments first. Start the running excess at zero. Walk the rest in supplied order, sorting periods by due date before each transaction except active-loan refunds. Apply O15 or O16 to ordinary receipts, including when the undone receipt was the last one. With no surviving receipts the reset still occurs. Finish with O19.

### O15 Replay a new receipt

A receipt without a stored number goes directly through O5 on the rebuilt schedule. Subtract unrecognized income from its interest portion. Keep that receipt on the loan without an old and new pair.

### O16 Replay a saved receipt

Make an unsaved copy with loan, office, type, date, amount, portions, reversal state, payment details, external reference and classification, without the ordinary receipt's links. Run O5 on the copy against the shared periods and adjust interest for unrecognized income. If the copy is reversed, reverse the original by O21 and record the original on both sides of the change. Otherwise compare amount, principal, interest, fee, penalty and excess in loan currency. Use O17 for all equal or O18 for any difference.

### O17 Keep a receipt with equal amounts

Pass the copy's links to O11 on the original. The original keeps its number and amounts even when the distribution across installments changed. This branch records no replacement and does not copy the trial receipt's charge payments back.

### O18 Replace a receipt with different amounts

Query for a later live charge refund before reversing. A match raises an error after the trial allocation. Otherwise run O21, clear the original external reference, copy relations to the trial receipt, add a replay relation from it to the original and record the pair. The copy retains the external reference and its own newly allocated links. O19 attaches it to the loan.

### O19 Finish replay

Read the last installment, removing a zero-due additional one. If there is no non-down-payment installment when O14 rebuilds charges, the wrapper throws before this read. If the list becomes empty after that check, the last-element read fails. Consider the last applicable charge waiver for completion and clear completion on every period still owing money. Attach changed receipts to the loan, append live replacements, refresh the summary and recalculate accrual activity. For each live new receipt flush it, post accounting entries and redirect associated transfers from the old number. Post reversal entries for old receipts and raise replay events. If missing fee refunds are created, fetch the sequence again, include supplied new transactions, repeat processing and change handling, then save, post and notify each restored refund.

### O20 Undo a repayment

1. Submit an adjustment through O2 with zero amount, date and optional reversal reference. Validate fields and backdating, find the target by I2, then load the loan in user scope. Refuse a closed foreclosed account, inactive borrower or group, transfer receipt, written-off account or linked chargeback. Notify pre-adjustment listeners after the activity check.
2. Build a zero candidate of the original type. Check the original date against applicable cumulative chronology restrictions and the candidate date against holidays and working days. Persist any payment detail, then check the original date against the transfer date. An already reversed ordinary receipt fails the eligible-type test. A later charge refund also stops reversal.
3. Run O21 with the reversal reference, mark manual adjustment and call O4 with the original as adjustment target. The zero candidate stays outside the loan list. O4 forces replay, including when there are no live repayments.
4. Reprocess accruals, flush the loan, attach any note to the original, reassess state and delinquency, post the reversal and send balance and adjustment events. Return the original number. A failure after reversal follows T1.

### O21 Reverse a transaction

Mark reversed, set reversal date to the business date and clear the transaction's installment links. The version accepting a reversal reference then sets it. Amount and portions remain on the historical record. This operation alone leaves paid installment amounts and charge payment records in place.

### O22 Save and remove related records

A receipt save flushes its changes and those of managed records. Loan saves can defer flushing, flush immediately or save all installments first. A list save delegates all supplied loans. Loan changes cascade to installments and receipts and both collections of links request removal of abandoned records. A new link propagates persistence to its two endpoints. Save errors go through integrity handling or propagate. Completion of a flush precedes the caller's commit.

### O23 Update postdated checks

Walk the receipt's links for an individual loan. For each linked installment read its completion and pending check. Mark a found check paid for completed or pending otherwise and flush it. In the posting loop a missing check ends the walk. Receipt amounts and links stay unchanged.

### O24 Correct the payment amount or date

A positive adjustment follows O20 with an additional editability test. Build a replacement with the submitted date, payment details, amount and reference. Reverse the original, include the nonzero new receipt in O4 and replay. Flush and journal the positive replacement before flushing the loan. Associate the note and result with the new receipt. A negative amount fails request validation.

### O25 Import repayments

Read rows without imported status. Resolve account number, date, amount and payment type. Record row read errors and continue. Submit each readable row as O1 without the manual reversal field. Mark it imported when submission returns or record the error and continue. Earlier submissions are not undone by this loop.

### O26 Post a collection sheet

An absent array returns no changes. Validate holidays and working days using the first nonempty row and stop the validation walk. Then for every nonempty row load its loan in scope, generate an external reference if configured and missing, persist new payment details and run O3 with the sheet date and note, row amount and shared calendar validation. Collect receipt numbers. An exception stops the loop.

### O27 Post group member payments

Require the group parent, collect all child loan numbers, then submit each child payload to the repayment service in array order within the group transaction. Return the last result or no result for an empty array. Missing parent or malformed numbers stop before posting. A later child error interrupts the group.

### O28 Transfer savings to a loan

The transfer request uses the savings withdrawal and destination loan. Apply O3 with transfer date, amount and reference and the transfer flag, then associate the returned receipt and withdrawal with the transfer. A refused repayment stops completion.

### O29 Execute a standing transfer

The instruction runner claims the date by updating the instruction's last run date. If no row changes it returns false. Otherwise it submits transfer details. The ordinary destination-loan branch calls O3 for repayment with the transfer's details. The down payment branch chooses the down payment type. The transfer service associates the receipt with the withdrawal and returns the transfer details ID. The runner ignores that ID, records the transfer history and returns true.

### O30 Repay from a top-up

The loan-to-loan transfer creates the source disbursement, then creates a repayment reference and posts O3 to the destination for the transferred amount with loan-to-loan accounting selected. The transfer service pairs the receiving receipt with the disbursement, saves the transfer and returns the transfer details ID.

### O31 Undo a savings transfer

Transfer reversal uses the related records directly. For savings to loan, undo the withdrawal first, build a zero adjustment with the destination receipt's date and reference and a new reversal reference, enter O20 at the adjustment service and then reverse the transfer. The direct adjustment request's transfer exclusion is outside this route. A failure interrupts those steps.

### O32 Regenerate from calculated periods

Schedule regeneration walks repayment and down payment periods. Add absent positions. For matches reset balances, update compounding, remove or clear installment charges, clear checks and copy dates and billed amounts. Remove missing positions after detaching charges. Refresh dependent fields and summary. The combined regeneration route follows with O14. Recalculation from the last transaction optionally records old and reversed numbers first and uses interest recalculation for eligible non-charged-off cumulative loans.

### O33 Carry over an installment list

Match by I8 and add absent installments directly. Skip a copy for the same object or equal nonempty identifiers. Otherwise reset balances, copy dates, completion, billed and paid amounts, credits and related details. Point each incoming link at the destination period. Keep any existing link of equal total and all four portions or use the incoming link. Replace the installment's set with those selected. Remove missing positions and refresh the summary. This selection does not compare receipt numbers.

### O34 Allocate for cumulative schedule calculations

Schedule generation also passes transaction lists and periods directly to the allocation walk. It clears derived amounts for repayment-like entries, interest waivers and recovery payments, runs the walk through O11 and returns the last non-interest-waiver remainder. This route omits O12 and O13. A separate generator call invokes the full replay processor directly.

### O35 Reprocess with additional transactions

Read live eligible saved transactions in date, creation and number order and append supplied entries. Run the reset and allocation portion of O14 in that order. The regular route performs O19. The alternate re-aging and re-amortization calls can stop after attachment, summary and accrual recalculation, omitting change handling and missing-refund restoration.

### O36 Replay a specific charge payment

Before ordinary receipts, read charges associated with this payment, collect recurring portions and the first due charge for each period. Clear receipt portions. Apply each detail to its single installment up to the current remainder. For a charge payment the RBI processor pays penalties if the first associated charge is a penalty and fees otherwise. The detail's fee flag goes separately to the charge amount calculation. Replace links for that pass and update existing charge payments by charge number. Use the returned unapplied amount for the next pass, stop at zero and store a positive remainder as excess.

### O37 Add a charge

After adding the charge, the branch requiring reprocessing regenerates a progressive schedule if applicable, runs O14 and reassesses state. The other branch updates the progressive interest model without that replay.

### O38 Edit a charge

Refuse the edit unless the loan is submitted and pending approval. Update the charge and disbursement fee total only if the charge belongs to the loan's active charges. Replay for a charge outside disbursement. For a charge due at disbursement recalculate period charges instead.

### O39 Delete a charge

Load the scoped loan and charge, require an active borrower or group and pending approval, then refuse closed loans and waived charges. Remove the charge, save the loan and notify listeners. The pending-approval test precedes removal.

### O40 Waive a charge

Append the waiver, regenerate for an earlier charge on a recalculating cumulative loan or for a progressive schedule. Replay for a paid or partly paid charge outside disbursement. Otherwise recalculate period charges.

### O41 Apply overdue charges at day end

The day-end step passes a loan and overdue periods to charge application. When replay is selected, add a period if a penalty follows maturity, regenerate for progressive schedules, run O14 and flush the loan. Process real-time accruals afterward.

### O42 Apply overdue charges by scheduled job

The job passes each loan number and its overdue entries to the same charge application as O41. The replay decision is made per loan.

### O43 Adjust a charge

Build a dated adjustment related to the charge. With interest recalculation use O35, regenerating a progressive schedule first. Otherwise allocate it as latest, update the summary and handle changes. Append the adjustment to the loan.

### O44 Refund advance payments

The active-loan refund request validates the amount against advance payments. During allocation walk installments by descending due date where outstanding is below billed. Undo principal, interest, fees and penalties in that order up to remaining money. Add returned portions to the refund and propose positive links. Stop at zero or end, undo charge payments and replace the refund's links. The earlier receipts are separate records.

### O45 Process a chargeback

Validate and append the chargeback. Recalculating interest loans replay, others process the chargeback as latest. Credit processing can apply excess against the schedule and replace the credit's links. Reassess state. When accounting for a chargeback carrying excess, use that as principal initially and substitute the sums of linked portions if links exist.

### O46 Foreclose

Read foreclosure amounts, update charges and periods where applicable and create a marked repayment for a positive sum. The foreclosure schedule replacement clears and repopulates periods. Validate the payment when present and account state, set foreclosed status and pass the payment to O4, forcing replay. The zero-total branch supplies no payment and the handler reads its type on entry. After successful processing refresh accruals and save new transactions, skipping a second addition of the payment.

### O47 Undo disbursement

The bulk reversal walk calls the validator for each transaction. It checks for later charge refunds only for repayment-like transactions other than charge refunds. After validation the walk runs O21 and posts reversal entries. Retain only transactions with saved numbers after the walk. Refusal stops at that transaction. The disbursement reset also recomputes charges and balances.

### O48 Undo the last tranche

Select live disbursements, accrual activities, repayments at disbursement and down payments at or after both the last disbursement date and number, plus related tranche charge waivers or payments. For each, check later refunds, reverse, journal and collect numbers. Ordinary repayments are outside that type list.

### O49 Charge off

For interest-bearing recalculation regenerate the schedule, build the charge-off transaction, pass it to O35 and then append it to the loan.

### O50 Undo charge-off

The charge-off undo route calls O14 with the loan's remaining transactions. The ordinary receipts then take O15 or O16.

### O51 Undo write-off

The write-off undo route also calls O14 after handling the write-off. Paid amounts are rebuilt through the same ordinary receipt walk.

### O52 Retrieve an earlier position

Set flushing to commit, validate the loan and date, save the original business dates and temporarily use the requested date. Load the loan and remove later transactions and charges. If counts changed, regenerate and replay. Recalculate the applicable summary and arrears and return a mapped view. On leaving the calculation, including by exception, clear managed records, mark rollback and restore business dates.

### O53 Read links for accrual

The accrual calculation takes the installment's links, filters on the presence and eligibility of the owning transaction and sums their interest portions from zero. This read leaves the links unchanged.

## Identification

### I1 Strategy

O5 and O14 take the first registered match by code or display name ignoring case. The code is rbi-india-strategy and the name is Overdue/Due Fee/Int,Principal. No match raises an error or selects the default according to configuration.

### I2 Loan and target

O1 and O20 use numeric identifiers or resolve external references first. O25 resolves an account number. One loan is requested, with absence or office denial stopping scoped access. The adjustment query requires both the receipt number and the command's loan number, taking the single result or throwing on absence. O31 takes the transfer's own related receipt.

### I3 Transactions and order

O4 takes one maximum date or none across live transactions excluding contra, rescheduling marks, ordinary accruals and adjustments, transfer decisions and initiation, specified capitalized income amortization and deferred charge entries. O14 takes all live monetary entries plus charge-off, re-aging, accrual activity, re-amortization and early termination. Sort by effective date, accrual activity last within the date, submission date, creation time, income posting first then waiver first and finally ascending identifier with unsaved last. Date comparisons put missing values last. Equal comparisons retain input order. O35 uses the separate saved sequence. The charge refund test asks whether any live refund of that type is strictly later for the same loan.

### I4 Period by date

O4 takes the first exact due-date match or none. O8 starts with the first entry and advances until the first due date strictly after payment, keeping the last visited due date at or before payment or the initial entry. Every matching position and every overdue period is eligible for the first scan. O5 calls O8 only from an existing period.

### I5 Proposed link

O10 takes the first of zero or more proposals referring to the identical in-memory installment. Two objects with equal numbers are distinct in this search.

### I6 Receipt link

O11 searches only the receiving receipt's set. It takes the first equal due date and equal installment identifier where the incoming identifier exists. An unsaved installment never matches. Several matches can occur in the set and iteration order is unspecified. Successive matching inputs overwrite the selected link in turn.

### I7 Fees and periods

O12 ignores disbursement and nonpositive outstanding charges. Earliest ordinary due date wins with identifier ordering on ties. Recurring charges compete by earliest unpaid period, keeping the first on ties. An ordinary charge wins an equal date against a recurring one. None ends selection. The first normal charge interval includes its start and end, later intervals exclude the start. O36 can encounter several charges and breaks after the first due match per period.

### I8 Copied schedule

O32 and O33 take the first equal installment position or add a new one. Any corresponding input position keeps a period during removal. O33 accepts any of potentially several links equal on amounts or the incoming one if none.

### I9 Command and related records

O2 asks for one prior command by command description and repeat key or proceeds on absence. O27 requires one parent by number, then reads every supplied child number. O23 uses a single pending check by installment or none. O19 supplies the old transaction number to redirect transfers. The number of related transfers changed is not shown at that call.

## Together

### T1 Work in one command

In O2 the command handler and success update share a transaction. Without an enclosing transaction O2 saves a new command before that work and can record a final error separately. A handler runs before the approval decision. Pending approval requests rollback unless already approved or handled by a checker superuser. A sanitized command requiring approval raises an error. An uncaught runtime refusal rolls back the unit under R2, including flushed receipt, installment and link changes. During the call earlier steps have already changed the working records. Approval or retry executes the handler again. Separate commands can read the same loan concurrently. A versioned loan write uses R3.

### T2 Shared allocation

O5–O19 and O36 run sequentially over their supplied objects. Each receipt sees earlier period changes in that run. The processor itself takes no loan lock. O26 and O28–O51 reach these steps or the same records under their respective callers. Independent invocations have separate working lists and can overlap. O53 reads the installment side of the association.

### T3 Reads before a write

O20 reads the target before loading the scoped loan. O4 reads the maximum before appending. O3, O18 and O20 query later refunds separately from changing the receipt. These reads do not reserve a loan version. Another request may read or flush between them.

### T4 Second submission

O2 reports stored success for processed commands and stored failure for errors outside retry. An in-progress command reports busy when there was no preceding failure or that failure itself reported busy. Other retries can continue. A processed record reread after an error-save conflict produces the recorded success. Distinct keys can reach O1 or O20 independently. After reversal is visible the original ordinary receipt no longer qualifies for O20.

### T5 Indirect calls

O25 submits individual commands and catches errors per row. O26 and O27 process rows serially within the caller, without a separate command check per child. O28–O31 enter payment or adjustment work through transfers. The transfer creation, funds transfer and bulk reversal routes declare transactions. Those routes do not acquire the ordinary repayment command's repeat key for each receipt.

### T6 Second replay and historical work

O19 can repeat O14 inside the same call after handling the first set of changes. O52 reaches the same schedule and replay logic under a temporary business date, then requests rollback even when returning a result. It takes no separate exclusion against live postings in the calculation shown.

## Relied on

### R1 Strategy registration

The application properties enable the RBI processor and failure on missing strategy by default. Each switch is independently configurable. Disabled registration removes that candidate from I1. With failure disabled a missing match selects the injected default. The allocation described in O6–O10 applies only when selected.

### R2 Transaction manager

The transaction declarations and explicit rollback in O52 are the local sources. O2, O22 and T1 rely on Spring and the tenant store for joining an enclosing unit, commit and rollback of managed writes on propagated runtime errors. A flush sends changes within the transaction. This does not establish a common commit for independent imports, separately recorded command results, outside listeners or direct calls on ordinary objects. No bundled transaction-manager specification or deployment-specific isolation promise was found.

### R3 Stored identity, version and removal

The persistence declarations request generated identifiers, a version on the loan and cascading saves and orphan removal for O11, O21, O22, O32 and O33. A stale version on a version-checked loan update is handled as a conflict by the persistence provider. The declarations do not put a version on each link or establish that a child-only change writes the loan. The common tenant schema requires an identifier, both parents and a total, separate indexes and restrictive foreign keys. It declares no unique pair or component sum constraint there. PostgreSQL is the documented default. MariaDB and MySQL require separately supplied drivers and are deprecated. The cited definitions give the same intended associations, with no engine-specific flush order or isolation stated.

### R4 Currency and object identity

O3–O18 rely on the currency decimal places and arithmetic context for rounding and comparisons. Stored link portions have six decimal places. O10 relies on repeated visits using the same object in the caller's list. The base record leaves equality and hashing to its subclasses or the Java runtime. Neither rounding nor object identity selects a saved installment for I6.

### R5 Business date and supplied data

O3, O4 and O21 rely on the current business date and supplied calendar. O52 substitutes its own date. O14 relies on the caller to supply the live ordered sequence, current charges and schedule. O35 appends new entries after the database order. Direct processor calls do not repeat those selection steps. No source here promises that independent writers share the same loaded records, date or ordering.

### R6 Command and job boundaries

T4 relies on callers reusing the same command identity and the configured retry policy. It does not cover a different key or a direct service call. The day-end loan locking service defines loan-number lock records with owner, version and placement times. I found no promise in the allocation or link code that every caller participates in that lock. The schedule of jobs, retry counts in a running deployment and absence of outside writers are not established here.

## Where read

- **H1** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/Loan.java` lines 114-118, 308-314, 1300-1313 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanDownPaymentHandlerServiceImpl.java` lines 95-190
- **H2** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleInstallment.java` lines 173-177, 319-322, 384-388, 424-426, 533-535, 555-596, 850-878, 1197-1251
- **H3** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 70-145, 332-351, 471-479, 584-602, 704-717 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransactionComparator.java` lines 33-63
- **H4** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransactionToRepaymentScheduleMapping.java` lines 35-146 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 143-145 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleInstallment.java` lines 176-177 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/infrastructure/core/domain/AbstractPersistableCustom.java` lines 44-56
- **H5** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanCharge.java` lines 227-233, 507-538 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/LoanChargeSelector.java` lines 59-84 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 123-125 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 694-735 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleProcessingWrapper.java` lines 39-139
- **H6** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 111-155, 253-277, 661-692 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/ReprocessLoanTransactionsServiceImpl.java` lines 183-196
- **H7** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java` lines 92-111, 125-180, 238-275 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/serialization/LoanTransactionValidatorImpl.java` lines 347-378, 1000-1021 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanAccountDomainServiceJpa.java` lines 249-274
- **O1** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/api/LoanTransactionsApiResource.java` lines 580-590 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/handler/LoanRepaymentCommandHandler.java` lines 37-52 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionWritePlatformServiceImpl.java` lines 153-209 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/serialization/LoanTransactionValidatorImpl.java` lines 419-421, 1000-1021
- **O2** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java` lines 92-111, 125-193, 238-289
- **O3** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanAccountDomainServiceJpa.java` lines 169-175, 220-332, 1055-1059 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/serialization/LoanTransactionValidatorImpl.java` lines 696-705, 756-772 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/serialization/LoanChargeValidator.java` lines 105-117
- **O4** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanDownPaymentHandlerServiceImpl.java` lines 83-190 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionProcessingServiceImpl.java` lines 71-130 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionService.java` lines 45-51 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/Loan.java` lines 1300-1313, 1486-1498
- **O5** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 83-85, 253-277, 371-388, 625-692 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 595-602 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleTransactionProcessorFactory.java` lines 36-48
- **O6** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 311-316, 675-684 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessor.java` lines 176-230
- **O7** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessor.java` lines 176-230 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 622-631
- **O8** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessor.java` lines 75-86, 113-170 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleInstallment.java` lines 547-553, 809-811
- **O9** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleInstallment.java` lines 319-322, 384-388, 643-718, 850-878
- **O10** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessor.java` lines 232-244 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransactionToRepaymentScheduleMapping.java` lines 81-126
- **O11** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 971-1021 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransactionToRepaymentScheduleMapping.java` lines 110-121, 144-146
- **O12** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 633-658, 694-735 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanCharge.java` lines 507-538 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/LoanChargeSelector.java` lines 59-84, 119-125
- **O13** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 260-275, 348-351 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 595-602, 656-658
- **O14** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionService.java` lines 40-57 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransactionComparator.java` lines 33-63 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 88-155 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleInstallment.java` lines 555-596, 840-848 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleProcessingWrapper.java` lines 39-139, 250-268
- **O15** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 158-171 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 646-648
- **O16** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 177-196 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 332-351, 471-479, 646-648
- **O17** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 190-193 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 971-1021
- **O18** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 520-530 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/serialization/LoanChargeValidator.java` lines 105-117 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 332-351, 584-588
- **O19** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 453-482 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/ReprocessLoanTransactionsServiceImpl.java` lines 65-90, 134-196
- **O20** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/api/LoanTransactionsApiResource.java` lines 748-778, 793-804 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/handler/LoanRepaymentAdjustmentCommandHandler.java` lines 33-41 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionWritePlatformServiceImpl.java` lines 335-438 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/serialization/LoanTransactionValidatorImpl.java` lines 347-378 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/adjustment/LoanAdjustmentServiceImpl.java` lines 106-118, 186-297, 329-332, 366-383
- **O21** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 584-593
- **O22** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanAccountServiceImpl.java` lines 45-93 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepositoryWrapper.java` lines 101-111 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/Loan.java` lines 308-314 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 123-145 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleInstallment.java` lines 173-177 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransactionToRepaymentScheduleMapping.java` lines 40-48
- **O23** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanAccountDomainServiceJpa.java` lines 306-332, 926-947
- **O24** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionWritePlatformServiceImpl.java` lines 376-438 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/adjustment/LoanAdjustmentServiceImpl.java` lines 186-275, 294-332, 366-383
- **O25** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/infrastructure/bulkimport/importhandler/loanrepayment/LoanRepaymentImportHandler.java` lines 80-112, 125-154
- **O26** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/collectionsheet/service/CollectionSheetWritePlatformServiceJpaRepositoryImpl.java` lines 160 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanWritePlatformServiceJpaRepositoryImpl.java` lines 113-168
- **O27** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionWritePlatformServiceImpl.java` lines 126-151
- **O28** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java` lines 105-107, 184-193
- **O29** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/StandingInstructionExecutionServiceImpl.java` lines 61 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java` lines 330-331, 376-392
- **O30** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java` lines 502-530
- **O31** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java` lines 253-297, 540-595
- **O32** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanScheduleService.java` lines 50-76, 104-119, 155-165 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/schedule/LoanScheduleComponent.java` lines 39-64, 83-105 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleInstallment.java` lines 1167-1188
- **O33** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/schedule/LoanScheduleComponent.java` lines 66-105 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleInstallment.java` lines 1197-1252, 1325-1342
- **O34** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/loanschedule/domain/AbstractCumulativeLoanScheduleGenerator.java` lines 547, 847, 892, 1417, 2565, 2776 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 281-295, 661-692
- **O35** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/ReprocessLoanTransactionsServiceImpl.java` lines 76-90, 183-196 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransactionRepository.java` lines 388-409 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/reaging/LoanReAgingService.java` lines 219-221 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/reamortization/LoanReAmortizationService.java` lines 246-248
- **O36** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 198-249, 635-656, 718-725 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessor.java` lines 98-112, 201-208
- **O37** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanChargeAddUpdateWritePlatformService.java` lines 94, 193-202
- **O38** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanChargeAddUpdateWritePlatformService.java` lines 227, 249-259
- **O39** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanChargeAddUpdateWritePlatformService.java` lines 278-304
- **O40** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanChargeWaiverWritePlatformService.java` lines 315-330
- **O41** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/cob/loan/ApplyChargeToOverdueLoansBusinessStep.java` lines 41 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanChargeWritePlatformServiceImpl.java` lines 87-88 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanOverdueChargeWritePlatformService.java` lines 94, 141-155
- **O42** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/jobs/applychargetooverdueloaninstallment/ApplyChargeToOverdueLoanInstallmentTasklet.java` lines 72 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanOverdueChargeWritePlatformService.java` lines 94, 146-155
- **O43** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanChargePaymentWritePlatformService.java` lines 306-325 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/ReprocessLoanTransactionsServiceImpl.java` lines 93-127
- **O44** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionWritePlatformServiceImpl.java` lines 685-712 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 142-144, 791-828 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessor.java` lines 251-291
- **O45** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionWritePlatformServiceImpl.java` lines 997-1010 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 145-151, 543-621 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanJournalEntryPosterImpl.java` lines 232-257
- **O46** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanAccountDomainServiceJpa.java` lines 707-771, 1061-1065 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/Loan.java` lines 1647-1661 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanDownPaymentHandlerServiceImpl.java` lines 83-86, 136-167
- **O47** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanDisbursementWritePlatformServiceImpl.java` lines 1224-1241 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 584-588
- **O48** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanDisbursementWritePlatformServiceImpl.java` lines 1319-1334 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 1053-1061
- **O49** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanClosureWritePlatformServiceImpl.java` lines 527-535
- **O50** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanClosureWritePlatformServiceImpl.java` lines 570, 614
- **O51** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanClosureWritePlatformServiceImpl.java` lines 355, 789-800
- **O52** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanPointInTimeServiceImpl.java` lines 48-99, 160-162 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/Loan.java` lines 1809-1811
- **O53** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanPeriodicAccrualServiceImpl.java` lines 467-469
- **I1** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/starter/LoanAccountAutoStarter.java` lines 103-109 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/starter/RBIIndiaLoanRepaymentScheduleTransactionProcessorCondition.java` lines 28 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleTransactionProcessorFactory.java` lines 36-48 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 83-85 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessor.java` lines 52-69
- **I2** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/api/LoanTransactionsApiResource.java` lines 583-587, 748-778, 793-804 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanAssemblerImpl.java` lines 157-163 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepositoryWrapper.java` lines 88-92 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionWritePlatformServiceImpl.java` lines 337-343 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/infrastructure/bulkimport/importhandler/loanrepayment/LoanRepaymentImportHandler.java` lines 98-104
- **I3** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransactionRepository.java` lines 122-142, 388-409 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionService.java` lines 40-57 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransactionComparator.java` lines 33-63 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/serialization/LoanChargeValidator.java` lines 105-117
- **I4** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/Loan.java` lines 1486-1498 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessor.java` lines 115-123, 160-170
- **I5** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessor.java` lines 232-244
- **I6** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 985-1021
- **I7** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/LoanChargeSelector.java` lines 59-84, 119-125 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleProcessingWrapper.java` lines 250-268 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 198-229
- **I8** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/schedule/LoanScheduleComponent.java` lines 39-105 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleInstallment.java` lines 1325-1342
- **I9** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java` lines 345-372 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionWritePlatformServiceImpl.java` lines 129-149 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanAccountDomainServiceJpa.java` lines 312-329 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/ReprocessLoanTransactionsServiceImpl.java` lines 134-157
- **T1** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/CommandSourceService.java` lines 203-230 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/handler/LoanRepaymentCommandHandler.java` lines 42-52 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/handler/LoanRepaymentAdjustmentCommandHandler.java` lines 37-41 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionWritePlatformServiceImpl.java` lines 126-155, 335-340 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/Loan.java` lines 114-115
- **T2** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 88-155, 625-692 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessor.java` lines 115-157 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/ReprocessLoanTransactionsServiceImpl.java` lines 65-90
- **T3** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionWritePlatformServiceImpl.java` lines 337-352 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanDownPaymentHandlerServiceImpl.java` lines 95-144 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransactionRepository.java` lines 122-142 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/serialization/LoanChargeValidator.java` lines 105-117
- **T4** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java` lines 134-167, 245-303, 345-372 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 704-717 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/adjustment/LoanAdjustmentServiceImpl.java` lines 283-297
- **T5** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/infrastructure/bulkimport/importhandler/loanrepayment/LoanRepaymentImportHandler.java` lines 131-154 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanWritePlatformServiceJpaRepositoryImpl.java` lines 127-167 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java` lines 105-107, 253-297, 330-331, 570-580 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionWritePlatformServiceImpl.java` lines 126-151
- **T6** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/ReprocessLoanTransactionsServiceImpl.java` lines 167-180 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanPointInTimeServiceImpl.java` lines 59-98
- **R1** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/resources/application.properties` lines 233, 237 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/starter/LoanAccountAutoStarter.java` lines 103-109 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/starter/RBIIndiaLoanRepaymentScheduleTransactionProcessorCondition.java` lines 28 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleTransactionProcessorFactory.java` lines 36-48
- **R2** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/CommandSourceService.java` lines 203-230 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanAccountServiceImpl.java` lines 45-93 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanPointInTimeServiceImpl.java` lines 59-98 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java` lines 105-107, 330-331
- **R3** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/infrastructure/core/domain/AbstractPersistableCustom.java` lines 44-56 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/Loan.java` lines 114-115, 308-314 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 114-125, 143-145 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleInstallment.java` lines 173-177 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransactionToRepaymentScheduleMapping.java` lines 35-63 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/resources/db/changelog/tenant/parts/0001_initial_schema.xml` lines 2737-2754, 6308-6319, 8457-8471 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/README.md` lines 61, 137-143, 219-220
- **R4** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/organisation/monetary/domain/Money.java` lines 46-53, 423-430 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/infrastructure/core/domain/AbstractPersistableCustom.java` lines 44-56 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransactionToRepaymentScheduleMapping.java` lines 81-126 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessor.java` lines 232-244
- **R5** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanTransaction.java` lines 584-593 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanDownPaymentHandlerServiceImpl.java` lines 110-145 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-provider/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanPointInTimeServiceImpl.java` lines 65-98 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/service/LoanTransactionService.java` lines 40-57 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/AbstractLoanRepaymentScheduleTransactionProcessor.java` lines 88-126
- **R6** `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java` lines 92-111, 345-372 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/cob/loan/LoanLockingServiceImpl.java` lines 31-60 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/StandingInstructionExecutionServiceImpl.java` lines 61 · `/Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/fineract-loan/src/main/java/org/apache/fineract/cob/loan/ApplyChargeToOverdueLoansBusinessStep.java` lines 41

### Limits of the reading

- I followed the ordinary RBI allocation and reversal paths through the shared loan services. For the other replay callers I followed the indicated branches. I did not trace every upstream validator, derived refund, rescheduling, disbursement, re-aging, re-amortization, capitalized income, early termination or other strategy branch to its entry point.
- I did not follow every generic repository caller, report, accounting consumer, event listener, message, startup, batch recovery, maintenance script or tenant customization. I did not establish every transfer lookup, command key scope, job lock boundary or retry setting.
- I did not inspect installed providers, external documentation, deployed schemas or live databases. Actual flush order, isolation, clock configuration, concurrent outcomes and independent writes are outside this reading. I did not run the application or tests.
