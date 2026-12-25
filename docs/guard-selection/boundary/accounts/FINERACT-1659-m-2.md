# Account of savings interest postings

Words used throughout:

- **Short-history mode** is on when the setting that allows back-dated transactions before the last interest posting is switched off. That setting ships switched on, so short-history mode ships off.
- **Posting date style** is the setting that dates a posting on the last day of its period. It ships off, and a posting is then dated the day after its period ends.
- **Reposts** means the operation runs O5; **calculates only** means it runs O4.
- **Before the last posting** is the test in I10.

## Held

### H1 Savings account

- One record per account. Savings accounts, fixed deposits and recurring deposits share the same kind of record and differ by a deposit kind.
- Terms: status (submitted, approved, active, matured, closed, transfer in progress and others), sub-status (none, inactive, dormant, escheat, blocked, credits blocked, debits blocked), yearly interest rate, posting frequency (daily, monthly, quarterly, half-yearly, yearly), compounding, calculation method, overdraft allowed or not, overdraft limit, overdraft interest rate, minimum balances, withholding tax switch and tax group, activation date, closing date.
- Interest start date: the day interest starts to be counted. Empty means the activation date is used.
- Stored totals: deposits, withdrawals, fees, penalties, interest earned, interest posted, overdraft interest, withheld tax, account balance, amount on hold, last interest calculation date, and the "interest posted till" date.
- A revision number.
- Distinct by an internal number the database gives. The account number is unique; the external identifier is unique where given.

### H2 Interest posting

- A transaction record of an account, of one of two kinds: credit interest (adds to the balance) or overdraft interest (takes from the balance). The kind carries the sign. Early closure of a deposit (O76, O77) can store a credit interest amount below zero.
- Parts that matter here: account, kind, date, amount with six decimals, reversed mark, "is a reversal record" mark, manual mark, reference, overdraft portion, running balance.
- Live means that the reversed mark and the "is a reversal record" mark are both off.
- The manual mark is set when the day after the end of the period is one of the manual cutoffs (H4) known to the calculation that adds the posting. It does not record that a person asked for the run.
- The record stores neither the first or last day of the period it pays nor which component it stands for beyond its kind.
- Distinct only by the internal number the database gives. The database has no uniqueness on account, date and kind, and none on the reference.

### H3 Other transactions of an account

- Deposit, withdrawal, withdrawal fee, annual fee, charge payment, waived charge, dividend payout, withheld tax, accrual, transfer steps, hold, release, escheat, written off.
- Same parts as H2. Several records can share a reference.
- A record that undoes another carries the "is a reversal record" mark and the number of the record it undoes.
- Their dates, amounts and live state are what interest is worked out from. The calculation takes all live transactions other than interest postings.

### H4 Manual cutoffs

- Not a record of its own. The cutoffs are the dates of live postings (H2) that carry the manual mark, plus the date given in the request being carried out (O15).
- One entry per such posting; two marked postings on one date give the date twice.

### H5 Accounting links of a product

- For each product: which ledger account stands for savings control, interest on savings, interest payable, interest receivable and overdraft portfolio.
- The nightly run (O10) uses the presence of an interest receivable link to choose between one and two amounts for a period. The single-account posting (O5) does not read it.
- The database has no uniqueness on product and purpose.

### H6 Settings

- Posting date style; first month of the financial year (ships as January); short-history mode; a number of extra days that short-history mode looks back (ships off); whether back-dated movements write separate reversal records (ships off); whether an interest payout of a fixed deposit is dated a day later (ships off); business date in use or not.

### H7 Business date

- One date per tenant. "Today" below is this date where the business-date setting is on, otherwise the calendar date in the tenant's time zone.

### H8 Nightly job record

- One per job and tenant: schedule, active or not, the server number it belongs to (ships as 1; 0 means any), next run time, "running" mark, missed mark, last error.
- A run history has one line per run, with success or failure. The job library keeps its own record of runs and their status.
- "Post Interest For Savings" ships active, at midnight every day, with 10 workers and 100 accounts per worker per page.

### H9 Accounting entries

- A debit and a credit entry for a transaction, holding the transaction number, date and amount.
- Closures per office: a date up to which the books are closed.

### H10 Withheld tax

- A transaction (H3) of the withheld-tax kind dated as the posting it goes with. Nothing but the account and date ties it to the posting. The single-account posting also stores the split by tax component.

### H11 Request record

- One per command sent to the system: who, what, on which record, the content, a key that marks repeats, and a status (being processed, processed, failed, waiting for approval, rejected).

### H12 Working copy in the nightly run

- An in-memory copy of an account and its transactions, taken by O9 and held until O11 finishes with it. Up to two later pages of accounts wait in memory.
- It holds the reversed mark. The manual mark and the "is a reversal record" mark are off on every copied transaction, whatever the stored record says. It holds neither the interest start date nor the revision number.

## Operations

O1 to O7 are steps that the single-account operations share. O8 to O13 are the nightly run and what starts it. The rest are started by people, other programs or jobs.

Unless an entry says otherwise, each single-account operation sent as a request is one database transaction: when it is refused or stops partway, nothing it did is kept. A job that goes through many accounts (O37, O39, O45 to O47, O58, O59, O63, O78, O79) runs inside the one database transaction of its job step, and the code asks for no separate one per account.

### O1 Load one account

- Started by: nearly every single-account operation.
- Given: account number, and whether short-history mode applies. Many operations always load as if the mode were off; their entries say "full history".
- Mode off, or full history: reads the account without locking it, and its transactions when first needed, ordered by date, creation time, number.
- Mode on:
  1. Reads the account and locks it.
  2. With an "interest posted till" date: reads and locks the transactions dated on or after that date. With extra look-back days on, reads from that many days earlier, changes the interest start date of the account to that earlier date, and takes the running balance of the last transaction on the day before as opening balance.
  3. Without such a date: reads and locks all transactions.
- Ends: account found, or refused as not found. The account is held as it was, except for the interest start date above, which is stored when the operation saves.

### O2 Rework daily balances of one account

- Started by: O4 and O5, dormancy and escheat (O45, O47).
- Given: opening balance (zero, or the pivot balance in short-history mode), up-to date, whether to write reversal records.
- Walks the loaded transactions by date, creation time, number. Reversed ones and reversal records get empty balance fields. For each live one it works out the running balance and the part covered by overdraft.
- If interest is calculated for the account and a stored transaction other than an accrual has a stored overdraft portion that is not zero and differs from the new one: marks the transaction reversed and adds a copy with the new portion; where asked, also adds a reversal record. Interest postings are treated the same way.
- Then sets the end date and number of days of each balance.
- Ends: always completes, in memory.

### O3 Cut time into interest periods

- Started by: O4, O10, O63, O74 to O77.
- Given: first day, up-to date, posting frequency, first month of the financial year, the manual cutoffs (H4) in the order of the transactions with the requested date last.
- From the first day, takes the normal period end (the last day of the calendar month for monthly).
- Takes the first cutoff in list order that is after the period start and not after the normal period end. If there is one, the period ends the day before that cutoff and the next one starts on the cutoff. A cutoff equal to a period start gives no cut.
- Repeats while the next period starts on or before the up-to date. The last period can end after it.
- Ends: a list of periods; empty if there is no first day or no posting frequency.

### O4 Calculate interest on one account

- Started by: O5, O16, O19, O20 and every operation that "calculates only".
- Runs O2. Reads the manual cutoffs from the live postings; in short-history mode only from the loaded ones, and there reversal records are not left out. Adds the requested date if there is one.
- If the interest rate is set, or overdraft is allowed with a limit and an overdraft rate, runs O3 from the interest start date (or activation date) up to today. Works out one net amount per period, credit and overdraft interest together, from all live transactions other than interest postings, carrying the closing balance forward.
- Otherwise returns no periods.
- Changes: total interest earned, last interest calculation date, then O6. Adds, reverses or removes no posting except through O2.

### O5 Post interest on one account

- Started by: O14, O15, O17, O18 and every operation that "reposts".
- Given: loaded account, today as the up-to date, posting date style, first month of the financial year, a requested cutoff or none, whether to write reversal records.
- Steps:
  1. Runs O4. With no periods it ends here with the changes of O4.
  2. For each period, oldest first, takes the posting date: the period end or the day after it, by the posting date style. Periods whose posting date is after today are passed over.
  3. Looks for a live posting of either kind on that date (I4).
  4. None found: adds one posting. The kind is credit interest for an amount of zero or more, overdraft interest with the sign turned for an amount below zero. A posting of zero is added too. The manual mark is set if the day after the period end is a cutoff. Adds withheld tax if the account withholds tax and the amount is above zero.
  5. Found, and its amount, read with the sign its kind gives, differs from the new amount: marks it reversed, adds a reversal record where asked, marks the first live withheld tax on that date reversed, adds the new posting, and adds new withheld tax only if there had been one.
  6. Found with the same amount: leaves it as it is, its manual mark included.
  7. If any posting was added, runs O2 again.
  8. Runs O6.
- Live postings on dates that are not the posting date of any period are not looked at. Where a date has more than one live posting, those after the first found are not looked at.
- Ends: changes in memory, stored by O7.

### O6 Refresh totals of one account

- Started by: O4, O5 and operations that change transactions.
- Mode off: recomputes all totals and the balance from the live transactions. The balance adds deposits, dividends and credit interest and takes away withdrawals, fees, penalties, overdraft interest and withheld tax. Sets "interest posted till" to the date of the last live posting, found from the end of the list. With no live posting the earlier date stays.
- Short-history mode: works from the loaded transactions and the pivot balance.

### O7 Save one account and write accounting

- Started by: the end of each single-account operation.
- Writes the new and changed transactions and the account, checking and raising the revision number of the account, then the accounting entries for each new transaction and the opposite entries for each newly reversed one.
- Refused: another operation saved the account since it was loaded; the books of the office are closed for the date of a transaction that needs accounting entries. Nothing of the operation is then kept.

### O8 Nightly run "Post Interest For Savings"

- Started by: the schedule; a person who runs the job by hand; the scheduler being switched on again with missed runs to make up.
- Given: number of workers, accounts per worker, today.
- Steps:
  1. Under a lock on the job record, checks the "running" mark and, for a scheduled start, the next run time and whether the scheduler is suspended. If allowed, sets the "running" mark.
  2. Reads once whether short-history mode is on.
  3. Reads the first page of accounts (O9). An empty page ends the run as successful.
  4. For each page: starts one task that reads up to two further pages ahead, and tasks that each take a share of the page. Each share runs O10 for its accounts and then O11.
  5. Waits for the tasks in order. At the first task that failed it writes a log line, stops waiting for the other tasks of that page, and goes on with the pages waiting in memory.
  6. Ends as successful, also when shares or the reading task failed. Clears the "running" mark and writes a run-history line.
- Refused in step 1: the run does not take place and is not queued. For a suspended scheduler the missed mark is set.
- Stopping partway: shares already written stay, the rest are not done, and the "running" mark stays until O13.

### O9 Read a page of accounts for the nightly run

- Started by: O8, for the first page and ahead of time for later ones.
- Given: highest account number so far, page size, short-history mode.
- Takes up to a page of active accounts with a higher number; no order is stated for which ones are taken. Of these it keeps the ones with no "interest posted till" date or one on or before yesterday, and with at least one transaction. Fixed and recurring deposits are included, and so are blocked accounts.
- Reads all their transactions, reversed ones and reversal records included. In short-history mode reads only those dated on or after the "interest posted till" date, or the activation date if there is none.
- Reads the accounting links (H5). An absent interest receivable link counts as zero.
- Makes the working copies (H12). Takes no lock. In short-history mode with an "interest posted till" date, drops the transactions up to and including the first live posting and takes the running balance of that posting as opening balance.
- Ends: a page, or an empty page, which ends the reading. A page is also empty when none of the accounts taken passes the conditions.

### O10 Work out postings of one account in the nightly run

- Started by: each share in O8. Works on the copy and writes nothing.
- Steps:
  1. Leaves the account out if its copied "interest posted till" date is yesterday or later.
  2. Leaves the copy unchanged if neither the interest rate nor, with overdraft allowed, the overdraft rate is above zero.
  3. Starts from the activation date; in short-history mode from the "interest posted till" date if there is one. The stored interest start date is not used.
  4. Reworks daily balances much as O2, without reversal records.
  5. Runs O3 up to today. The cutoffs are read from the manual marks of the copy, which are all off, so stored manual cutoffs give none.
  6. With overdraft allowed and an interest receivable link: for each period takes the live transactions other than interest postings whose calendar month equals the month of the period start; the year is not compared. Those with a running balance below zero form the overdraft list, those above zero the credit list. The list to which the first transaction with a non-zero running balance belongs goes first. Each non-empty list gives one amount for the whole period, the second starting from the closing balance of the first.
  7. Otherwise: one amount per period from all live transactions other than interest postings.
  8. An amount is dropped when its list is empty, or when its opening and closing balance are both zero.
  9. For each remaining amount whose posting date is not after today, looks for a live posting (I5, I6). None: adds one, an amount of zero included, of the kind its sign gives, with withheld tax if it applies. Different amount: marks the found one reversed, marks the first withheld tax on the date reversed, adds a new posting, and new withheld tax only if there had been one. Same amount: leaves it.
  10. If any was added, reworks daily balances again. Refreshes the totals of the copy as O6.
- Not looked at: live postings on other dates, a second match on the same date, and a posting whose amount was dropped or not formed.
- On a lock or revision failure the working-out is tried again, three tries in all, on the same copy.
- Ends: a changed copy, or an error, which is collected for the share.

### O11 Write the results of one share of the nightly run

- Started by: a share after all its accounts went through O10. O10 and O11 of a share are one database transaction; O9 is outside it.
- If any account of the share gave an error, writes nothing for the whole share and ends as failed.
- If the whole share has no new transaction with an amount other than zero, writes nothing, reversed marks and totals included, and ends as done.
- Otherwise:
  1. Overwrites the totals, balance, last calculation date and "interest posted till" date of every account of the share with the copy, by account number. If the copy has no "interest posted till" date, writes the last calculation date there. Does not read the current account, does not check or raise the revision number, and does not write the interest start date.
  2. Adds each new transaction with a non-zero amount, with a fresh reference. New ones of zero are not added.
  3. Overwrites, by number, the reversed mark, amount, overdraft portion, balance fields and "is a reversal record" mark (always off) of every copied transaction, changed or not. Does not write the manual mark.
  4. Reads the added ones back by reference and adds a debit and a credit accounting entry for each, if the product has savings control and interest on savings links. Writes no opposite entries for postings it marked reversed, does not look at accounting closures, and does not store the split of withheld tax.
- A failure in any step undoes all of them for the share.

### O12 Resume a stuck nightly run at start-up

- Started by: a server with the job-manager role starting, for each job whose latest run the job library recorded as started and never finished, within a limit on tries (ships as 5).
- Starts the recorded run again through the job library. It does not go through step 1 of O8 and does not set the "running" mark.
- Then as O8 steps 2 to 5, from the first page. Ends with the job library recording the status.

### O13 Schedule jobs at start-up

- Started by: a server with the job-manager role starting.
- For each job of its server number or of number 0: plans the next run, and clears the "running" mark and the missed mark.

### O14 Post interest up to today on a savings account

- Started by: a person or program asking to post interest.
- Given: account number.
- Runs O1. Refuses if the client or group is not active. If neither the interest rate nor, with overdraft allowed, the overdraft rate is above zero, ends as successful with nothing changed.
- Runs O5 up to today with no requested cutoff and without reversal records, then O7.
- Ends: successful; refused; or stopped with nothing kept.

### O15 Post interest as on a date on a savings account

- Started by: a person or program asking to post interest as on a date (the manual credit).
- Given: account number, date.
- Runs O1. Refuses if: the client or group is not active; in short-history mode the date is before the "interest posted till" date less the look-back days; the date is missing; it is before submission or activation; any loaded transaction, reversed ones and postings included, is dated later; it is in the future.
- Same check on rates as O14.
- Runs O5 up to today, not up to the given date, with the given date added to the cutoffs, then O7.
- The given date is remembered afterwards only through the manual mark of a posting added in this run for the period ending the day before it. Where O5 finds a posting with the same amount there, its mark stays as it was.
- Ends: as O14.

### O16 Calculate interest on a savings account

- Started by: a person or program asking for it.
- Runs O1 and O4 and saves the account. O2 inside it can reverse and copy transactions, postings included.

### O17 Post interest on a fixed deposit

- Started by: a person or program asking for it.
- Runs O1 with full history and O5 with no requested cutoff, up to today or the maturity date if that is earlier, then O7. No check on rates and no as-on date.

### O18 Post interest on a recurring deposit

- Started by: a person or program asking for it.
- Same steps as O17, on the recurring deposit.

### O19 Calculate interest on a fixed deposit

- Started by: a person or program. Loads full history, runs O4 up to maturity at the latest, saves the account.

### O20 Calculate interest on a recurring deposit

- Started by: a person or program. Same steps as O19, on the recurring deposit.

### O21 Activate a savings account

- Started by: a person or program; import (O93).
- Sets status and activation date. If an opening balance is due, records a deposit as O24. Pays activation charges, then reposts if before the last posting, else calculates only. Saves with O7.

### O22 Activate the accounts of a group savings agreement

- Started by: a person or program. Runs O21 for each account of the agreement, in one database transaction.

### O23 Open a savings account with a client

- Started by: creating or activating a client who has a default savings product.
- Creates, approves and activates the account, then as O21, as part of the client operation.

### O24 Deposit into a savings account

- Started by: a person or program; O21, O25, O54 and others; import.
- Runs O1. Refuses if the account or its credits are blocked, the account is not active, the date is in the future, before activation or, in short-history mode, before the allowed date.
- Outside short-history mode, marks accruals on or after its date reversed. Adds the deposit. Ends an inactive or dormant sub-status.
- Reposts if before the last posting, else calculates only. Reversal records follow the setting in H6.
- Saves with O7.

### O25 Deposit into the accounts of a group savings agreement

- Started by: a person or program. Runs O24 for each listed account, in one database transaction.

### O26 Withdraw from a savings account

- Started by: a person or program; O43, O54, O55 and others; import.
- As O24 with a withdrawal and, where due, a withdrawal fee as a further transaction. Refuses if the account or its debits are blocked, or if after the repost or calculation the balance breaks its limits.

### O27 Force a withdrawal

- Started by: a person or program. As O26, with a balance check that lets the withdrawal overdraw within the rules for forced withdrawals.

### O28 Pay a share dividend into a savings account

- Started by: the nightly job that pays dividends. As O24 with a transaction of the dividend kind.

### O29 Deposit from a collection sheet

- Started by: a person sending a collection sheet. For each listed account records a deposit with full history: on a savings account as O24, on a recurring deposit as O67.
- An error on one account is swallowed and that account is left out of the answer. All deposits share the one database transaction of the request. What the transaction manager then does with the others after such an error is not stated in the project.

### O30 Undo a transaction of a savings account

- Started by: a person or program; O41; O57.
- Given: account number, transaction number, whether transfers may be undone.
- Loads full history. Refuses if: not found on this account; before the allowed date in short-history mode; part of a transfer, unless allowed; the account is not active; the client or group is not active; the balance would break its limits.
- Marks the transaction reversed, whatever its kind. Interest postings are not refused. One already reversed is not refused either and is marked again. For a withdrawal also marks the transaction with the next number, if it is a live withdrawal fee.
- If the transaction bears on interest and is before the last posting, reposts; else calculates only. Saves with O7.
- When the undone transaction is a posting and no live posting is dated later, this operation posts nothing in its place.

### O31 Reverse one transaction of a savings account

- Started by: a person or program.
- Loads with O1. Refusals as O30, and also a transaction already reversed. Adds a reversal record, marks the transaction reversed, then reposts if before the last posting, else calculates only, always with reversal records. Saves the account, the reversal record and the accounting entries.

### O32 Reverse all transactions with one reference

- Started by: a person or program asking for a bulk reversal.
- As O31 for every transaction that shares the reference. All are marked first, then the repost or calculation runs once per transaction.

### O33 Change a deposit or withdrawal of a savings account

- Started by: a person or program.
- Refuses kinds other than live deposits and withdrawals, transfers, and inactive accounts. Loads full history.
- Marks the old one reversed and, for a withdrawal, the transaction with the next number if it is a live withdrawal fee. Adds one with the new date and amount. Reposts if either date is before the last posting, else calculates only. Saves with O7.

### O34 Hold an amount

- Started by: a person or program. Runs O1, checks the balance, adds a hold transaction and raises the amount on hold. No interest is calculated or posted by it. The hold is among the transactions read by later calculations.

### O35 Release a held amount

- Started by: a person or program. Runs O1, adds a release transaction tied to the hold and lowers the amount on hold. No interest is calculated or posted by it.

### O36 Pay a charge of a savings account

- Started by: a person or program; O37 to O39.
- Loads the account through the charge. Adds the payment. If before the last posting, reposts with full history whatever the mode; else calculates only. Saves with O7.

### O37 Collect due charges at night

- Started by: the nightly job. Runs O36 for each due charge. Errors are collected, and with any error the job ends as failed.

### O38 Charge the annual fee on request

- Started by: a person or program. Runs O36 for the fee until its next due date is no longer in the past.

### O39 Charge annual fees at night

- Started by: the nightly job. Runs O38 for each due fee. Errors are written to the log and the job goes on.

### O40 Waive a charge of a savings account

- Started by: a person or program. Runs the transaction part of O1, adds a waiver transaction, reposts if the due date is before the last posting, else calculates only. Saves with O7.

### O41 Stop a recurring charge

- Started by: a person or program. Refuses if the charge is due. For each payment made ahead runs O30 on it, then marks the charge inactive.

### O42 Add, change or remove a charge of a savings account

- Started by: a person or program. Changes the charge only. No transaction, no interest.

### O43 Close a savings account

- Started by: a person or program. Loads full history.
- If the request asks for the check, refuses unless a live posting is dated on the closing date (I11). If asked, withdraws the balance as O26, which can repost. Refuses if a transaction is dated after the closing date, a balance is left, funds are held or an active loan is linked. Sets status and closing date and disables standing instructions.

### O44 Close the accounts of a group savings agreement

- Started by: a person or program. Runs O43 for each account, in one database transaction.

### O45 Mark idle accounts inactive

- Started by: the nightly dormancy job. For each account: loads full history, pays the no-activity charges, reworks daily balances with O2, refreshes totals, saves with O7. Runs neither O4 nor O5. An error stops the job.

### O46 Mark inactive accounts dormant

- Started by: the same job, after O45. Changes the sub-status and saves.

### O47 Escheat dormant accounts

- Started by: the same job, after O46. Closes the account, adds an escheat transaction for a balance above zero, reworks daily balances and totals, saves with O7. Runs neither O4 nor O5.

### O48 Block or unblock an account, its credits or its debits

- Started by: a person or program. Changes the sub-status and saves. The status stays active.

### O49 Switch withheld tax on or off

- Started by: a person or program. Changes the switch on the account; refused without a tax group. Existing postings are not touched.

### O50 Propose moving a savings account to another office

- Started by: a client transfer between offices. Adds a transfer transaction, sets the status to transfer in progress, calculates only, saves. O9 takes only active accounts.

### O51 Withdraw such a move

- Started by: the client transfer. Adds a transaction, sets the status back to active, calculates only, saves.

### O52 Reject such a move

- Started by: the client transfer. Changes the status and saves.

### O53 Accept such a move

- Started by: the client transfer. Adds a transaction, changes the office, sets the status to active, calculates only, saves.

### O54 Transfer between two savings accounts

- Started by: a person or program; O58, O59 and deposit operations.
- With full history, runs O26 on the source, then O24 on the target, and records the transfer, in one database transaction.

### O55 Transfer from savings to a loan

- Started by: a person or program; loan operations and the job that takes loan fees from savings; O58. As O54 with O26 on the savings side only.

### O56 Transfer from a loan to savings

- Started by: a person or program; loan disbursal and loan refunds. As O54 with O24 on the savings side only.

### O57 Undo transfers when a loan changes

- Started by: undoing or changing a loan, its repayments or its charges. For each transfer runs O30 on the savings side with transfers allowed, as part of the loan operation.

### O58 Carry out standing instructions

- Started by: the nightly job. For each due instruction runs O54, O55 or O56, writes a history line and the last run date. Failures are collected, and with any failure the job ends as failed.

### O59 Pay deposit interest into a linked savings account

- Started by: the nightly job. For each interest posting on a deposit account that is set to pay its interest out and is not yet paid out, runs O54 from the deposit account to the linked savings account, on the day of the posting or, with the setting of H6, a day later for period-end postings of fixed deposits. Validation and balance errors are collected and the job ends as failed; another error stops it.

### O60 Prepare a payment from another payment system

- Started by: the payment system. Finds the account by an outside identifier, adds a hold transaction, saves. No interest is calculated.

### O61 Complete a payment from another payment system

- Started by: the payment system. Releases the hold where there is one, then runs O26 or O24 with full history.

### O62 Release a prepared payment

- Started by: the payment system. Adds a release transaction. No interest is calculated.

### O63 Record interest accruals at night

- Started by: the nightly job. For each account with accruals due (with overdraft allowed, only if the interest receivable link exists): loads full history, runs O3 from the last accrued date with the manual cutoffs, adds an accrual transaction for each period end that has no live one, saves with O7. Errors are collected, and with any error the job ends as failed.
- Adds or reverses no posting. Accruals do not change the balance.

### O64 Hold guarantor savings on loan approval

- Started by: approving a loan with guarantors whose savings are held.
- Recomputes the stored totals of the guarantor's account from only the transactions dated up to the approval date, raises the amount held for guarantees, checks the free balance, then recomputes the totals from all transactions, and saves the account. No posting is added or reversed.

### O65 Activate a fixed deposit

- Started by: a person or program; import. Deposits the amount directly or by transfer from the linked savings account, pays activation charges, reposts if before the last posting, else calculates only, works out the maturity figures, saves with O7.

### O66 Activate a recurring deposit

- Started by: a person or program; import. As O65 with the opening deposit and the deposit schedule.

### O67 Deposit into a recurring deposit

- Started by: a person or program; O29; import. Loads full history. Refuses if matured, on or after maturity, or before the start. Then as O24; updates the schedule and maturity figures; saves with O7.

### O68 Deposit into a fixed deposit

- Started by: a person or program. Refused: a fixed deposit does not take regular deposits.

### O69 Withdraw from a fixed deposit

- Started by: a person or program. Refused: a fixed deposit does not allow regular withdrawals.

### O70 Withdraw from a recurring deposit

- Started by: a person or program; import. Refused unless the account is set to allow withdrawals. Then as O26 with full history.

### O71 Undo a transaction of a recurring deposit

- Started by: a person or program. As O30 for any transaction of the account, postings included; then refreshes the schedule and maturity figures.

### O72 Undo or change a transaction of a fixed deposit

- Started by: a person or program. Always refused.

### O73 Change a transaction of a recurring deposit

- Started by: a person or program. As O33 on the recurring deposit, then refreshes the schedule and maturity figures.

### O74 Close a fixed deposit at maturity

- Started by: a person or program; import.
- Loads full history. Refuses by status, and for a closing date before activation or maturity, in the future or before the last transaction.
- Posts maturity interest: works out one amount per period up to maturity; dates each posting by the posting date style, but not after the maturity date; looks for a live posting of either kind on the date; adds one of the credit kind when there is none, an amount of zero included; when the amount differs, marks the found one reversed and adds a new one of the credit kind. Postings on other dates are not looked at. Records withheld tax for the whole term.
- Then withdraws the balance, reinvests it into a new account or transfers it, sets the status, saves with O7.

### O75 Close a recurring deposit at maturity

- Started by: a person or program. As O74, calculated up to the day before maturity, or up to the closing date where there is no maturity date.

### O76 Close a fixed deposit early

- Started by: a person or program.
- Works out the interest up to the day before closing with the early-closing terms and takes away the interest already posted. If the rest is not zero, adds one posting of the credit kind dated the closing date for the rest, which can be below zero. Does not look for a posting on that date. Earlier live postings stay.
- Then tax, payout, status and saving as O74.

### O77 Close a recurring deposit early

- Started by: a person or program. Same steps as O76, on the recurring deposit.

### O78 Mature fixed deposits at night

- Started by: the nightly job. For each active one whose maturity date is not in the future: sets the status to matured, posts maturity interest as O74, carries out the maturity instruction (reinvest, transfer or none), saves with O7. Errors are written to the log and the job goes on.

### O79 Mature recurring deposits at night

- Started by: the same job. As O78 with the maturity interest of O75 and no maturity instruction.

### O80 Pay a charge of a deposit account

- Started by: a person or program. Adds the payment, reposts if before the last posting, else calculates only, saves with O7.

### O81 Collect a due charge of a deposit account

- The code has this operation, with the steps of O80. No place that starts it was found.

### O82 Waive a charge of a deposit account

- Started by: a person or program. As O40 with full history.

### O83 Add, change or remove a charge of a deposit account

- Started by: a person or program. Changes the charge only.

### O84 Move a deposit account to another office

- Started by: a client transfer. Propose, withdraw, reject and accept, each with the steps of O50, O51, O52 and O53.

### O85 Change the instalment amount of a recurring deposit

- Started by: a person or program. Changes the amount for later instalments. No transaction, no posting.

### O86 Create, change, approve or reject an application

- Started by: a person or program; import. Sets the terms of an account that is not yet active. Interest rate, frequencies, overdraft terms and tax switch are copied from the request or the product to the account.

### O87 Delete an application

- Started by: a person or program. Only while submitted and not approved. Deletes the account and, with it, any transaction it holds.

### O88 Change a product

- Started by: a person or program. Changes the terms for new accounts, and the accounting links (H5). Accounts keep their own copied terms. O9 reads the links at each page.

### O89 Change a setting

- Started by: a person or program. Changes H6. Existing postings and "interest posted till" dates are not touched. Later runs date and cut periods by the new values.

### O90 Move the business date

- Started by: a person or program, or the nightly job that adds a day. Changes H7. A job takes the date when it starts and keeps it; a request takes it when it arrives.

### O91 Approve a request that waited for a second person

- Started by: a second person. The first try did the work and undid it, and left the request waiting. Approval runs the stored request from the start on what is held at that moment.

### O92 Send several requests at once

- Started by: a program. Each request runs as its own operation; or, when asked, all run in one database transaction that keeps all or nothing, and on a lock or revision failure the whole set is tried again.

### O93 Import accounts and transactions from a spreadsheet

- Started by: a person uploading a file. For each row sends the matching request: application steps O86, activation O21, O65 or O66, deposits and withdrawals, or closing a fixed deposit. Rows are separate. No import writes a posting directly.

### O94 Assign or remove staff on an account

- Started by: a person or program. Changes the staff member and saves the account.

### O95 Extend recurring deposit schedules at night

- Started by: the nightly job. Adds future instalments to the schedule. Touches neither the account nor its transactions.

### O96 Read accounts, transactions, statements and reports

- Started by: people, programs and reports. Reads only.

## Identification

### I1 Account in single-account operations

- By its internal number. None or one; none is refused. Payment-system operations (O60 to O62) first find it by an outside identifier. Charge operations (O36, O40) reach it through the charge.

### I2 Accounts of the nightly run

- By status active, number higher than the last taken, "interest posted till" empty or not after yesterday, and at least one transaction. None, one or many; takes all, a page at a time.
- When written back (O11), by number only; none or one. Status and dates are not looked at again.

### I3 Manual cutoffs

- By live state, posting kind and manual mark. None, one or many.
- For each period O3 takes the first in list order that falls inside it. The list is in the order of the transactions, with the requested date last, so where several fall inside one period the requested date is taken after the stored ones, whichever is earlier.
- On the working copy of the nightly run it matches none.

### I4 Live posting of a period, single account

- By posting date and live state, either kind. None, one or several.
- Takes the first in the order of the loaded list; the others stay as they are.
- In short-history mode only loaded transactions can match.

### I5 Live posting of a period, nightly run, savings account that allows overdraft

- By posting date, live state and one kind: overdraft interest for the overdraft list's amount, credit interest for the credit list's amount. The kind looked for follows the list, while the kind added follows the sign of the amount (O10 step 9).
- None, one or several; takes the first.
- Without an interest receivable link there is one net amount per period and no overdraft list; the lookup is then for the credit kind.

### I6 Live posting of a period, nightly run, other accounts

- By posting date and live state, either kind. None, one or several; takes the first.

### I7 Withheld tax of a posting

- By date and live state on the account. None, one or several; takes the first.

### I8 Transactions written by the nightly run

- Existing ones by internal number: one each. A new one of zero has no number and matches none.
- New ones are read back by their reference: one each.

### I9 Transaction to undo, reverse or change

- By internal number and account. None or one; none is refused.
- The withdrawal fee, by the next number on the same account; none or one, taken only if it is a live withdrawal fee.
- Bulk reversal, by reference; one or several, takes all.

### I10 Last posting, to choose between reposting and calculating

- Mode off or full history: whether any live posting is dated after the date of the movement. None, one or several give a yes or no.
- Short-history mode: whether the date of the movement is before the stored "interest posted till" date.

### I11 Posting on the closing date

- By date, either kind of posting and reversed mark off, among the transactions of the account. None is refused when the check was asked for; one or several pass.

### I12 Accounting links

- By product number and purpose. For interest on savings and savings control the kind of product (savings) is part of the lookup. For interest receivable, overdraft portfolio and interest payable it is not, so a link of another kind of product with the same number also matches.
- None, one or several. None counts as absent. With several, the values of the first row read for the account are taken.

### I13 Job record

- By the name of the job for scheduled starts, by number for runs by hand. None or one.

### I14 Request already sent

- By the kind of action, the record and the repeat key. None or one. One being processed is refused for the moment; one processed or failed is answered with its stored outcome.

## Together

Groups used below:

- **Group A**, single-account operations that load an account and save it with the revision check: O14 to O28, O30 to O36, O38, O40, O41, O43 to O57, O60 to O62, O64 to O67, O70, O71, O73 to O80, O82, O84, O94, and each account step of O29, O37, O39, O58, O59, O63.
- **Group N**, the nightly run on an account: O9, O10 and O11.
- **Full-history operations**, those of group A that load full history whatever the mode: O17 to O20, O29, O30, O33, O36 to O39 when they repost, O41, O43 to O47, O54 to O59, O61, O63 to O84.

### T1 Group A with group A, each with itself included, on one account, with short-history mode off

- Both can be in progress at once: loading takes no lock.
- The first to save wins. The later one is refused at its save because the revision number moved, and nothing of it is kept.
- A request is then tried again from the start, three tries in all, on what is held by then. Inside a nightly job there is no second try; the job records or logs the error.
- The check takes place when the account record itself is written. The code does not tell whether adding or changing a transaction alone raises the revision number.

### T2 Group A with group A, each with itself included, on one account, with short-history mode on

- Two operations that both load in that mode: not at once. The later one waits at its load until the first ends, then loads what the first left. A wait that ends in a lock failure is handled as in T1.
- With a full-history operation among them: it does not wait at its load, only when it writes. Then as T1.

### T3 O14, O15 or any other of group A with group N, on one account

- Both can be in progress at once. O9 copies the account and its transactions without a lock and the copy can wait while earlier pages are done. Nothing marks the account as taken.
- Group A saves between the copy and O11: O11 goes on. It writes the totals and dates of its copy over the current ones, writes the reversed marks, amounts and balances of its copy over the copied transactions, and adds its new postings. Transactions added in between stay; they are not in the totals O11 writes. The lookups I5 and I6 were made on the copy.
- O11 writes between the load and the save of group A: O11 did not move the revision number, so the save is accepted. Group A writes its own totals and the transactions it added or changed. The postings O11 added stay stored. The code does not tell whether fields that group A left unchanged are written.
- While one of them has unfinished writes on the same records, the write of the other waits, then goes on as above. In short-history mode O11 also waits for a group A operation that holds its locks, and a group A operation waits at its load for unfinished writes of O11.
- Group A saves before O9 copies the account, or loads after O11 is finished: the later one works from what the earlier one left.

### T4 Two shares of one nightly run

- At once, on different accounts. Pages follow each other by account number and a page is split between accounts, so one account is in one share.

### T5 Reading pages and writing shares in one nightly run

- At once, on different accounts. A page is read up to two pages before it is written.

### T6 O8 with a second O8

- Kept apart by the "running" mark, checked and set under a lock on the job record. The later one is refused and not queued. Within one server the scheduler also does not run the same job twice at once.
- When the check itself fails three times, the answer is "not refused": the run takes place without the mark being set.
- The mark is cleared whenever a server with the job-manager role that serves this job starts (O13), whether or not a run is in progress elsewhere.

### T7 O12 with O8, or with a second O12

- Can be in progress at once: O12 neither looks at nor sets the "running" mark. What the job library does when two servers resume the same recorded run is not stated in the project.
- On the accounts they then share, T8 applies.

### T8 Group N of two runs on one account

- Where T6 and T7 let two runs go on at once, both can copy the account before either writes. The later write waits for the earlier one to finish, then writes its own copy and adds its own postings. Nothing refuses it.
- Where the second copies after the first wrote: O9 and O10 leave the account out if "interest posted till" is yesterday or later; otherwise the lookups find what the first added.

### T9 O15 with a second O15 on one account

- As T1 or T2. Once the first is saved, the second reads its postings: a posting with the manual mark is one of the cutoffs, and with a given date earlier than any stored transaction the second is refused.

### T10 Operations on different accounts

- At once; none waits for another. A transfer (O54, O59) works on two accounts, source first. For two transfers in opposite directions the database may end one of them; it is then handled as in T1.
- Jobs that go through many accounts in one database transaction keep their writes on each account unfinished until the job step ends; other operations that write the same account wait until then.

### T11 Operations that only change terms, status or staff (O46, O48, O49, O52, O85, O86, O87, O94) with others on one account

- With group A: as T1; O86 and O87 work only on accounts that are not yet active, which no operation that posts interest accepts.
- With group N: at once. O11 does not write those fields. O10 worked from the terms and status at the time of the copy.

### T12 Changes of settings, products or the business date (O88, O89, O90) with any operation, and with themselves

- At once; nothing holds them still. O8 reads short-history mode, workers and business date once at its start; the posting date style and first month of the financial year for each account; the accounting links with each page. A single-account operation reads them as it goes.

### T13 Reads (O96), schedule extension (O95), charge-only changes (O42, O83) and refused operations (O68, O69, O72) with others

- At once. Reads show what the database shows them. O95 writes nothing that interest posting uses. O42 and O83 change the charge; where they save the account, as T1.

### T14 Groups of operations (O22, O25, O29, O32, O44, O92, O93) with others

- As the operations they are made of. Run as one database transaction, their writes stay unfinished until the last one is done, and T1 to T3 apply for that whole time.

### T15 The same request sent twice, or approved while others run (O91 and any request)

- With the same repeat key: the later one is refused while the first is in progress, tried again up to three tries, and after that gets the stored outcome. Without a key from the sender each request gets its own, and T1 to T3 apply.
- Approving a waiting request at the same time as another operation on the account: as for the operation in the request.

## Relied on

### R1 Revision check when an account is saved

- Source: the revision field in `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java` (line 142), enforced by the persistence library EclipseLink. The project holds no text of its promise; `fineract-doc/src/docs/en/chapters/appendix/properties-resilience4j.adoc` describes the retries for its failures.
- Configurations: no difference between databases found.
- Promises: a save of a changed account fails if its stored revision is not the loaded one. The code applies it to O7, so to group A.
- Does not cover: O11, which writes accounts and transactions directly and neither checks nor raises the revision; transactions, which have no revision of their own; an account whose transactions alone change, for which no source was found.

### R2 Locks on the account and its transactions

- Source: the write-lock marks on the queries in `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepository.java` and `SavingsAccountTransactionRepository.java`, called from `SavingsAccountRepositoryWrapper.java`.
- Configurations: only in short-history mode, which ships off. How long a wait lasts is left to the database.
- Promises: no one else locks or writes the locked records until the operation ends. The code applies it to O1 in O14, O15, O16, O24 to O28, O31, O32, O34, O35 and, for transactions only, O40.
- Does not cover: plain reads, so O9; full-history operations at their load; transactions older than the pivot date; transactions added by others.

### R3 All-or-nothing database transactions

- Source: the transaction marks on the operations and on the handlers in `fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/handler/`, `fineract-core/src/main/java/org/apache/fineract/commands/service/CommandSourceService.java`, and `fineract-core/src/main/java/org/apache/fineract/infrastructure/core/persistence/ExtendedJpaTransactionManager.java`. The promise itself is Spring's and the database's; no text of it in the project.
- Configurations: MariaDB, MySQL and PostgreSQL alike.
- Promises: what one operation writes is kept together or not at all. The code applies it to each request, to each share of O11 and to each job step.
- Does not cover: the nightly run as a whole, whose shares are kept separately; the time between O9 and O11.

### R4 How far database transactions see each other

- Source: `fineract-provider/src/main/resources/application.properties` (line 414) sets "repeatable read" for the pool of the tenant list. `fineract-core/src/main/java/org/apache/fineract/infrastructure/core/service/database/DataSourcePerTenantServiceFactory.java` builds the pools of the tenant databases without setting a level. A comment in `CommandSourceService.java` gives the default as repeatable read on MySQL and read committed on PostgreSQL.
- O10 and O11 ask for "read uncommitted" in `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java`. Several requests in one transaction ask for "repeatable read" in `fineract-core/src/main/java/org/apache/fineract/batch/service/BatchApiServiceImpl.java`.
- Configurations: on MariaDB and MySQL a tenant transaction runs at that server's default, on PostgreSQL at its own. `README.md` (line 296) starts MariaDB with snapshot isolation switched off. The project does not say how "read uncommitted" differs between the databases.
- Promises relied on: a record being written by one transaction is written by another only after the first ends.
- Does not cover: what was read into memory before, so the copy of O9 and the load of O1.

### R5 No second posting for the same account, date and kind

- Source: none found. `fineract-provider/src/main/resources/db/changelog/tenant/parts/0001_initial_schema.xml` (from line 3838) defines the transaction table without such uniqueness, and `0016_changed_unique_constraint_of_ref_no.xml` removes the uniqueness of the reference.
- Configurations: the same for all databases.
- What the code does instead: looks before adding (I4 to I6) in O5, O10, O74, O75, O78 and O79. O76 and O77 add without that lookup.
- Does not cover: postings added by others between the lookup and the write.

### R6 One nightly run at a time

- Source: the "running" mark in `fineract-provider/src/main/java/org/apache/fineract/infrastructure/jobs/service/SchedularWritePlatformServiceJpaRepositoryImpl.java`, read with a lock through `.../infrastructure/jobs/domain/ScheduledJobDetailRepository.java`; the "not concurrent" flag given to the Quartz library in `.../infrastructure/jobs/service/JobRegisterServiceImpl.java`; retry values in `application.properties` (lines 476 to 479).
- Configurations: one job server, or several with their own numbers; a job belongs to one number, or to 0 for any. The Quartz flag works inside one server; the mark works across servers that share the tenant database.
- Promises: a start that finds the mark set does not run. Applied to step 1 of O8.
- Does not cover: O12; a start whose check failed three times; a mark cleared by O13; every operation other than this job.

### R7 Recording and resuming of runs

- Source: Spring Batch, set up in `fineract-provider/src/main/java/org/apache/fineract/infrastructure/jobs/ScheduledJobRunnerConfig.java`; `.../infrastructure/jobs/service/StuckJobListener.java`, `StuckJobExecutorServiceImpl.java` and `.../infrastructure/jobs/domain/JobExecutionRepository.java`. No text of the library's promise in the project.
- Configurations: only on servers with the job-manager role; tries limited by a setting that ships as 5.
- Promises: a run recorded as started and not finished can be started again. Applied to O12.
- Does not cover: failed shares, as the run is recorded as successful.

### R8 Trying again after a clash

- Source: Resilience4j, with values in `application.properties` (lines 470 to 491) described in `properties-resilience4j.adoc`; for requests, `fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java`.
- Configurations: ships as three tries with growing waits; tries, waits and the failures that count can be set per installation.
- Promises: a request that fails on a lock or revision clash runs again from the start. Applied to every request of group A, and separately to the working-out step O10.
- Does not cover: O11, which is outside the repeated step; single accounts in nightly jobs; single requests inside an all-or-nothing set, where the set is repeated.

### R9 Refusal of repeated requests

- Source: `SynchronousCommandProcessingService.java`; the name of the key header in `application.properties` (line 163).
- Configurations: by the sender's key where given; otherwise a key is made for each request.
- Promises: one processing per key, kind of action and record. Applied to all requests, O14 and O15 included.
- Does not cover: jobs; requests with different keys.

### R10 Order of the stored transactions

- Source: the ordering on the transaction list in `SavingsAccount.java` and in the query in `fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountReadPlatformServiceImpl.java` (from line 238): date, creation time, number.
- Configurations: the same for all databases.
- Promises: which record is "first" in I3 to I7. Records added during the operation come at the end of the list until it is sorted.
- Does not cover: which accounts make up a page in O9. The inner choice limits their number without stating an order; no source was found for the order the code expects there.

### R11 Numbers and references

- Source: the automatic number in `0001_initial_schema.xml`; random references from the Java runtime. No text in the project on either.
- Configurations: none that differ, as far as the project says.
- Promises used: a transaction number names one record (I8, I9); a withdrawal's fee has the next number (O30, O33); a fresh reference finds only the record just added (O11).
- Does not cover: consecutive numbers when several operations add transactions at once; uniqueness of a reference in the database.

### R12 Business date and clock

- Source: the business-date setting and record; the tenant's time zone; the schedule in `fineract-provider/src/main/resources/db/changelog/tenant/parts/0002_initial_data.xml` (from line 631), midnight every day.
- Configurations: with the setting off, the server clock in the tenant's time zone; with it on, the stored date, moved by a person or a job.
- Promises: none found on when the date moves relative to the nightly run. Used for which periods are due in O5 and O10, and for "yesterday" in O9 and O10.
- Does not cover: servers whose clocks differ; a date moved while a run is in progress, which keeps the date it started with.

### R13 Accounting links

- Source: the lookup in `SavingsAccountReadPlatformServiceImpl.java`; the table in `0001_initial_schema.xml` (line 178), which has no uniqueness on product and purpose.
- Configurations: products without accounting, with cash accounting or with accrual accounting; the interest receivable link exists where someone set it.
- Used in O10 to choose one or two amounts for a period and in O11 for the accounting entries.
- Does not cover: O5, which works out one net amount per period whether or not the link exists.

### R14 No other writers

- Source: none found. In the code read, the nightly run is the only one that writes accounts and transactions by direct statements; all others go through group A, O86 and O87.
- Configurations: added modules can be placed under `custom/`; the ones there name no savings account.
- Relied on by group A and group N.
- Does not cover: programs or people that change the database directly, and data moved in from another system.
