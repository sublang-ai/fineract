# Account: interest postings on savings accounts

Words used throughout:

- **Business date**: the date the application takes as today for the institution (H9).
- **Posting**: a transaction of the type "interest posting" (a credit) or "overdraft interest" (a debit).
- **Live**: not flagged as reversed.
- **Posting pass** and **calculation pass**: the two step sequences set out under O3 and O6, which many other operations run.
- **Whole-history loading**: every transaction of the account is available to the operation. **Since-last-posting loading**: only transactions from the posted-till date on are available (H5, H8).
- **Job transaction**: the batch runtime runs the work of a job inside one database transaction of its own (R7). Operations a job starts for each account join it. Only the workers of the interest job (O2) run apart from it, each in a database transaction of its own.
- **Money operation**: an operation of a person or program that goes through the full account record (O3 to O112), as opposed to the interest job (O1, O2), which works on a copy and writes directly.

## Held

### H1 Savings account transaction

One line of an account's history.

- Parts: own number, the account it belongs to, office, payment detail, type, date, amount, reversed (yes or no), running balance, cumulative balance, balance end date and number of days, the part of the amount that was overdraft, date entered, manual flag (yes or no), reversal-row flag (yes or no), number of the original transaction a reversal row stands for, reference, hold details (lien, release number, reason), charges paid, tax details, who created and changed it and when.
- Types: deposit, withdrawal, interest posting, withdrawal fee, annual fee, waived charge, paid charge, dividend, accrual, start, approval, rejection and withdrawal of a client transfer, written off, overdraft interest, withhold tax, escheat, hold, release.
- Interest postings and overdraft interest are both positive amounts. The type carries the sign.
- No part names the period a posting is for, the cutoff it pays through, or which component (credit or overdraft) of a period it is, other than its type and date.
- What makes one distinct: its own number only. Nothing held prevents two live postings with the same account, date and type.
- A transaction row is never removed by any operation found on an active account; it is flagged reversed.

### H2 Manual flag of a posting

- Yes when the posting was made for a period whose last day is the day before one of the split dates in use at the time (H7). Otherwise no.
- Postings made by the interest job carry no, because the job has no split dates (O2).
- A live posting with yes, of either type, supplies its own date as a split date to later passes made on the full account record.
- The interest job reads the stored flag from storage but does not carry it into its copy: every transaction in the job's copy has the flag no.

### H3 Reversal row

- A second row that mirrors a reversed transaction, flagged as a reversal row, with the number of the original. It is itself not flagged reversed.
- Made only when the setting for reversal rows is on (H8), or always by O12 and O13. It counts as nothing in balances, in the search for a period's posting and in interest.
- The interest job makes none.

### H4 Withhold tax transaction

- A debit dated on the same day as the posting it taxes, with the split by tax component when made on the full account record. The job stores the amount without the split.
- It names no posting. It is matched to one by date.

### H5 Savings account

- Parts: number, account number, external reference, client or group, office, product, deposit type (savings, fixed deposit, recurring deposit, and others), status (submitted, approved, active, transfer in progress, transfer on hold, matured, closed, rejected, withdrawn and others), sub-status (none, inactive, dormant, escheat, blocked, credits blocked, debits blocked), activation date, closing date, interest rate, overdraft allowed, overdraft interest rate, overdraft limit, minimum balances for interest, posting period (monthly, quarterly, biannual, annual), compounding period, calculation method, days in the year, start date of interest calculation, lock-in date, withhold tax on or off with its tax group, amount on hold, funds on hold for guarantees, accrued-till date, transfer of interest to a linked account.
- Summary parts: total deposits, withdrawals, interest earned, interest posted, overdraft interest, fees, penalties, withhold tax, account balance, last interest calculation date, **posted-till date**.
- The account balance is computed from the live transactions as deposits plus interest posted, less withdrawals, fees and penalties, overdraft interest and withhold tax.
- The posted-till date is the date of the last live posting in the order the transactions are held in memory. When there is no live posting it is left as it was. The interest job fills an empty one with the last interest calculation date, which is the business date of the run.
- A change counter, raised when the full account record is saved. The interest job neither reads nor raises it.
- What makes one distinct: its own number; the account number and the external reference are also unique.

### H6 Account charge

- A fee or penalty attached to an account: amount, due date, paid, waived, outstanding, active or not, recurring or not. Paying or waiving one adds a transaction (H1).

### H7 Interest period and split date (worked out, not stored)

- Periods are worked out anew on each pass, from the start date of interest calculation, else the activation date.
- A monthly period ends on the last day of the calendar month. For each period the split dates are tried in the order they are listed. The first split date D that is after the period's first day and not after its natural last day makes the period end on D minus one day and the next start on D. The list is not sorted.
- A split date that is the first day of a month does not split; the month before it then has a last day that is the day before a split date.
- Periods are produced while both the period start and the last period's end (moved to the next start) are on or before the date the pass runs up to. The last one can therefore end after that date.
- The date a period's posting gets is the period's last day when the setting "interest dated at the end of the period" is on, and the day after when it is off (H8).
- Split dates of a pass on the full account record: the dates of live manual postings among the loaded transactions, plus the as-on date given to O4. With the setting off, a manual posting carries the as-on date itself. With the setting on, it carries the day before the as-on date, and later passes use that day as the split date, so the period then ends one day before it.
- The interest job has the code to collect split dates in the same way, and collects none because of H2.
- Operations hand the calculation different precision: 10 significant digits with the institution's rounding in the interest job, posting by hand and modifying a transaction; 15 in calculating interest, undoing and reversing; 16 with rounding half to even in deposits, withdrawals, charges, client transfers and maturity. The daily interest itself is worked out with 16 digits in all of them. The result is rounded to the currency before it is compared with a posting.

### H8 Institution-wide settings

- **Interest dated at the end of the period**: on or off; delivered off. Read afresh by each pass, and for each account by the job.
- **Backdated transactions before the last posting allowed**: delivered on. When on, whole-history loading is used and no row lock is taken. When off, since-last-posting loading is used, with a row lock on the account in most operations.
- **Days of tolerance for the previous setting**: delivered off with 0 days.
- **Reversal rows for corrected transactions**: delivered off. Read by deposits and withdrawals only.
- **First month of the financial year**: January when off.
- Settings for holidays and non-working days, read by charges.

### H9 Business date

- One per institution. Equal to the calendar date of the institution's time zone unless the business date feature is on, in which case it is the stored one.

### H10 Savings product and its accounting mapping

- Product terms are copied to an account when the application is made. The accounting mapping, which includes the interest receivable account, is read from the product each time the job runs.

### H11 Scheduled job

- Name, active or not, schedule (delivered: every midnight, institution's time zone, for the interest job), next run time, currently running flag, node, last error, parameters (delivered: 10 workers, 100 accounts each), run history. A second set of run records is kept by the batch runtime.

### H12 Command record

- One for each change asked for through the interface: action, target, body, person, status (under processing, processed, awaiting approval, rejected, error), the result, and an idempotency key.

### H13 Account transfer record

- Links a withdrawal on one side to a deposit or loan transaction on the other: from, to, amount, date, reversed. An interest transfer marks the withdrawal's number as excluded from the interest-bearing balance.

### H14 Accounting entries

- Debit and credit lines naming the savings transaction they come from.

### H15 Accrual transaction and accrued-till date

- A transaction of type accrual, dated on the last day of a period, and the date on the account. Accruals do not count as postings in any search for a period's posting.

## Operations

### O1 Run the month-end interest job

Started by the schedule, by a person (O126), by the run of missed jobs (O127, O130) or by a restart after an interruption (O125). Given the number of workers and of accounts per worker.

1. Reads the setting on backdated transactions once, for the whole run.
2. Reads a page of accounts: active accounts with a number above the last one, up to workers times accounts per worker, of any deposit type, together with their transactions (all of them, or those from the posted-till date on when backdating is off), the product's accounting mapping and the tax group. Accounts whose posted-till date is on or after the business date are left out after the page was cut, as are accounts without transactions that qualify. The page query states no order for the accounts it cuts.
3. If this first page is empty, the run ends as completed with nothing done.
4. Takes a page from its queue. Starts, side by side, one reader and several workers:
   - the reader reads further pages into the queue until it holds two or a page comes back empty;
   - each worker gets a part of the page (O2). An account is never split over two parts.
5. Waits for the workers in turn. If one failed or the wait was interrupted, writes this to the log and stops waiting for those after it.
6. Repeats from step 4 until the queue is empty.

Pages read in step 4 are read before the current page's workers have finished. Between the read of an account and its write in O2 any other operation can change the account.

Ends:

- Always reported as completed once the queue is empty, also when some or all parts failed. The failed parts' accounts hold what they held before.
- If the first page cannot be read, the run fails with nothing changed.
- Stopped partway (process ends): parts already finished stay; parts in progress are undone by the database; the rest is untouched.

### O2 Post one part of a page in the interest job

Started by O1. Given the accounts as read earlier. One database transaction for the whole part.

1. For each account, compares the posted-till date in the copy with the business date less one day. If it is on or after, skips the account.
2. If the account has an interest rate above zero, or allows overdraft with an overdraft interest rate above zero, works on the copy only (otherwise the account goes on to step 3 as read):
   1. Reads the setting on the posting date and the first month of the financial year.
   2. Start: the posted-till date when backdating is off and there is one, else the start date of interest calculation, else the activation date.
   3. Recomputes running balances in date order. Every live stored transaction other than an accrual whose overdraft part comes out different is flagged reversed in the copy and replaced with a new one of the same type, date and amount. This includes postings.
   4. Works out the periods up to the business date without any split date (H7).
   5. For each period, works out the components. When overdraft is allowed and the product has an interest receivable mapping, there are two: transactions with a negative running balance (overdraft) and transactions with a positive running balance (credit). Each is taken from the non-posting transactions whose calendar month equals the month of the period's first day; the year is not compared. Which goes first depends on the first transaction of that month with a balance other than zero, and the second starts from the closing balance of the first. In all other cases there is one component from all live non-posting transactions, marked as not overdraft.
   6. Leaves out a component that has no transactions, or whose opening and closing balances are both zero.
   7. For each remaining component whose posting date (H7) is on or before the business date, looks for its live posting in the copy (I3).
      - None: adds a credit posting when the interest is zero or more, or an overdraft interest posting of the positive amount when below zero. Adds withhold tax when it applies to the account and the tax is above zero.
      - Found with the same signed amount: leaves it.
      - Found with another amount: flags it reversed, flags the first live withhold tax on that date reversed, adds a new posting chosen by sign, and a new withhold tax only if there was one before.
   8. A live posting on a date that belongs to no period worked out, and a second live match on a date, are not touched.
   9. If anything was added or replaced, recomputes running balances again as in 2.3. Recomputes the summary.
3. A failure caused by a concurrent change is tried again up to 3 times; the calculation works on the same copy object each time. Any failure for an account is kept, and the other accounts of the part are still worked out.
4. If any account failed, nothing is written for the whole part and the part ends as failed.
5. If no account in the part has a new transaction with an amount other than zero, nothing is written at all, including reversals and summaries.
6. Otherwise writes for all accounts of the part, in this order:
   1. Overwrites each account's summary, including balance and posted-till date, by account number.
   2. Adds the new transactions whose amount is not zero, each with a new random reference and the manual flag no.
   3. Overwrites, by transaction number, every other transaction of the copies: reversed flag, amount, overdraft part, balances and reversal-row flag, all as in the copy. New transactions with an amount of zero have no number, and this step matches no row for them.
   4. Reads the new transactions back by reference.
   5. Adds two accounting entries for each new transaction when the product has savings control and interest accounts. Adds none for a transaction flagged reversed.

The writes do not check whether the account or a transaction changed since it was read.

Ends: written as a whole; or failed with nothing of the part changed. Accounts skipped or without interest hold what they held, except that the second kind has its summary and transactions rewritten when step 6 runs for the part.

### O3 Post interest on a savings account by hand

Started by a person or program with permission. Given the account. One database transaction.

1. Reads the setting on backdated transactions. Reads the account; with backdating off, takes the row lock on the account and loads transactions from the posted-till date on, else loads all without a lock.
2. Refuses if the client or group is not active.
3. With backdating off, refuses a given date before the posted-till date.
4. If neither the interest rate nor (with overdraft allowed) the overdraft interest rate is above zero, goes to step 8 with nothing changed.
5. **Posting pass**, up to the business date:
   1. Runs the calculation pass (O6, step 3). If it yields no periods, the pass ends here.
   2. For each period whose posting date is on or before the business date, looks for the first live posting of either type on that date that is not a reversal row (I4).
   3. None: adds a credit posting when the interest is zero or more, or overdraft interest of the positive amount when below zero. The manual flag is yes when the day after the period's last day is a split date. For an ordinary savings account with withhold tax on and a credit above zero, adds withhold tax.
   4. Found with the same signed amount: leaves it.
   5. Found with another amount: flags it reversed, adds a reversal row when this pass was asked to, flags the first live withhold tax on that date reversed, adds a new posting chosen by sign, and new withhold tax only if there was one before.
   6. There is one component for each period, whatever the overdraft and mapping settings.
   7. Live postings on dates that belong to no period, and a second live posting on a date, are not touched.
   8. If anything was added or replaced, recomputes running balances (O6, step 3.1). Recomputes the summary.
6. Saves the new transactions, then the account (raising the change counter, which must still be the one read).
7. Adds accounting entries for new and newly reversed transactions.
8. Announces the event and reports success.

Zero-amount postings are stored here. No reversal rows are made here.

Ends: all of it stored; or refused or failed with nothing changed. When started through the interface, a failure on the change counter is tried again (R4).

### O4 Post interest by hand as on a date

Started by a person or program. Given the account, the marker "as on" and the date.

1. As O3 steps 1 to 3.
2. Refuses when there is no date, when it is before the activation date, when it is before the date of any loaded transaction (postings and reversed transactions included), or when it is after the business date.
3. As O3 steps 4 to 8, with the as-on date added as the last split date. The pass still runs up to the business date, so it also posts every other period that has fallen due.
4. The period that ends the day before the as-on date gets a posting with the manual flag yes. With the setting "interest dated at the end of the period" off it is dated on the as-on date, with it on the day before.

Ends as O3.

### O5 Post interest as on a date through the separate command

Started by a command of its own name. It runs the same steps as O4 from the same input. No part of the interface that sends this command was found in the project.

### O6 Calculate interest on a savings account

Started by a person or program. Given the account. One database transaction.

1. Reads the account as in O3 step 1.
2. Refuses if the client or group is not active.
3. **Calculation pass**, up to the business date:
   1. Recomputes running balances in date order. When interest applies to the account, a live stored transaction other than an accrual that has an overdraft part above zero, and whose overdraft part now comes out different, is flagged reversed and replaced with a copy of the same type, date, amount and manual flag (postings included), with a reversal row when the pass was asked for them. In all other cases the overdraft part is updated in place.
   2. If the account has an interest rate or an overdraft interest rate that applies, collects the split dates (H7), works out the periods and the interest of each from the non-posting live transactions. The result is a single signed amount for each period, credit and overdraft interest together.
   3. Updates total interest earned, the last calculation date and the rest of the summary.
4. Saves the transactions (with backdating off) and the account.

Adds no posting for a period and corrects none by amount. Ends: stored, or refused or failed with nothing changed.

### O7 Deposit into a savings account

Started by a person or program. Given account, date, amount, payment detail. One database transaction.

1. Reads the account as in O3 step 1. Refuses for an inactive client or group and, with backdating off, a date before the posted-till date.
2. Stores the payment detail.
3. Refuses when the account is blocked, blocked for credits, or does not allow deposits, or when the account is not active, the date is in the future, before activation or otherwise not allowed.
4. Adds the deposit. With whole-history loading, first flags all accruals dated on or after that date as reversed.
5. If the date is before the last posting (with whole-history loading: some live posting is dated strictly later; else: the date is before the posted-till date), runs the posting pass of O3 up to the business date. Otherwise runs the calculation pass of O6. Reversal rows follow the setting.
6. Saves the deposit, the transactions, the account; adds accounting entries; announces the event. For a member of a group-savings account, raises the parent's total. Stores a note if given.

A deposit dated on the same day as the last posting runs the calculation pass only.

Ends: stored, or refused or failed with nothing changed.

### O8 Deposit into several accounts of a group-savings arrangement

Started by a person or program. Given a list of member accounts with amounts. Runs O7 for each in turn in one database transaction. A refusal for one undoes all.

### O9 Withdraw from a savings account

Started by a person or program. Given account, date, amount, payment detail. As O7, with these differences:

- Refused when blocked for debits or when withdrawals are not allowed.
- Adds the withdrawal and, when there is one, a withdrawal fee. Accruals are treated as in O7.
- After the pass, refuses when the balance would become negative beyond what is allowed or beyond held amounts.
- For a member of a group-savings account, lowers the parent's total.

### O10 Forced withdrawal from a savings account

Started by a person or program with its own permission. As O9, with the balance check told that the withdrawal is forced, and its own event.

### O11 Undo a savings transaction

Started by a person or program, or by other operations (O43, O50, O57, O58). Given account and transaction. One database transaction when started through the interface.

1. Loads the account with its whole history, without the row lock whatever the setting.
2. Finds the transaction (I6). Refuses if it is not there, if it is dated before the posted-till date with backdating off, if it belongs to an account transfer (unless the caller is a transfer), if the deposit type does not allow it, if the account is not active, if it is a client transfer row or dated before the client or group transfer date.
3. Flags the transaction reversed. Any type can be given, postings included. Gives back a charge payment or waiver.
4. For a withdrawal, also flags the transaction with the next number reversed when that is a live withdrawal fee of the same account.
5. Refuses if the client or group is not active.
6. If the transaction is a deposit, withdrawal, charge, dividend or posting, and some live posting is dated strictly later, runs the posting pass of O3 up to the business date. Otherwise the calculation pass of O6. Undoing the latest posting therefore runs the calculation pass, and that period then has no live posting. The posted-till date becomes the date of the posting that is now last, or stays if none is left.
7. Refuses if the balance would become negative. Saves the account, adds accounting entries.

No reversal rows. Ends: stored, or refused or failed with nothing changed.

### O12 Reverse a savings transaction with a reversal row

Started by a person or program. Given account and transaction. One database transaction.

1. Reads the account as in O3 step 1. Finds the transaction. Refusals as O11 step 2, and also when it is already reversed.
2. Makes a reversal row, flags the transaction reversed, gives back charge payments.
3. For the transaction, runs the posting pass or the calculation pass by the same test as O11 step 6 (with since-last-posting loading, the test is against the posted-till date). Reversal rows are always made in this pass.
4. Checks the balance. Saves the account, then the reversal rows and the loaded transactions, then accounting entries.

### O13 Reverse all savings transactions with the same reference

Started as O12 with the marker "bulk". Finds every transaction with the same reference as the given one, across all accounts (I7), and runs O12 steps 2 to 4 for the whole list against the given account. The pass is run once for each transaction in the list.

### O14 Modify a deposit or withdrawal

Started by a person or program. Given account, transaction, new date, amount and payment detail. One database transaction.

1. Finds the transaction. Refuses anything other than a live deposit or withdrawal, and one that belongs to an account transfer.
2. Loads the account with its whole history, without the row lock. Refuses when not active.
3. Flags the transaction reversed, and the one with the next number when that is a live withdrawal fee of the account.
4. Adds a new deposit or withdrawal (with fee) and saves it.
5. If some live posting is dated strictly after the new date or the old date, runs the posting pass of O3 up to the business date, else the calculation pass. No reversal rows.
6. Refuses if the balance would become negative. Saves the account, adds accounting entries.

### O15 Hold an amount

Started by a person or program. Given account, amount, date, lien marker, reason. Reads the account as in O3 step 1, checks the balance and dates, adds a hold transaction, raises the amount on hold, saves. Runs neither pass.

### O16 Release a held amount

Started by a person or program. Given account and the hold. Finds the hold, refuses one already released, adds a release transaction, lowers the amount on hold, records the release on the hold, saves. Runs neither pass.

### O17 Activate a savings account

Started by a person or program, or by O18 and O21. Given account and date. One database transaction.

1. Loads the account with its whole history, without the row lock. Refuses unless approved, and for wrong dates.
2. Sets the status to active and the activation date.
3. If there is an opening amount, deposits it as O7 steps 3 to 6, dated on the activation date.
4. Pays charges due at activation. Only if there was one: runs the posting pass if some live posting is dated after the activation date, else the calculation pass.
5. Checks the balance, saves, adds accounting entries, announces the event.

### O18 Activate all accounts of a group-savings arrangement

Started by a person or program. Runs O17 for each member account in turn, then sets the parent's status.

### O19 Close a savings account

Started by a person or program. Given account, date, whether to withdraw the balance, whether to require a posting on that day. One database transaction.

1. Loads the account with its whole history, without the row lock. Refuses when linked to an active account.
2. If asked to require a posting, refuses unless a live posting of either type is dated on the closing date.
3. If asked, withdraws the whole balance on the closing date as O9, without a fee.
4. Refuses unless active, the date is not before activation or in the future, no transaction is dated later, and the balance is zero.
5. Sets the status to closed, saves, stores a note, announces the event, disables standing instructions.

A closed account is not read by the interest job.

### O20 Close all accounts of a group-savings arrangement

Started by a person or program. Runs O19 for each member account in turn, then sets the parent's status.

### O21 Open an active savings account with a new or activated client

Started by the creation or activation of a client that names a savings product. Creates, approves and activates an account in one go, then the deposit and charges of O17.

### O22 Propose the transfer of a client to another office

Started by a person or program. For each active savings account of the client, on the full record with whole history: refuses when a transaction is dated after the transfer date; adds a "transfer started" row, sets the status to transfer in progress, runs the calculation pass up to the transfer date, saves. The interest job does not read the account while the status is not active.

### O23 Accept a client transfer

Started by a person or program. For each account: adds a "transfer approved" row, sets the status to active, may change the officer, runs the calculation pass up to the transfer date, saves.

### O24 Reject a client transfer

Started by a person or program. For each account: sets the status to transfer on hold and saves. No transaction, no pass.

### O25 Withdraw a client transfer

Started by a person or program. For each account: adds a "transfer withdrawn" row, sets the status to active, runs the calculation pass up to the transfer date, saves.

### O26 Mark a savings account inactive

Started by the job for inactive and dormant accounts, for each account it finds. O26, O27 and O28 of one run share the job transaction; the first failure ends the job as failed. Loads whole history without the row lock, sets the sub-status, pays active no-activity charges on the business date, recomputes running balances (O6 step 3.1) and the summary, saves, adds accounting entries. Does not work out interest or posting periods.

### O27 Mark a savings account dormant

Started by the same job after O26. Sets the sub-status and saves.

### O28 Escheat a savings account

Started by the same job after O27. Sets the status to closed and the sub-status to escheat. If the balance is above zero adds an escheat transaction for the whole of it on the business date. Recomputes running balances and the summary, saves, adds accounting entries. Posts no interest.

### O29 Block a savings account

Started by a person or program with a reason. Sets the sub-status to blocked and saves. The status stays active, so the interest job still reads it. O3, O4 and O6 do not check the block.

### O30 Unblock a savings account

Started by a person or program. Clears the sub-status and reason and saves.

### O31 Block debits on a savings account

Started by a person or program with a reason. Sets the sub-status and saves. Withdrawals are then refused; postings are not checked against it.

### O32 Unblock debits on a savings account

Started by a person or program. Clears the sub-status and saves.

### O33 Block credits on a savings account

Started by a person or program with a reason. Sets the sub-status and saves. Deposits are then refused; postings are not checked against it.

### O34 Unblock credits on a savings account

Started by a person or program. Clears the sub-status and saves.

### O35 Turn withhold tax on or off for an account

Started by a person or program. Changes the setting on the account. Refuses when the account has no tax group. Earlier postings and tax rows stay as they are.

### O36 Assign an officer to a savings account

Started by a person or program. Changes the officer and saves the account. Transactions are not changed.

### O37 Unassign the officer of a savings account

Started by a person or program. Clears the officer and saves the account.

### O38 Move the accounts of a group or centre to another officer

Started by a person or program. Changes the officer on each account.

### O39 Add a charge to a savings account

Started by a person or program. Loads whole history without the row lock, checks dates and account, adds the charge, saves the account. No transaction, no pass.

### O40 Change a charge

Started by a person or program. Changes amount or due date of an unpaid charge and saves it. No transaction, no pass.

### O41 Waive a charge

Started by a person or program. Reads the charge and its account without the row lock on the account, loads transactions by the setting on backdating. Adds a waiver row. If the charge's due date is before the last posting runs the posting pass of O3 up to the business date, else the calculation pass. Checks the balance, saves, adds accounting entries. No reversal rows.

### O42 Remove a charge

Started by a person or program. Takes the charge off the account and saves. No pass.

### O43 Inactivate a recurring charge

Started by a person or program. Refuses a charge that is not recurring or is due. While it is overpaid, undoes its last payment by O11, with the pass that brings. Then marks the charge inactive.

### O44 Pay a charge

Started by a person or program, and by O45, O46 and O47. Given charge, date, amount.

1. Refuses holidays and non-working days according to the settings.
2. Reads the charge and its account with whole history, without the row lock. Checks the overdraft limit against the last live transaction up to that date.
3. Adds the payment row and marks the charge paid.
4. If some live posting is dated strictly after the payment date runs the posting pass of O3 up to the business date, else the calculation pass. No reversal rows.
5. Checks the balance, saves, adds accounting entries.

### O45 Pay due savings charges by job

Started by the schedule or by hand. For each due charge: while not fully paid and due before the business date, runs O44 steps 2 to 5 dated on the business date. A failure is noted and the others go on; the job then ends as failed. All charges share the job transaction, and the project does not state what of it is kept when one failed.

### O46 Apply the annual fee by hand

Started by a person or program. While the fee's due date is before the business date, runs O44 steps 2 to 5 dated on each due date.

### O47 Apply annual fees by job

Started by the schedule or by hand. Runs O46 for each due annual fee, all in the job transaction. Failures are logged and the others go on. What is kept after a failure is not stated in the project.

### O48 Add accruals for savings by job

Started by the schedule or by hand, with a date. One database transaction for all accounts.

1. Reads the list of accounts with interest. Leaves out ordinary savings accounts with overdraft allowed that have no interest receivable mapping.
2. For each: loads whole history without the row lock. Works out periods from the accrued-till date, else activation, to the given date, with the dates of live manual postings as split dates.
3. Adds an accrual row on the last day of each period that has no live one and whose amount is not zero.
4. Sets the accrued-till date to the date it started from, saves, adds accounting entries.
5. A failure for an account is collected, the others go on, and the job then ends as failed. The code does not say what of the shared transaction is kept then.

Postings are not changed.

### O49 Pay share dividends into savings

Started by the job for share dividends, or by hand. For each dividend due: loads the linked savings account with whole history without the row lock and runs O7 steps 3 to 6 with type dividend on the business date, in the job transaction.

### O50 Transfer between savings accounts

Started by a person or program, or by other operations (O54, O55, O68, O69, O82 to O86). Given from, to, date, amount. Runs O9 on the first account and O7 on the second, both with whole history and without the row lock, then stores the transfer record. One database transaction. The later reversal of a transfer runs O11 on each savings side.

### O51 Transfer from a savings account to a loan

Started by a person or program, or by a standing instruction. Runs O9 on the savings account, then a repayment or charge payment on the loan, then stores the transfer record. One database transaction.

### O52 Transfer from a loan to a savings account

Started by a person or program. Refunds on the loan, then runs O7 on the savings account, then stores the transfer record. One database transaction.

### O53 Refund an overpaid loan to savings by transfer

Started by a person or program. Refunds the overpaid amount on the loan, then O7 on the savings account, then the transfer record.

### O54 Run standing instructions by job

Started by the schedule or by hand. For each due instruction runs O50 or O51 on the business date and records success or failure, all in the job transaction. A failure of one does not stop the others; the job then ends as failed.

### O55 Transfer posted interest to the linked account by job

Started by the schedule or by hand.

1. Lists live credit interest postings of accounts set to transfer interest, dated after the last live withdrawal (or activation) and after lock-in or activation, each with amount and linked account.
2. For each: runs O50 for the amount, marked as an interest transfer.
3. Failures for validation or balance are noted, the others go on, and the job then ends as failed.

All transfers share the job transaction. The list is read once before the first transfer. The posting itself is not marked as transferred.

### O56 Disburse a loan to a savings account

Started by a person or program. Disburses the loan, then runs O7 on the savings account through a transfer. Also moves charges due at disbursement when paid from savings. One database transaction with the disbursement.

### O57 Undo a loan disbursement

Started by a person or program. Reverses the transfers of the loan: O11 on each savings transaction concerned, told that transfers may be undone. Same database transaction as the loan.

### O58 Adjust or undo a loan transaction that came from savings

Started by a person or program. Reverses the transfer of that loan transaction as O57.

### O59 Pay a loan charge from savings

Started by a person or program. Runs O51 for the charge from the linked savings account.

### O60 Pay due loan charges from savings by job

Started by the schedule or by hand. Runs O59 for each due charge set to be paid from the linked account, in the job transaction.

### O61 Prepare an outgoing interoperable payment

Started by an outside payment system. Finds the account by external reference, without the row lock. Refuses for too little balance or a live hold with the same transfer code. Adds a hold row, raises the amount on hold, saves. No pass.

### O62 Commit an outgoing interoperable payment

Started by an outside payment system. Finds the account the same way. Refuses if a withdrawal with the code exists or the hold is missing or of another amount. Adds a release row, lowers the amount on hold, then runs O9 dated on the business date. One database transaction.

### O63 Commit an incoming interoperable payment

Started by an outside payment system. Refuses if a deposit with the code exists. Runs O7 dated on the business date.

### O64 Release a prepared interoperable payment

Started by an outside payment system. Finds the hold, adds a release row, lowers the amount on hold, saves. No pass.

### O65 Hold guarantor funds on a savings account

Started when a loan with guarantors is approved. Raises the funds on hold for guarantees and adds a record of the hold in its own list. No transaction (H1), no pass.

### O66 Release guarantor funds

Started by loan events such as a repayment, the undo of an approval and a write-off. Lowers the funds on hold for guarantees. No transaction, no pass.

### O67 Recover from guarantors

Started by a person or program. Transfers from the guarantor's savings account to the loan (O51) and releases the hold.

### O68 Activate a fixed deposit

Started by a person or program, or on reinvestment (O86). Loads the account with whole history without the row lock. Sets it active. Takes the deposit and activation charge by O70 or, with a linked savings account, by O50. Then the posting pass if the activation date is before the last live posting, else the calculation pass. Works out maturity date and amount, saves, adds accounting entries.

### O69 Activate a recurring deposit

Started by a person or program. As O68, with the first instalment, and the schedule worked out when activation and submission are on different days.

### O70 Deposit into a fixed deposit

Started by a person or program. Loads the account without the row lock and runs O7 steps 3 to 6 with whole history.

### O71 Deposit into a recurring deposit

Started by a person or program. As O70, then pays activation charges due, updates the instalment schedule and works out the maturity date and amount again.

### O72 Change the instalment amount of a recurring deposit

Started by a person or program. Changes the recommended amount from a date on. No transaction, no pass.

### O73 Withdraw from a fixed or recurring deposit

Started by a person or program. Loads the account without the row lock and runs O9 with whole history. Refused for deposit types and dates that do not allow it.

### O74 Calculate interest on a fixed deposit

Started by a person or program. The calculation pass of O6 up to the business date or the day before maturity, whichever is earlier, with whole history and no row lock; saves the account.

### O75 Calculate interest on a recurring deposit

Started by a person or program. As O74 for a recurring deposit.

### O76 Post interest on a fixed deposit by hand

Started by a person or program. Given the account only. One database transaction.

1. Loads the account with whole history, without the row lock. Refuses for an inactive client or group.
2. Runs the posting pass of O3, whatever the interest rate, with periods up to the business date or the day before maturity, whichever is earlier. There is no as-on date and no withhold tax in the pass.
3. Saves the account and adds accounting entries.

### O77 Post interest on a recurring deposit by hand

Started by a person or program. As O76; here postings are also limited to dates up to the day before maturity.

### O78 Undo a fixed deposit transaction

Started by a person or program. Always refused. Nothing changes.

### O79 Undo a recurring deposit transaction

Started by a person or program. As O11 without the withdrawal fee step, then the maturity amount, schedule and overdue instalments are worked out again. Limited to the day before maturity.

### O80 Modify a fixed deposit transaction

Started by a person or program. Always refused. Nothing changes.

### O81 Modify a recurring deposit transaction

Started by a person or program. As O14 without the withdrawal fee step, then as the end of O79.

### O82 Close a fixed deposit at maturity by hand

Started by a person or program. Given account, date, and what to do with the money. One database transaction.

1. Loads the account without the row lock. Refuses for wrong status or dates.
2. **Maturity posting**: works out periods up to the maturity date. A posting date after maturity is moved to the maturity date. For each period looks for the first live posting of either type on the date. None: adds a credit posting of the signed amount. Found with another amount: flags it reversed and adds a credit posting. The type is always credit. Withhold tax is then set once for the total.
3. Withdraws the balance, transfers it to savings (O50), or withdraws it and opens a new deposit with it.
4. Sets the status to closed and saves.

### O83 Close a recurring deposit at maturity by hand

Started by a person or program. As O82; periods run up to the day before maturity or, without a maturity date, before the closing date.

### O84 Close a fixed deposit before maturity

Started by a person or program.

1. Loads the account without the row lock. Refuses for wrong status or dates.
2. Works out the interest up to the day before closing at the pre-closure rate. Adds one credit posting on the closing date for the difference between it and the total of the live credit postings, when that is not zero; the difference can be negative. It does not look for a posting already on that date and reverses none.
3. Sets withhold tax, withdraws or transfers the balance, sets the status and saves.

### O85 Close a recurring deposit before maturity

Started by a person or program. As O84.

### O86 Mature fixed deposits by job

Started by the schedule or by hand. For each active fixed deposit with a maturity date on or before the business date: sets the status to matured and runs the maturity posting of O82 step 2. With an instruction to reinvest or transfer, runs the maturity posting again, then moves the money, and for a reinvestment opens and activates a new deposit with a deposit on the maturity date. Saves. All deposits share the job transaction. A failure for one is logged and the others go on; what is kept then is not stated in the project.

### O87 Mature recurring deposits by job

Started by the same job. For each: sets the status to matured and runs the maturity posting of O83. Saves.

### O88 Propose the transfer of a client's fixed deposits

Started with O22. For each fixed deposit of the client: the same steps as O22, with the calculation pass and never the posting pass.

### O89 Add a charge to a deposit account

Started by a person or program. As O39.

### O90 Change a charge of a deposit account

Started by a person or program. As O40.

### O91 Waive a charge of a deposit account

Started by a person or program. As O41 with whole history.

### O92 Remove a charge of a deposit account

Started by a person or program. As O42.

### O93 Pay a charge of a deposit account

Started by a person or program. As O44.

### O94 Pay a due charge of a deposit account

A step that pays a due charge of a deposit account on the business date, as O44. No job that starts it was found; O45 uses the savings version for the charges it lists.

### O95 Take mandatory savings on a collection sheet

Started by a person or program. For each line deposits into the savings or recurring deposit account named, as O7 or O71 with whole history and no row lock. One database transaction for the sheet.

### O96 Generate recurring deposit schedules by job

Started by the schedule or by hand. Adds future instalments. No transaction, no pass.

### O97 Submit a savings application

Started by a person or program, or an import (O118). Creates an account with status submitted, with terms copied from the product or given. No transaction.

### O98 Submit a group-savings application

Started by a person or program. As O97 for each member, with a parent record.

### O99 Modify a savings application

Started by a person or program. Changes terms, including rates, overdraft and posting period. Refused unless the status is submitted, that is before any transaction.

### O100 Modify a group-savings application

Started by a person or program. As O99 for each member.

### O101 Approve a savings application

Started by a person or program. Sets the status to approved. No transaction.

### O102 Undo the approval of a savings application

Started by a person or program. Sets the status back to submitted.

### O103 Reject a savings application

Started by a person or program. Sets the status to rejected.

### O104 Withdraw a savings application by the applicant

Started by a person or program. Sets the status to withdrawn.

### O105 Delete a savings application

Started by a person or program. Removes the account with its notes and anything it owns. Refused unless the status is submitted.

### O106 Submit a fixed deposit application

Started by a person or program, or an import (O120). As O97 with the deposit terms.

### O107 Modify a fixed deposit application

Started by a person or program. As O99.

### O108 Approve a fixed deposit application

Started by a person or program. As O101.

### O109 Undo the approval of a fixed deposit application

Started by a person or program. As O102.

### O110 Reject a fixed deposit application

Started by a person or program. As O103.

### O111 Withdraw a fixed deposit application

Started by a person or program. As O104.

### O112 Delete a fixed deposit application

Started by a person or program. As O105.

### O113 Change a savings product or its accounting mapping

Started by a person or program. Changes product terms, which existing accounts do not follow, and the accounting mapping, which the interest job reads live. Adding or taking away the interest receivable mapping changes how many components the job works out for accounts with overdraft from its next page read on.

### O114 Change an institution-wide setting

Started by a person or program. Changes H8. Each later pass uses the new value. No stored posting is changed. A posting made under the other value of the posting date setting stays on its date, and later passes look on the new date.

### O115 Set the business date

Started by a person or program, when the feature is on. Changes H9. It can be set to any date given.

### O116 Advance the business date by a day by job

Started by the schedule or by hand. Raises the business date by one day.

### O117 Add a note, document or custom field to an account

Started by a person or program. Adds these beside the account. Changes no part of H1 or H5.

### O118 Import savings accounts from a file

Started by a person uploading a file. For each row sends O97, O101 and O17 one after another, each as its own command. A failed row is marked in the file and the next goes on; what was done for that row stays.

### O119 Import savings transactions from a file

Started by a person uploading a file. For each row sends O7 or O9 as its own command. Failed rows are marked. Uploading the same file again sends all rows again.

### O120 Import fixed and recurring deposits and their transactions from a file

Started by a person uploading a file. For each row sends O106, O108 and O68, or O138, O140 and O69, or O71, and closings where given, each as its own command.

### O121 Run several commands in one request

Started by a program. Runs a list of commands in order, among them creating savings accounts, their transactions, corrections and charges. Either each in its own database transaction, or all in one that is undone as a whole when one fails.

### O122 Approve a command that awaited a second person

Started by a second person. With the approval step on for an action, the first request is carried out and undone, and its record kept. On approval the action runs from the stored input against what is held then.

### O123 Bring the database up to date at start-up

Started when the application starts, for each institution, when enabled. Runs each change script not yet recorded. Those that touch transactions add the reversal-row flag (all existing rows: no), the number of the original, the date entered (filled from the creation date) and the audit columns. None adds, removes or reverses a posting.

### O124 Schedule jobs at start-up

Started when an instance that manages batch jobs starts. For each active job of each institution clears the running flag and creates the schedule.

### O125 Restart interrupted job runs at start-up

Started when an instance starts. Finds batch runs recorded as still running and starts them again through the batch runtime, not through the check of the running flag in O126.

### O126 Start the interest job by hand

Started by a person or program, for one job. Given optional parameters. Asks the scheduler to run it at once. Before the work starts, the job's record is read under a lock: the run is given up when the running flag is set, else the flag is set and that is stored. After the run the flag is cleared and the history written. Scheduled runs go through the same check; they are also given up when the scheduler is suspended.

### O127 Start the scheduler

Started by a person. Turns scheduling on and runs jobs that were missed meanwhile, if so set.

### O128 Stop the scheduler

Started by a person. Turns scheduling off. A run in progress goes on.

### O129 Change a job's schedule, activity or parameters

Started by a person. Changes H11 and schedules the job again.

### O130 Run jobs flagged as mismatched by job

Started by the schedule or by hand. Starts each job on its list that belongs to this instance, as O126.

### O131 Propose the transfer of a client's recurring deposits

Started with O22. As O88 for each recurring deposit.

### O132 Accept the transfer of a client's fixed deposits

Started with O23. For each fixed deposit of the client: the same steps as O23, never the posting pass.

### O133 Accept the transfer of a client's recurring deposits

Started with O23. For each recurring deposit of the client: the same steps as O23, never the posting pass.

### O134 Reject the transfer of a client's fixed deposits

Started with O24. For each fixed deposit of the client: the same steps as O24, never the posting pass.

### O135 Reject the transfer of a client's recurring deposits

Started with O24. For each recurring deposit of the client: the same steps as O24, never the posting pass.

### O136 Withdraw the transfer of a client's fixed deposits

Started with O25. For each fixed deposit of the client: the same steps as O25, never the posting pass.

### O137 Withdraw the transfer of a client's recurring deposits

Started with O25. For each recurring deposit of the client: the same steps as O25, never the posting pass.

### O138 Submit a recurring deposit application

Started by a person or program, or an import (O120). As O106 for a recurring deposit.

### O139 Modify a recurring deposit application

Started by a person or program. As O107 for a recurring deposit.

### O140 Approve a recurring deposit application

Started by a person or program. As O108 for a recurring deposit.

### O141 Undo the approval of a recurring deposit application

Started by a person or program. As O109 for a recurring deposit.

### O142 Reject a recurring deposit application

Started by a person or program. As O110 for a recurring deposit.

### O143 Withdraw a recurring deposit application

Started by a person or program. As O111 for a recurring deposit.

### O144 Delete a recurring deposit application

Started by a person or program. As O112 for a recurring deposit.

## Identification

### I1 Accounts of a page in the interest job (O1)

By status active and account number above the last one seen, up to a fixed count, with no order stated for the cut. None, one or many. Takes those returned, less those posted up to the business date or later and those without a qualifying transaction. The last account number seen is the highest in the ordered result.

### I2 Account in the money operations

By its number. None (refused) or one. The interoperable operations (O61 to O64) find it by an external reference: none (refused) or one. Charges (O41, O43, O44) find it through the charge. O95 finds it by its number.

### I3 Existing posting of a component in the interest job (O2)

Among the transactions in the copy, live and not a reversal row, by posting date and:

- for an ordinary savings account with overdraft allowed: the exact type, overdraft interest for a component marked overdraft and credit interest for one that is not. This holds with or without the interest receivable mapping. Without the mapping the single component is marked as not overdraft also when its interest is below zero, so only a credit posting is looked for.
- otherwise: either type.

None, one or several. Takes the first in the order held (as read, by date, then creation time, then number; new ones last). Neither period nor manual flag is looked at.

### I4 Existing posting of a period on the full account record (O3, O4 and every posting pass)

Among the loaded transactions, by posting date and either type, live and not a reversal row. None, one or several. Takes the first in the order held. The order of whole-history loading is not stated for this search; with since-last-posting loading it is date, creation time, number.

### I5 Withhold tax to a posting (O2, O3)

Among live tax rows gathered at the start of the pass, by date. None, one or several. Takes the first.

### I6 Transaction to undo, reverse, modify or release

By its number and account number. None (refused) or one. The withdrawal fee that goes with a withdrawal is found by the next number and account: none or one, and taken only when it is a live withdrawal fee.

### I7 Transactions to reverse together (O13)

By reference, across all accounts. One or several; takes all. Postings made on the full account record have no reference; those made by the job each have their own.

### I8 New transactions read back by the interest job (O2)

By the random references just written. One for each expected.

### I9 Split dates (O3, O4, O6, O48 and every pass on the full record)

By live, manual flag yes, either posting type. None, one or several; takes all, in the order held, the as-on date last. With whole-history loading, reversal rows are left out; with since-last-posting loading they are not looked at. Postings before the posted-till date are not loaded in the second case.

### I10 Last posting, to decide between the two passes

- Whole-history loading: whether any live posting is dated strictly after the transaction's date. None, one or several; one is enough.
- Since-last-posting loading: the posted-till date on the account. None (then the calculation pass) or one.

### I11 Posting on the closing date (O19)

Any live posting of either type on that date. None (refused) or some.

### I12 Hold, withdrawal or deposit of an interoperable payment

Among the account's transactions by transfer code and type. None, one or several; takes the first.

### I13 Interest to transfer (O55)

Live credit interest postings after the last live withdrawal and after lock-in or activation. None, one or several; takes all.

### I14 Accrual of a period (O48)

By date and type accrual. None, one or several. A new one is added when there is none, or when all on that date are reversed.

### I15 Deposits that mature (O86, O87)

By status active and maturity date on or before the business date. None, one or many; takes all.

### I16 Job to run

By its number or name. None (refused) or one.

### I17 Command already sent

By idempotency key with action and target. None or one. One already processed gives the earlier result back; one under processing is refused and tried again (R4). Without a key in the request, each request gets a new one.

### I18 Transfers of a loan or loan transaction (O57, O58)

By loan or loan transaction, live. None, one or several; takes all.

## Together

### T1 The interest job with a second run of itself (O1 with O1, O126, O127, O130)

Kept apart by the running flag, set under a lock on the job's record before the work starts. The later run is given up and does not wait. The flag is cleared at start-up of an instance that schedules jobs (O124). Within one instance the scheduler is also told not to run the same job entry twice at once.

### T2 The interest job with its restart after an interruption (O1 with O125)

The restart does not go through the running flag. It can be in progress together with a scheduled run or one started by hand. Nothing else in the code keeps them apart. The skip in O2 step 1 looks at the posted-till date read with the page.

### T3 Parts and pages within one run (O2 with O2, O2 with the reader in O1)

Parts of a page run at once on different accounts. The reader reads later pages while parts write. Accounts of a later page have higher numbers than the last account of the page before it, as returned. When a wait was cut short (O1 step 5), parts of an earlier page can still be in progress while the next page is posted; they hold different accounts.

### T4 The interest job with posting by hand (O2 with O3, O4, O5, O76, O77)

Can be in progress at once on the same account. The job takes no lock when reading and compares nothing when writing.

- The operation by hand stores first, after the job read the account: the job goes on with its earlier copy. It overwrites the summary and the transactions it knows, sets their reversed flag to the value in its copy, and adds the postings it worked out. Rows added by hand meanwhile are not in its copy and are left alone.
- The job writes first, while the operation by hand has the account loaded: the change counter was not raised, so the check on saving passes. The operation goes on with what it had loaded and stores its own postings.
- With backdating off, the operation by hand holds the row lock until it ends. The job's read does not wait for it. The job's overwrite of the account row waits until the lock is released and then goes ahead with the values it has.
- If the job reads after the operation by hand is stored, it leaves the account out when the posted-till date is on or after the business date less one day; else it works from what is stored.

### T5 The interest job with every other operation that adds or reverses transactions (O2 with O6 to O14, O17 to O23, O25, O26, O28, O41, O43 to O64, O67 to O71, O73 to O75, O79, O81 to O88, O91, O93 to O95, O131 to O133, O136, O137)

Same as T4, for the same reason. Operations that change the status away from active keep the account out of pages read later, not out of one already read.

### T6 The interest job with operations that change the account without touching interest (O2 with O15, O16, O24, O27, O29 to O40, O42, O65, O66, O72, O89, O90, O92, O96, O117, O134, O135)

Can be in progress at once. The job writes only the summary, the posted-till and calculation dates and who changed it last on the account, and the listed parts of the transactions it read. The amounts on hold, sub-status, officer and charges are not among them.

### T7 Two money operations on the same account, backdating allowed (as delivered) (O3 to O95 with each other and with themselves, where they change the account; also O131 to O137)

Both can be in progress. Neither takes a lock on reading. When both save the account record, the one that saves later finds a changed counter and fails, with nothing of it stored. If it came through the interface and is not part of one database transaction with other commands, it is run again from its input, up to 3 times in all, and then reads what the first left. Started by a job, by a transfer inside a job or by a combined request in one transaction, it is not run again by this; the job notes or logs the failure.

Whether a save that adds a transaction and changes no part of the account record itself also raises the counter is up to the persistence library; the project's files do not state it. Every posting or calculation pass sets the last calculation date and the summary.

### T8 Two money operations on the same account, backdating off, both taking the row lock (O3 to O10, O12, O13, O15, O16 with each other and with themselves)

Kept apart by the row lock, taken when the account is read and held to the end. The later one waits, then reads what the first left. If the wait is longer than the database allows, it fails, and is run again as in T7.

### T9 A money operation with the row lock and one without it, backdating off (O3 to O10, O12, O13, O15, O16 with O11, O14, O17 to O64, O67 to O95, O131 to O137)

The second kind reads without waiting. When it saves, it waits for the lock and then meets the changed counter as in T7. When it saved first, the locking one reads the new state. O41 loads transactions by the setting but its account is read through the charge without the lock.

### T10 Two deposits, withdrawals or other operations of the same kind repeated with the same input (each of O3 to O95 with a second run of itself one after the other)

Not a matter of overlap: the second run finds what the first stored. Posting passes look for the period's posting by date (I4). A request repeated with the same idempotency key is answered with the first result (I17). Without one it is carried out again.

### T11 Undo or modify a posting or transaction with posting by hand (O11, O12, O13, O14 with O3, O4)

As T7 or T9. The one that comes later in sequence works from the stored state: after the undo of a manual posting its date is no longer a split date, so the next pass on the full record works out the month without that split.

### T12 Transfers between two accounts (O50 with O50 in the opposite direction, and O51 to O60 on a shared account)

Can be in progress at once. Each account's counter is checked on saving, as in T7. The two sides are stored in one database transaction, so a failure on one undoes both.

### T13 The accrual job with money operations (O48 with O3 to O95)

Both can be in progress. The accrual job loads each account without a lock and saves it with the counter check, as in T7. Its database transaction covers all accounts, so what it saved is stored for others only when it ends. The same holds for O26 to O28, O45, O47, O49, O54, O55, O60, O86 and O87, which share a job transaction; from its first write to a row until the job ends, another writer of that row waits.

### T14 Jobs with each other (O45, O47, O48, O49, O54, O55, O60, O86, O87, O96, O116 with each other and with O1)

Different jobs can run at the same time, in the same or other scheduler groups or instances. The running flag is per job. The delivered groups run one job at a time each; the interest job is delivered in group 1. A second run of the same job is given up as in T1. On the same account they meet as in T5 or T7.

### T15 Changing a setting with a posting run (O114 with O1, O2 and every pass)

Can be in progress at once. The job reads the setting on backdating once at its start for calculation, and again for each account when it reads a page. It reads the posting date setting for each account. A change midway means that some accounts of one run follow the old value and some the new. Passes on the full record read their settings at their start.

### T16 Changing the business date with a posting run (O115, O116 with O1, O2 and every pass)

Can be in progress at once. The interest job is started with business dates among its parameters and hands them to its workers. A money operation takes the dates in force when its request came in.

### T17 Changing a product or its mapping with a posting run (O113 with O1, O2)

Can be in progress at once. The mapping is read with each page. A page already read keeps the old one. Passes on the full record do not look at the mapping when they work out components.

### T18 Applications before activation with everything else (O97 to O112, O138 to O144 with O1 to O95)

They work on accounts that are submitted or approved. The interest job reads active accounts only, and posting passes run on activated accounts. Approval, activation, change and deletion of the same account at once meet as in T7: the later save fails.

### T19 Imports and combined requests with everything else (O118 to O122)

Each row or command is one of the operations above and meets others as that operation does. In a combined request in one database transaction, the changes of its earlier commands are seen by its later ones and by nobody else until the end.

### T20 Start-up operations with everything else (O123 to O125)

The database is brought up to date before the instance takes work. Other instances can be running against the same database then. O124 clears the running flag whatever other instances are doing. For O125 see T2.

### T21 Operations on the scheduler with the interest job (O126 to O130)

A run in progress goes on when the scheduler is stopped, or its schedule or parameters are changed. A run given up because of the running flag is not held for later by that check.

### T22 Refused operations (O78, O80)

They change nothing and meet nothing.

### T23 Different accounts

Two operations on different accounts do not wait for each other, except that all accounts of one part of the interest job, of one accrual run, of one collection sheet or of one combined request are stored or undone together.

## Relied on

### R1 The change counter on the account

- Source: `@Version` on the account in `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java`; column `version` in `fineract-provider/src/main/resources/db/changelog/tenant/parts/0001_initial_schema.xml`. Its meaning is that of the Jakarta Persistence standard, implemented by EclipseLink; no copy of that documentation is in the project.
- Configurations: the same on MariaDB, MySQL and PostgreSQL.
- Promise: a save of the account record fails when the stored counter is not the one read. Applied to the save steps of O3 to O112 on accounts.
- Not covered: O2 writes accounts and transactions with direct statements (`fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java`) that name only the number, neither checking nor raising the counter. Transactions carry no counter. When a change of transactions alone counts as a change of the account is not stated in the project.

### R2 The row lock on the account

- Source: `findOneLocked` with a pessimistic write lock in `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepository.java`; locked reads in `SavingsAccountTransactionRepository.java`; the choice in `fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountAssembler.java`.
- Configurations: used only when "allow backdated transactions before interest posting" is off. As delivered it is on, and no lock is taken.
- Promise: another locking read or a write of the same row waits until the holder's database transaction ends. Applied to the read steps of O3 to O10, O12, O13, O15 and O16.
- Not covered: plain reads, among them the page read of O1; O11, O14, O17 to O64 where they load without it, and all fixed and recurring deposit operations. How long a wait lasts is the database's setting; none was found in the project.

### R3 Database transactions and isolation

- Source: `@Transactional` on the services; `Isolation.READ_UNCOMMITTED` with rollback on any exception in `SavingsSchedularInterestPoster.java`; connection pools in `fineract-core/src/main/java/org/apache/fineract/infrastructure/core/service/database/DataSourcePerTenantServiceFactory.java` and `fineract-provider/src/main/resources/application.properties`.
- Configurations: the pool of the central database has repeatable read set. The pool of an institution's database has no isolation level set, so the database's default applies; the project does not state it. The three databases differ in their defaults and in how they treat "read uncommitted"; the project says nothing on this.
- Promise used: the changes of one operation, or of one part of the interest job, are stored together or not at all. Applied to O2 step 6 and to each money operation as a whole.
- Not covered: the page read of O1 takes place outside the database transaction of O2. Nothing in the isolation levels named is used to detect that an account changed between the two. O11 to O14, O19, O20, O22 to O25, O29, O30, O35 and others carry no transaction marker of their own and rely on the one of the command handler, or on the job transaction.

### R4 Running a command again after a conflict

- Source: `fineract.retry` for `executeCommand` and `resilience4j.retry.instances` for `postInterest` in `application.properties`; `SynchronousCommandProcessingService`; `fineract-doc/src/docs/en/chapters/resilience/saving.adoc`, which says of posting only that it is to be written.
- Configurations: delivered 3 attempts, waiting 1 second and then twice as long. Changeable by the operator.
- Promise: a command that failed on a concurrent change is run again from its input, in a new database transaction. Applied to operations started through the interface. For the interest job the second setting repeats the calculation of an account (O2 step 2), which writes nothing.
- Not covered: the write of a part in O2; operations started by jobs; commands in a combined request in one transaction; other kinds of failure.

### R5 Idempotency key and command record

- Source: `CommandSourceService`, `SynchronousCommandProcessingService`; unique constraint in `fineract-provider/src/main/resources/db/changelog/tenant/parts/0061_add_idempotency_key_to_command_source.xml` on key, action and entity.
- Promise: a command with a key already processed for the same action and target is not carried out again. Applied to operations started through the interface.
- Not covered: requests without a key, which get a new one; jobs; imports, whose rows get new keys.

### R6 The running flag of a job and the scheduler

- Source: `SchedularWritePlatformServiceJpaRepositoryImpl`, `SchedulerVetoer`, `SchedulerJobListener`, `JobRegisterServiceImpl`, `JobSchedulerServiceImpl`, `StuckJobListener` under `fineract-provider/src/main/java/org/apache/fineract/infrastructure/jobs`; Quartz and Spring Batch, whose documentation is not in the project; delivered schedule in `0002_initial_data.xml`.
- Configurations: node roles in `application.properties` (`fineract.mode.*`, all on as delivered) decide which instances schedule and run jobs; a job is bound to a node number, delivered 1.
- Promise: a run that finds the flag set is given up. Applied before O1 step 1 for scheduled runs and those started by hand.
- Not covered: restarts by O125; a flag cleared at start-up by O124 while another instance runs the job; that an account is posted by the run at all, since a failed part leaves the run completed.

### R7 The batch runtime

- Source: `PostInterestForSavingConfig.java` (one step, a new run number for each start); Spring Batch, no documentation in the project.
- Promise used: a step that ended is not repeated in the same run; an interrupted run can be started again from the beginning of its step; the step's work runs in one database transaction, which the job configurations hand to it. Applied to O1, O125 and all other jobs.
- Not covered: what is kept of the job transaction after an operation inside it failed and the job went on is not stated in the project. O1 keeps no record of which accounts it did; what it finds on a second start is decided by the posted-till dates.

### R8 The worker pool

- Source: `PostInterestForSavingTasklet.java`; pool size from the job's parameters; task and poster created anew for each part in `fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/starter/SavingsConfiguration.java`.
- Promise used: each part is run once and its result can be waited for. Applied to O1 steps 4 and 5.
- Not covered: the queue shared by the reader and the main thread is a plain, unsynchronised one; after a failed part the rest is not waited for.

### R9 The database schema

- Source: `0001_initial_schema.xml` (accounts and transactions), `0016_changed_unique_constraint_of_ref_no.xml`, later parts under the same folder.
- Promise: account numbers and external references are unique, a transaction belongs to an existing account, amounts keep 6 decimals. The first schema made the transaction reference unique; part 16 removed that.
- Not covered: there is no constraint on account, date, type and reversed flag of a transaction, nor any that ties a posting to a period.

### R10 Order and limit of the page read

- Source: `retrieveAllSavingsDataForInterestPosting` in `fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountReadPlatformServiceImpl.java`.
- Configurations: all three databases. No source in the project states an order for a limited selection without one.
- What the code uses: that the accounts returned are the next ones by number. Applied to O1 steps 2 and 4.
- Not covered: the inner selection asks for no order; the outer result is ordered.

### R11 The business date and the clock

- Source: `DateUtils`, `ThreadLocalContextUtil`, `BusinessDateWritePlatformServiceImpl`; the institution's time zone in the central database.
- Promise: one date for the length of a command or job run. Applied to the "up to" date of O1 to O6 and all passes.
- Not covered: whether the date moves forward by one day at a time, or at all. A person can set it to any date when the feature is on.

### R12 Settings stay as they are

- Source: `0002_initial_data.xml`, `0026_reversals_for_reversed_transactions.xml`; `ConfigurationDomainServiceJpa.java`. The delivered description of the posting date setting recommends changing it only once, at the start of production.
- Promise: none beyond that recommendation; the setting is not among those protected from change.
- Applied to H7 and I3, I4, which look for a posting on the date the present value gives.

### R13 Random references

- Source: `UUID.randomUUID()` of the Java runtime.
- Promise used: no two are the same. Applied to O2 steps 6.2 to 6.5, where new rows are read back by reference, and to O7 and O9.
- Not covered: the storage no longer refuses a duplicate (R9).

### R14 The persistence library's copy of an account

- Source: `fineract-provider/src/main/java/org/apache/fineract/infrastructure/core/config/jpa/JPAConfig.java`, which turns the library's shared copies off (`CACHE_SHARED_DEFAULT` false) and closes the working copy when a database transaction ends; EclipseLink documentation is not in the project.
- Configurations: the same for all databases; modules can add settings of their own through a customizer.
- What the code uses: that an account loaded by a money operation comes from storage, not from a copy kept after an earlier operation. Applied to the read step of O3 to O112.
- Not covered: within one database transaction an account loaded once keeps the values it had, also when the interest job writes the same rows directly in the meantime. The project does not state which columns of a loaded account or transaction are written on saving.

### R15 The product's accounting mapping

- Source: the page read of O1, and `SavingsAccountInterestPostingServiceImpl.java`, which looks at the interest receivable account.
- What the code uses: that the mapping stays the same from run to run. Applied to O2 steps 2.5 and 2.7.
- Not covered: a person can change it at any time (O113); no account keeps the mapping its earlier postings were made under.

### R16 No other writers

- Source: none found. A search of the main sources found no writer of accounts and transactions other than those under `## Operations`: the persistence library and the direct statements of the interest job.
- What the code uses: that nobody else changes these rows. Reports, custom data and database scripts run by an operator have access to the same database and are not described in the project. A lock record for a savings close-of-business run exists in `fineract-savings/src/main/java/org/apache/fineract/cob/savings`; no step that uses it to post interest was found, and none of the operations above looks at it.

### R17 Callers of the interest operations

- Source: permissions checked by the command processing; `SavingsAccountsApiResource.java`, `SavingsAccountTransactionsApiResource.java`.
- Promise: only persons with the permission get through. Applied to all operations started through the interface.
- Not covered: how often or in which order they are called.
