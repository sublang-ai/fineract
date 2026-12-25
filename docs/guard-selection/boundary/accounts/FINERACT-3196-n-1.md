# What the code does around replaying a savings account's history

Two words are used throughout.
"Full mode" and "pivot mode" are the two ways an account is worked on, chosen by H9.
"The window" is the part of the history that pivot mode loads; "the full list" is the whole history.

## Held

### H1 Savings account
- Distinct by a generated number; it also has an account number and an optional external identifier.
- Holds: currency (with its number of decimals and optional rounding multiple), office, client or group, product, status (applied, approved, active, transfer states, closed and others), sub-status (none, inactive, dormant, escheat, blocked, credits blocked, debits blocked), activation date, lock-in end date.
- Holds interest rate, overdraft allowed or not, overdraft limit, overdraft interest rate, whether a minimum balance is enforced, the minimum balance, whether liens are allowed and the lien limit.
- "Has interest" means an interest rate is set above zero; "has overdraft interest" means overdraft is allowed with an overdraft rate above zero.
- Holds a version number that rises by one with each write of the account (R3).
- Fixed and recurring deposit accounts are the same kind of record with another account type.

### H2 Account totals (the summary)
- One set per account, stored with it. All are amounts; an amount that comes to nothing is stored as empty, not zero, except the book balance.
- Stored: total deposits, total withdrawals, total withdrawal fees, total annual fees, total fee charges, total penalty charges, total interest earned, total interest posted, total overdraft interest, total withheld tax, the book balance, the last date interest was calculated to, and the "interest posted till" date.
- Not stored, kept only while an account is in memory: total fees waived, total penalties waived, and the pivot balance (H8).

### H3 Transaction row (one entry of the dated history)
- Distinct by a generated number; belongs to one account. Optional external identifier, unique across all rows. A reference text that several rows of one act may share.
- Type: deposit, withdrawal, withdrawal fee, annual fee, charge payment, charge waiver, interest posting, overdraft interest, tax withheld, dividend payout, accrual, transfer steps between offices, escheat, amount on hold, amount released, written off.
- Date, optional time of day with offset, date submitted, moment created, amount, office, payment details, the charge payments it settles (H5), tax details.
- Marks: "reversed" (the row was undone) and "reversal record" (the row records an undoing), with the number of the original row on a reversal record. A row is called live below when it has neither mark.
- Derived values: running balance after the row, overdraft amount, the date the balance lasted until, the number of days it lasted, and the cumulative balance over those days.
- For holds: whether it is a lien, the reason, and the number of the release row once released.
- Rows that add to the balance: deposit, dividend payout, interest posting. Rows that subtract: withdrawal, withdrawal fee, annual fee, charge payment, overdraft interest, tax withheld. All other types change no balance. A reversed row or a reversal record counts as neither.

### H4 Savings hold total
- One amount per account: the sum of amounts put on hold and not yet released.
- Changed by adding or subtracting the amount of the act in hand. No code found recomputes it from the hold rows.

### H5 Charge on the account, and its payments
- A charge has a kind (withdrawal fee, annual fee, monthly, weekly, inactivity, at activation, on a given date), whether it is a penalty, amount, amount paid, waived and outstanding, a due date, active or not, and free-withdrawal counting.
- A payment link ties one transaction row to one charge with an amount. A charge payment row is counted as a fee or a penalty by the first charge linked to it; with no link it is counted as neither.

### H6 Guarantor hold total and its entries
- A second hold amount on the account, for loans guaranteed from it, with dated entries (hold, release, reversed or not) kept apart from the transaction rows.

### H7 Amount available to withdraw
- Not stored. Computed each time as book balance, less the minimum balance where enforced, less the guarantor hold total, less the savings hold total.
- What a reader of the account is shown is computed in the read as book balance less guarantor hold total less savings hold total.

### H8 Pivot balance
- The opening balance of a pivot replay. Not stored: it starts at zero each time an account is loaded and is then copied from the running balance stored on an earlier row (O4, O7).

### H9 Settings that choose the replay
- "Allow backdated transactions before interest posting": on in the shipped data. On means full mode, off means pivot mode.
- "Allow backdated transactions before interest posting for so many days" (relaxing days): off, value 0, in the shipped data. Used only in pivot mode.
- "Post reversal transactions": when on, a replacement made during a deposit or withdrawal also gets a reversal record.
- "Disallow backdated transactions", with a tolerance in days: refuses some earlier dates.
- The business date, which stands for today, and the rounding rule.

### H10 Replacement pair
- Kept only in memory: a row that was reversed in a replay and the row that takes its place. Used to repoint transfer records (H11).

### H11 Transfer record
- Links a movement between two accounts to the savings rows and loan entries it made, with a reversed mark. A savings row named by one is treated as part of a transfer.

### H12 Interoperation transfer code
- Text kept with a row's payment details, by which a payment network finds the hold, deposit or withdrawal of one transfer.

## Operations

O1 to O10 are steps that the others are made of; the later entries name them.

### O1 Full replay of an account
- Started by most of the operations below when in full mode.
- Given: the account, a date up to which balances last, and whether replacements get reversal records.
1. Orders the full list by transaction date, then by the moment created (rows without one last), then by number when both rows have one. Rows that tie keep the order they had.
2. Starts from zero.
3. For each row in that order: if reversed or a reversal record, empties its running balance, cumulative balance, end date and days, leaving its overdraft amount. Otherwise adds or subtracts its amount by type (H3) and sets its running balance; holds, releases, accruals and waivers get the balance carried unchanged.
4. Works out the row's overdraft amount: for an addition while below zero, the part that repays; for a subtraction while already below zero, the whole amount; otherwise, when the balance is now below zero and the row is not a hold, the whole amount below zero.
5. If the account has no interest and no overdraft interest, or the row is not yet stored, or its stored overdraft amount is zero, writes the overdraft amount on the row in place.
6. Otherwise, if the overdraft amount differs and the row is not an accrual, makes a replacement (O2).
7. Walks the rows backwards and sets each live row's end date, days and cumulative balance, except interest and overdraft interest rows.
- Ends with changed values in memory only. The caller stores them or stops.

### O2 Replace a row during a replay
- Started by O1 or O3 at a row whose overdraft amount changed, on an account with interest or overdraft interest.
1. Copies the row with its date, time, amount, type and reference; not its external identifier. Copies its charge links.
2. Marks the original reversed. Its running balance, set a moment before, stays as set until the next replay empties it.
3. If asked, makes a reversal record of the original.
4. Remembers the pair (H10).
5. Gives the replacement the new overdraft amount when above zero and the same running balance.
6. Adds the replacement, and the reversal record if any, to the list replayed. The replay goes on through the order fixed at its start, so these are not visited in this pass.

### O3 Pivot replay of an account
- Started by operations in pivot mode. The same steps as O1 with two differences: it orders and walks only the window (O4), and starts from the pivot balance (H8).
- Rows before the window are neither read nor changed.

### O4 Load the window and the pivot balance
- Started whenever pivot mode loads an account.
1. Reads the "interest posted till" date from the totals.
2. If there is none: loads every row of the account. The pivot balance stays at zero.
3. If there is one and relaxing days are on: loads rows dated on or after that date less the relaxing days; then reads the live rows dated exactly one day before that start and takes the running balance stored on the one with the highest number as the pivot balance. If no live row has that very date, the pivot balance is not set.
4. If there is one and relaxing days are off: loads rows dated on or after it. The pivot balance is not set.
- The loaded rows are added to whatever window the account already had in memory.
- In full mode it loads nothing.

### O5 Refresh the totals from the full list
- Started after O1, and by some operations without a replay (O46).
1. Recomputes each total from the live rows by type. Deposits include dividend payouts.
2. Sets "interest posted till" to the date of the last live interest or overdraft interest row, if there is one; otherwise leaves it.
3. Sets the book balance to deposits plus interest posted, less withdrawals, withdrawal fees, annual fees, fee charges, penalty charges, overdraft interest and tax withheld.
- Holds are not in this sum. It does not read any running balance.

### O6 Refresh the totals after a pivot replay
- Started after O3.
1. Recomputes total deposits and total withdrawals from the live rows of the window alone.
2. Recomputes interest posted, overdraft interest and tax withheld from the window alone, and "interest posted till" as in O5.
3. Sets the book balance to the pivot balance plus those deposits and interest, less those withdrawals, tax and overdraft interest.
- Leaves the withdrawal fee, annual fee, fee charge and penalty totals as they were, and does not use them or the fee rows in the book balance.

### O7 Add one new row to the totals (pivot mode)
- Started when a deposit, withdrawal, fee or waiver is added in pivot mode, before the replay.
- A deposit adds to total deposits and the book balance. A withdrawal adds to total withdrawals and takes from the book balance. A withdrawal fee adds to both the withdrawal fee and the fee charge totals and takes from the book balance once; an annual fee likewise with the annual fee total. A charge payment adds to the fee or the penalty total and takes from the book balance. A waiver adds to the waived totals. A dividend payout, a hold and a reversal record change nothing.

### O8 Calculate: replay, then refresh
- Started by most operations. Runs O1 then O5 in full mode, or O3 then O6 in pivot mode. Between the two, only on an account with interest or overdraft interest, works out interest periods and sets interest earned.

### O9 Post interest while handling another operation
- Started instead of O8 when the act is dated before the last interest posting.
1. Runs O8. With no interest and no overdraft interest there are no periods and it ends there.
2. Otherwise adds, corrects or reverses interest and tax rows, replays again (from zero, or from the pivot balance in pivot mode once interest has been calculated before) and refreshes the totals again.

### O10 Check the balance after a change
- Started by withdrawals, undoing, adjusting, charges and the like, after O8.
- One form walks the sorted live rows from zero or the pivot balance and refuses if any running balance falls below what must stay, counting the enforced minimum balance and guarantor holds; for a withdrawal it also counts the savings hold total. Another form, used by undo, adjust, charge and waiver, does not count the savings hold total. The form used by O18 looks only at the final book balance.
- Overdraft accounts may go down to the overdraft limit. A forced withdrawal may go to the limit set for forcing.
- Refusal stops the request; nothing of it is stored.

### O11 Deposit
- Started by a person or program through the request interface, one in a batch, or a row of an import file.
- Given: account, date, optional time, amount, payment details.
1. Loads the account (locked, with the window, in pivot mode).
2. Refuses an account or client that is not active, blocked credits, a future date, a date before activation, and in pivot mode a date before the permitted one.
3. Adds a deposit row: to the full list, or to the window with O7. In full mode reverses accrual rows dated on or after it. Clears an inactive or dormant sub-status.
4. Runs O8 or O9.
5. Stores the deposit row, in pivot mode the whole window, then the account with its totals and, in full mode, its rows. Books accounting entries.
- Ends with everything stored together, or refused or failed with nothing stored.

### O12 Group deposit to several accounts
- Started by a person for a group savings account. Runs O11 for each account named, in one unit of work, and adds each amount to the parent account's own total. If one is refused, none is kept.

### O13 Withdrawal
- Started and given as O11.
1. Loads the account as O11. Refuses blocked accounts or debits, not active, future date, before activation, before the permitted date, and within the lock-in period.
2. For each withdrawal fee charge, adds a withdrawal fee row and marks the charge paid. A charge with free withdrawals is instead counted; once the count is passed, its fee row is added to the full list, also in pivot mode, with the running totals unchanged by O7.
3. Adds the withdrawal row (in pivot mode with O7).
4. Runs O8 or O9.
5. Runs O10 with savings holds counted.
6. Stores the withdrawal row, in pivot mode the window, then the account; books accounting entries.
- Ends as O11.

### O14 Forced withdrawal
- As O13, for a person with that right, where the setting for forcing is on. O10 allows the balance down to the forcing limit.

### O15 Put an amount on hold
- Started by a person or program, or in a batch. Given: account, date, amount, reason, whether a lien.
1. Loads the account as O11.
2. Refuses a non-positive amount, a missing reason, an account not active, a date before the last transaction, and an amount above the lien limit for a lien, or above what may be withdrawn otherwise; on an overdraft account only when above both that and the overdraft limit.
3. Makes a hold row; adds the amount to the savings hold total; gives the row the current book balance as running balance.
4. Refuses a date not permitted by the settings.
5. Stores the row on its own, without adding it to the list in memory; in pivot mode stores the window; stores the account.
- No replay and no refresh of totals. Book balance unchanged.

### O16 Release an amount on hold
- Started by a person or program, or in a batch. Given: account and the row to release.
1. Reads that row, and clears its reason.
2. Refuses if none is found, if it already names a release row, or if the account is not active. It does not look at the row's type or whether it is reversed.
3. Makes a release row for the same amount dated today; it takes over the reversed mark of the hold.
4. Then loads the account as O11, gives the release row the current book balance as running balance and refuses a date not permitted.
5. Subtracts the amount from the savings hold total.
6. Stores the release row, writes its number on the hold row, and stores the account (and the window in pivot mode).
- No replay and no refresh of totals. Both rows stay live.

### O17 Undo a transaction
- Started by a person or program, or in a batch. Given: account and row. Always full mode.
1. Loads the account without a lock, then reads the row.
2. Refuses: no such row, a date not permitted, a row that is part of a transfer, an account type that may not be modified, not active, already reversed.
3. Marks the row reversed; if it paid charges, takes the payments back from the charges. Any type of row may be named, a hold included; the savings hold total is not changed.
4. For a withdrawal, also reverses its fee rows (O20).
5. Runs O8 or O9 without reversal records, then O10 without savings holds. Sets a sub-status by balance.
6. Stores account and rows; books accounting entries.

### O18 Reverse a transaction with a reversal record
- Started by a person or program. Given: account, row, and whether all rows with the same reference are meant.
1. Loads the account by H9 (locked in pivot mode), then reads the row, or every row with that reference.
2. Refuses as O17, except the date check comes later.
3. For each row makes a reversal record (same date, amount and type, live mark for "reversed" off, "reversal record" on, naming the original, sharing its charge links) and marks the row reversed.
4. For each row runs O8 or O9 with reversal records asked for, checks the date in pivot mode, and checks the book balance (last form of O10).
5. Stores the account, then the reversal records and the window; books accounting entries.
- In full mode the reversal records are stored without being added to the list replayed.

### O19 Adjust a deposit or withdrawal
- Started by a person or program, or in a batch. Given: account, row, new date, amount, details. Always full mode.
1. Reads the row; refuses if none, not a deposit or withdrawal, already reversed, or part of a transfer.
2. Loads the account without a lock; refuses not active or not modifiable.
3. Marks the row reversed and reverses withdrawal fee rows (O20).
4. Adds a new deposit row, or a new withdrawal row with its fees, with a new reference. The new row does not name the old one.
5. Stores the new row; runs O8 or O9; runs O10 without savings holds.
6. Stores account and rows; books accounting entries.

### O20 Reverse the fee of a withdrawal
- Started by O17 and O19. If the withdrawal has a reference, reverses the withdrawal fee rows of the same account with that reference. If not, reverses the row whose number is one higher if that is a withdrawal fee.

### O21 Calculate interest on request
- Started by a person or program. Loads by H9, runs O8, stores window and account. On an account without interest it is a replay and refresh and nothing more.

### O22 Post interest on request
- Started by a person or program, with or without a date. Loads by H9. Does nothing to an account with no interest and no overdraft interest. Otherwise runs O9 and stores.

### O23 Pay a charge
- Started by a person or program, or in a batch. Given: account, charge, date, amount. Always full mode.
1. Reads the charge and through it the account, without a lock.
2. Refuses a holiday or non-working day where the settings say so; reads the last row not reversed on or before the date and refuses when its running balance could not bear the amount.
3. Marks the charge paid by the amount and adds a withdrawal fee, annual fee or charge payment row, linked to it.
4. Runs O8 or O9, then O10 without savings holds.
5. Stores the row, then the account; books accounting entries.

### O24 Pay due charges (scheduled)
- Started by a scheduled or hand-run job. For each due charge repeats O23 for the outstanding amount, dated today, until the charge is no longer due. Each payment is its own unit of work: earlier ones stay when a later one fails. Too low a balance is skipped; other failures are gathered and reported at the end.

### O25 Apply annual fees (scheduled)
- Started by a scheduled or hand-run job. For each due annual fee repeats O23 for the full fee, dated on each due date, until the due date is not before today, in one unit of work per charge. A failure is logged and skipped. The request of the same name for one account reaches nothing: its handler does no work.

### O26 Waive a charge
- Started by a person or program. Reads the charge, through it the account without a lock, then loads by O4 when in pivot mode. Marks the charge waived, adds a waiver row, runs O8 or O9, then O10 without savings holds, and stores. The waiver changes no balance.

### O27 Inactivate a repeating charge
- Started by a person or program. Refuses a charge that does not repeat or is due. If overpaid, undoes its last payment through O17, again and again until it is not overpaid; then marks the charge inactive.

### O28 Add a charge
- Started by a person or program, or in a batch. Loads the account in full mode without a lock; refuses a closed account, another currency, a due date on a holiday or non-working day where the settings say so. Stores the charge. No row, balance or total changes.

### O29 Activate an account
- Started by a person or program, or a row of an import file.
1. Sets the account active. If an opening amount is required, runs O11 for it, in full mode.
2. Pays charges due at activation, adding their rows.
3. Runs O8 or O9 in full mode; checks; stores; books accounting entries.

### O30 Activate a group of accounts
- Started by a person. Runs O29 for each account of the group in one unit of work.

### O31 Open and activate a default account with a client
- Started when a client is created or activated with a default savings product. Creates, approves and activates the account and does the steps of O29 in the client's unit of work.

### O32 Apply for an account
- Started by a person or program, in a batch, for a group, or by an import file. Stores a new account in the applied state with zero totals and no rows.

### O33 Close an account
- Started by a person or program, or for each account of a group. Always full mode, no lock.
1. Refuses if the savings hold total is above zero, the account is blocked, linked to an active loan, or interest was required to be posted on that date and was not.
2. If asked and the book balance is above zero, runs O13 for the whole book balance without fees.
3. Refuses if a balance is left; sets closed; stores.

### O34 Block an account
- Started by a person or program with a reason. Sets the sub-status to blocked and stores the account. No row, balance or total changes.

### O35 Propose the transfer of a client's account to another office
- Started when a client's transfer is proposed, for each active account. Refuses a date before the last transaction. Adds a row for the step with the current book balance as amount and no movement, sets the account to "transfer in progress", runs O8 in full mode, stores the row, then the account, and books accounting entries. In the unit of work of the client's transfer.

### O36 Transfer between two savings accounts
- Started by a person or program.
1. Locks both accounts in the order of their numbers, then loads both in full mode.
2. Runs O13 on the first and O11 on the second, both in full mode, and stores a transfer record.
- One unit of work: both or neither.

### O37 Transfer from savings to a loan
- Started by a person or program. Loads the savings account in full mode without a lock, runs O13 on it, repays the loan, stores the transfer record. One unit of work.

### O38 Transfer from a loan to savings
- Started by a person or program. Loads the savings account in full mode without a lock, refunds the loan, runs O11 on the savings account, stores the transfer record. One unit of work.

### O39 Transfer done by the system
- The shared steps of O40 to O42, O47 and O80 to O87.
1. Between two savings accounts, when no earlier transfer record is given, locks both in order of number. Otherwise takes no lock.
2. Loads the accounts in full mode, or uses an account the caller had already read, or those of the earlier record.
3. Runs O13 on a savings account giving, with or without its fee and with or without the balance check as the caller says; runs O11 on one receiving. A transfer of interest may be dated one day later, by a setting.
4. Repays, pays a charge on, or refunds the loan where one side is a loan. Stores the transfer record.
- In the caller's unit of work, or its own where the caller has none.

### O40 Run standing instructions (scheduled)
- Started by a scheduled or hand-run job. For each instruction due: where part payment is allowed, reads the source account without a lock, works out from the amount available how much can go, and passes that same loaded account on. In one unit of work marks the instruction as run for the date and runs O39. A second run for the same date finds it marked and does nothing. A failure is recorded separately.

### O41 Collect loan fees by transfer (scheduled)
- Started by a scheduled or hand-run job. Runs O39 for each loan charge due, from the linked savings account. Failures are gathered and reported at the end.

### O42 Move interest to linked savings (scheduled)
- Started by a scheduled or hand-run job. Runs O39 for each interest posting of a deposit account that is set to go to a linked savings account.

### O43 Undo a transfer
- Started by a person or program. Finds the one transfer by its number; refuses one already reversed and one that is a loan's disbursement. Runs O17, transfer rows allowed, on the savings row of the giving side, then on that of the receiving side; reverses the loan's entry where one side is a loan; marks the record reversed.

### O44 Pay a share dividend (scheduled)
- Started by a scheduled or hand-run job for posted dividends. Loads the linked account in full mode without a lock and runs O11 with a dividend payout row instead of a deposit, then marks the dividend paid.

### O45 Assign a guarantor
- Started when a guarantor with a savings account is added to an approved or disbursed loan. Adds to the guarantor hold total with a dated entry; refuses when the amount available would be negative. No row, no replay.

### O46 Hold guarantor funds on loan approval
- Started by the loan's approval. For each guarantor's account, runs O5 over the rows dated up to the approval date, adds the guarantor hold with its entry, checks the amount available, then runs O5 over the full list. No replay. A refusal undoes the approval with it.

### O47 Recover a loan from its guarantors
- Started by a person or program. For each guarantor runs O39 for the remaining guarantee, with the balance check excepted.

### O48 Prepare an interoperation transfer
- Started by a payment network. Given: account, transfer code, amount, fee.
- For a payment out: finds the account without a lock; refuses if the amount available is below amount and fee, or if a hold with that code exists. Makes a hold row dated today with the book balance as running balance, adds amount and fee to the savings hold total, adds the row to the full list and stores. No replay.
- For a payment in: checks and stores nothing.

### O49 Commit an interoperation transfer
- Started by a payment network. Refuses if a withdrawal (or deposit) with the code exists.
- Payment out: finds the first hold row with the code; refuses if none, if the total differs, or if the amount available plus the hold is below the total. If it is not released, makes and stores a release row without a running balance, links it, takes the total from the savings hold total and stores the account. Then runs O13 in full mode for the requested amount alone.
- Payment in: runs O11 in full mode.

### O50 Release an interoperation transfer
- Started by a payment network. Finds the hold row by its code; refuses if none or already released. Makes a release row dated today with the book balance as running balance, stores it, links it to the hold, takes the amount from the savings hold total and stores the account. No replay.

### O51 Post interest for all accounts (scheduled)
- Started by a scheduled or hand-run job, with a number of workers and a batch size.
1. Reads a page of active accounts, whose interest is posted no later than yesterday, with their totals, version and rows, without a lock. In pivot mode only rows dated on or after "interest posted till". The "reversal record" mark is not read; each such row is taken as not one. A charge link is attached to a row only where the charge differs from the one last attached.
2. In pivot mode drops rows up to and including the first live interest row and takes its running balance as the pivot balance; otherwise the pivot balance is zero.
3. Splits the page among workers while the next page is read. For each account with interest or overdraft interest runs O52. Leaves other accounts as read.
4. Each worker, in one unit of work, writes only if some account in its batch has a new row with an amount: writes the totals of each account of the batch if its version is still the one read, raising the version; skips an account whose version changed; inserts new rows; rewrites marks, amounts, dates and derived values of the rows read, by number; stores tax details and accounting entries. Hold totals are not written.
- An account that fails stops its whole batch from being written. Concurrency failures are tried again, up to three times.

### O52 Replay inside the scheduled interest posting
- Started by O51, step 3.
1. Orders the rows by transaction date, then submitted date, then number.
2. Starts from zero, or from the pivot balance in pivot mode, and walks as O1, changing the running balance only where it differs.
3. A stored row whose overdraft amount differs is replaced as in O2, with or without interest on the account, without a reversal record.
4. Refreshes the totals. In full mode as O5 with these differences: the fee charge total is replaced by the total of waived fees and the penalty total by the total of waived penalties, and those are what is subtracted; deposits marked as reversal records are not left out of total deposits. In pivot mode as O6, but adding only the change in interest, tax and overdraft interest.
5. Adds interest, overdraft interest and tax rows, replays again and refreshes again.

### O53 Add accruals (scheduled or on request)
- Started by a scheduled or hand-run job. For each account of a product with accrual accounting, reads it in full mode, adds accrual rows that move no balance with a running balance from the period, sets the date accrued till and stores. One unit of work for all; a failure stops all.

### O54 Set accounts inactive (scheduled)
- First part of a scheduled or hand-run job that then does O91 and O92, all in one unit of work. Picks active accounts by the date of the last live deposit or withdrawal. Loads each in full mode without a lock, adds rows for its inactivity charges, sets the sub-status, runs O1 and O5 and stores.

### O55 Collection sheet deposits
- Started by a person saving a collection sheet. For each savings line runs O11 through the deposit services, in full mode.

### O56 Import savings accounts from a file
- Started by a person uploading a file. For each row sends the requests of O32, O66 and O29. Each request is its own unit of work; a failed row is marked in the file and the rest go on.

### O57 Import savings transactions from a file
- Started by a person uploading a file. For each row sends O11 or O13. Each is its own unit of work; a failed row is marked and the rest go on.

### O58 Batch of requests
- Started by a program. Runs application, deposit, withdrawal, hold, undo, adjust, release, charge and loan requests listed together, each on its own, or all in one unit of work where asked; then the first failure undoes all.

### O59 Take a deposit into a recurring deposit account
- Started by a person or program, or by an import file. The same kind of record as H1 with another type. Runs O11 in full mode. O97 to O101 are the other operations on fixed and recurring deposit accounts; none of them changes an ordinary savings account except through O39.

### O60 Read an account
- Started by a person or program. Reads the stored totals and hold totals and shows H7 as computed in the read. Changes nothing.

### O61 Change whether tax is withheld
- Started by a person. Sets the mark on the account; refuses when it has no tax group. No row or total changes.

### O62 Repoint transfers to replacements
- Started when accounting entries are booked after O8 or O9, in every operation above on an ordinary savings account that books them. Follows H10 to the last replacement and makes the transfer record name it.

### O63 Upgrade the stored data at start-up
- Started when the application starts. Adds the columns for reversal records (existing rows: not one), submitted date (existing rows: their created date), reason, time, external identifier and others. No step found recomputes balances or totals.

### O64 Repeat a request
- Started by the application when a request fails by a concurrency conflict: runs it again from the start, up to three times by default, unless it is within a batch that is one unit of work, which is repeated whole. A request with an idempotency key already seen is not run again; its earlier outcome is returned.

### O65 Change an application
- Started by a person or program. Loads the account and changes its terms before activation; refuses otherwise. No row or total changes.

### O66 Approve an application
- Started by a person or program, for a group, or by an import file. Sets the approved state. No row or total changes.

### O67 Undo an approval
- Started by a person or program, or for a group. Sets the state back to applied. No row or total changes.

### O68 Reject an application
- Started by a person or program, or for a group. Sets the rejected state. No row or total changes.

### O69 Withdraw an application
- Started by a person or program for the applicant. Sets the withdrawn state. No row or total changes.

### O70 Delete an application
- Started by a person or program. Refuses any state but applied. Deletes the notes, then the account with whatever rows and charges it has.

### O71 Unblock an account
- As O34, setting the sub-status back to none.

### O72 Block credits
- As O34, setting the sub-status that makes O11 refuse.

### O73 Unblock credits
- As O34, lifting O72.

### O74 Block debits
- As O34, setting the sub-status that makes O13 refuse.

### O75 Unblock debits
- As O34, lifting O74.

### O76 Accept a transfer between offices
- As O35, on acceptance: adds the acceptance row in the new office, sets the account active and, if named, its officer; runs O8 in full mode and stores.

### O77 Withdraw a transfer between offices
- As O35, on withdrawal of the proposal: adds the withdrawal-of-transfer row, sets the account active; runs O8 in full mode and stores.

### O78 Reject a transfer between offices
- Started when a client's transfer is rejected. Sets each account to "transfer on hold" and stores it. No row and no replay.

### O79 Refund an overpaid loan to savings
- Started by a person or program. Loads the savings account in full mode without a lock, refunds the loan, runs O11, stores the transfer record. One unit of work.

### O80 Disburse a loan to savings
- Started by a person or program, or in a batch, with the loan's disbursal. Runs O39 from the loan to the linked savings account.

### O81 Take a loan's down payment from savings
- Started with a disbursal where the loan asks for an automatic down payment. Runs O39 from the linked savings account.

### O82 Take loan charges from savings at disbursement
- Started with a disbursal, for each charge to be paid by transfer. Runs O39 from the linked savings account.

### O83 Pay a loan charge from savings on request
- Started by a person or program. Runs O39 from the linked savings account.

### O84 Open a fixed deposit from savings
- Started by activating a fixed deposit account set to be paid by transfer. Runs O39 from the linked savings account to the deposit account.

### O85 Open a recurring deposit from savings
- As O84, for a recurring deposit account.

### O86 Pay out a closed fixed deposit to savings
- Started by closing the account, at or before maturity, with payout by transfer. Runs O39 from the deposit account to the chosen savings account.

### O87 Pay out a closed recurring deposit to savings
- As O86, for a recurring deposit account.

### O88 Release a guarantor
- Started when a guarantor is removed from a loan. Takes the remaining guarantee from the guarantor hold total with a dated entry. No row, no replay.

### O89 Release guarantor funds on a loan repayment
- Started by the repayment. Takes a share of the principal repaid from the guarantor hold totals, other guarantors first, then the borrower's own. No row, no replay.

### O90 Release all guarantor funds
- Started by writing off the loan. As O88 for every guarantor.

### O91 Set accounts dormant (scheduled)
- Second part of the job of O54. Changes the sub-status of the accounts picked by date. No row, no replay.

### O92 Escheat accounts (scheduled)
- Third part of the job of O54. Closes each account picked by date with sub-status escheat; if the book balance is above zero adds an escheat row for it, a type that moves no balance; runs O1 and O5 in full mode and stores.

### O93 Change a charge
- Started by a person or program. Loads the account without a lock, changes the charge's amount or due date and stores the charge alone. Refuses due dates as O28.

### O94 Delete a charge
- Started by a person or program. Refuses on an approved, active or closed account. Otherwise removes the charge.

### O95 Assign an officer
- Started by a person or program. Sets the officer on the account. No row or total changes.

### O96 Remove an officer
- As O95, clearing the officer.

### O97 Undo a transaction on a fixed or recurring deposit
- Started by a person or program. The steps of O17 in full mode, on those accounts.

### O98 Adjust a transaction on a fixed or recurring deposit
- Started by a person or program. The steps of O19 in full mode, on those accounts.

### O99 Calculate or post interest on a fixed or recurring deposit
- Started by a person or program. Runs O8 or O9 in full mode, on those accounts.

### O100 Pay or waive a charge on a fixed or recurring deposit
- Started by a person or program. The steps of O23 and O26 in full mode, on those accounts.

### O101 Update maturity of deposits (scheduled)
- Started by a scheduled or hand-run job. For each account updates its maturity standing and interest in full mode. A matured fixed deposit set to pay out is closed into its chosen savings account through O39; one set to reinvest opens a new fixed deposit. A failure is logged and the rest go on.

### O102 Close a group of accounts
- Started by a person. Runs O33 for each account of the group in one unit of work.

### O103 Quote an interoperation transfer
- Started by a payment network. Finds the account without a lock, compares H7 with the amount and fee. Changes nothing.

### O104 Read an account's rows
- Started by a person or program. Reads rows with their stored running balances, latest date first, then latest created, then highest number. Changes nothing.

### O105 Undo all transfers of a loan
- Started by undoing the loan's disbursal. For each transfer record of the loan runs O17, transfer rows allowed, on the savings row of each side and marks the record reversed, in the unit of work of the undoing.

### O106 Reverse guarantor entries
- Started by undoing a loan's approval, its disbursal, its write-off, or by adjusting a repayment. Marks the guarantor entries reversed and adds to or takes from the guarantor hold totals to match. No row, no replay.

### O107 Run an operator's own query job
- Started by a scheduled or hand-run job. Reads with a query the operator wrote and adds the results to a store the operator named. Nothing found limits which records it may name.

## Identification

### I1 Account by number
- Finds one or none; none is refused. Most operations also check that the user's office may see it.

### I2 Account by external identifier
- One or none. Used by requests and by O48 to O50.

### I3 Transaction row by number and account
- One or none; used by O16, O17, O18, O19. It does not limit type or marks.

### I4 Transaction rows by reference (O18, all rows)
- One or several, reversed ones and reversal records included, and not limited to one account. All are taken. Rows with no reference: the lookup is by an empty value, and the code does not say what is meant.

### I5 Fee rows of a withdrawal (O20)
- With a reference: several may match; those of the same account that are withdrawal fees and not reversed are all taken. Without: the row numbered next, if any, and if a withdrawal fee.

### I6 Rows of the window (O4)
- By account and date on or after the start; none, one or several, all taken, live or not.

### I7 Row giving the pivot balance, relaxing days on (O4)
- By account and one exact date, live only. None: pivot balance not set. Several: the highest number is taken, whatever its type.

### I8 Row giving the pivot balance in the scheduled posting (O51)
- Among rows from "interest posted till" on, in read order, the first live interest or overdraft interest row. None: every row read is dropped and the pivot balance stays unset.

### I9 Last row before a charge payment (O23)
- By account, date on or before, not reversed; ordered by date then number, highest first; one is taken. Reversal records are not left out.

### I10 Hold row by transfer code (O48, O49, O50)
- By type, code and receipt number among the account's rows, in list order; several may match and the first is taken, released or not, reversed or not.

### I11 Charge by number and account
- One or none; none is refused.

### I12 Accounts for the scheduled posting (O51)
- Active accounts numbered above the last one seen, up to the page size. The inner selection states no order.

### I13 Linked account of a loan or deposit
- By the link record; one or none; none is refused with a message.

### I14 New rows of the scheduled posting
- After inserting, looked up by a reference generated for each; one each.

### I15 Which rows count in a replay
- Full mode: all rows of the account. Pivot mode: all in the window. Each is told apart as reversed, reversal record or live by its two marks alone. A replacement is not marked as one in storage.

## Together

### T1 Pivot-mode work on one account
- O11, O12, O13, O14, O15, O16 (from step 4), O18, O21, O22.
- Each reads the account row with a lock held to the end of its unit of work. A later one waits, then reads what the first stored. Window rows are locked too.

### T2 Full-mode work on one account
- O11 to O19, O21 to O29, O33, O35, O37, O38, O44, O48 to O50, O53, O54, O55, O76, O77, O79, O92.
- They take no lock when reading, so two can be in progress at once on copies of the same state.
- When storing a changed account, the later one finds the version changed and fails; all it wrote is undone, and O64 repeats a request.

### T3 Transfers
- O36, and O39 between two savings accounts without an earlier record, lock both accounts first in order of number, and so wait for each other and for T1. O37, O38, O79 and O39 with a loan on one side take no lock and stand as T2. Against T2 the lock makes the other's write wait, and the version decides as in T2.

### T4 O19 and O16 read a row before the account
- The row is read without a lock. O16 clears its reason and checks it for a release before it takes the account (locked in pivot mode). Another release or undo of that row can come between. In full mode a change of the account in between shows as a changed version when the account is stored.

### T5 Two holds, or a hold and a withdrawal
- In pivot mode T1. In full mode both may check against the same amount available; the one that stores second fails by the version, since both change the account.

### T6 Undo and waiver and charge payment in pivot mode
- O17, O19, O23, O24, O25, O26, O27, O43 load the account without a lock even in pivot mode. Against T1 they are kept apart only by the version.

### T7 O40 with part payment
- The amount is worked out from an account read before the lock of O39. The same loaded account is then used. A change stored in between shows as a changed version.

### T8 Guarantor holds
- O45, O46, O47, O88, O89, O90 and O106 reach the account through the loan and the guarantor's link, without a lock; the version applies when the account is stored.

### T9 Scheduled posting against everything else
- O51 reads without a lock and may read other work not yet finished in the writing step. It holds nothing between reading and writing. It writes an account only when the version is the one read; otherwise it skips that account, totals and rows, until the next run. A request that read the account before and stores after fails by the version.

### T10 Two workers or two runs of the scheduled posting
- Workers of one run take different accounts. For two runs over the same account the version lets the first write and makes the second skip.

### T11 Hold row stored beside a replay
- In O15 the row is stored in the same unit of work as the account, but is not in the list in memory. A replay already in progress elsewhere does not see it and is decided by the version.

### T12 Second run of the same request
- Two sent with the same idempotency key: the second is refused as under processing, or gets the first's outcome. Without a key both run, one after the other.

### T13 Several operations in one unit of work
- O12, O27, O30, O36, O53, O54 with O91 and O92, O58 (as one unit), O102 and O105 change accounts one after the other. The same account in memory is used again, and with it its pivot balance and window.

### T14 Readers
- O60, O103 and O104 take nothing and see what is stored, or their own earlier view within one unit of work.

## Relied on

The files and lines of each source are given under Where read.

### R1 Unit of work (all stored or none)
- Source: transaction marks on the request handlers and services, and the command service that wraps each request; the database.
- Holds for PostgreSQL, the standard one, and for MySQL and MariaDB, described in the project's readme as deprecated. No difference stated in the project.
- Promises that rows, totals, hold total and accounting entries of O11 to O61 are stored together or not at all.
- Does not cover: O24, O56, O57, and O58 when not asked as one unit, which are several units.

### R2 Row lock
- Source: the locking marks on the account and row lookups; the note there says "SELECT ... FOR UPDATE" in ascending order of number.
- All three databases; the project states no difference.
- Promises that a second locking read of the same account waits until the first unit of work ends. Applied to T1 and the first line of T3.
- Does not cover: plain reads, so all of T2, T6, T8, the unlocked transfers of T3 and step 1 of O51.

### R3 Version check
- Source: the version field on the account in the domain code, handled by the persistence library; the scheduled posting states the same check in its own update.
- All databases.
- Promises that storing an account whose version has changed since it was read fails (or, in O51, writes nothing).
- Does not cover: changes to a row, a charge or a guarantor entry stored without the account changing. Whether a change to rows alone raises the account's version is not stated in the project.

### R4 Isolation between units of work
- Source: the shipped settings name "repeatable read" for the main connection pool. The code that builds each tenant's pool copies driver, query, commit and other settings and no isolation level; the persistence transaction manager refuses any other than the default. So tenants' work runs at the database's own default, which the project does not state.
- The writing step of O51 asks for "read uncommitted". What a database makes of that is not stated in the project.
- Does not cover: reading a value, deciding on it and writing later, which rests on R2 and R3.

### R5 Repeating after a conflict
- Source: application settings: three tries by default, one second first, doubled after, for concurrency failures. Can be changed by the operator.
- Applied by O64 to requests and by O51 to its writing step.
- Does not cover: O24, O25, O42, O44, O53, O54, O91 and O92 started by jobs, nor failures of other kinds.

### R6 Generated numbers rise
- Source: the row table defines an automatically increasing number.
- Used by the last step of the order in O1, O3 and O52, and by I5, I7 and I9.
- What the databases promise about gaps or about order between parallel units of work is not stated in the project.

### R7 Moment created
- Source: audit fields set by the persistence layer when a row is first stored; an older column beside it.
- Used for the order of rows on the same date in O1 and O3. Rows not yet stored have none and come last. Rows written by O51 get the time of that writing.
- Does not cover: O52, which orders by submitted date instead.

### R8 No shared cache of accounts
- Source: the persistence settings turn the shared cache off by default.
- Promises that each unit of work reads from the database. Within one unit of work an account read again is the one already in memory.

### R9 Amounts stored to six decimals
- Source: the schema gives amounts 19 digits with 6 decimals. Amounts in work are rounded to the currency's decimals, and to its multiple when it has no decimals, by the tenant's rounding rule (setting, shipped value 6).
- Applied at every step of O1, O3, O5, O6, O52.

### R10 Unique external identifier, and references that are not unique
- Source: the schema has a unique rule on a row's external identifier; the unique rule on the reference was dropped by a later change.
- Promises one row per external identifier. Does not cover the reference used in I4 and I5, or the transfer code in I10.

### R11 Stored running balance as opening balance
- Source: none found that states it. O4 and O51 take it from what an earlier replay, or the adding of a hold or release row, stored.
- It is what an earlier O1, O3 or O52 wrote, or the book balance in O15, O16, O48, O50; the release row of O49 has none until the replay that follows.

### R12 Settings stay the same
- Source: the settings table, read at each step that needs one. The mode is read at the start of a request or of O51 and again when a date is checked.
- No code found that rebuilds an account when the mode is changed.

### R13 Business date
- Source: the tenant's date setting and its scheduled change. Used for release rows, charge jobs and future-date refusals.

### R14 No other writer
- Source: none found. Operators can run their own report queries and an ad hoc job that writes the results of a query into a table they name; the code found does not keep these off the savings tables.
- A savings close-of-business process is prepared, with a lock record for accounts, but nothing found applies that lock or makes other operations respect it.

### R15 Callers name the right row
- Source: none found. O16 and O17 rely on the caller for the type of row named.

## Where read

Paths are under the project root. SD stands for `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain`, SS for its sibling `service`, C for `fineract-core/src/main/java/org/apache/fineract/portfolio/savings`, P for `fineract-provider/src/main/java/org/apache/fineract`, PS for `P/portfolio/savings/service`, PD for `P/portfolio/savings/domain`, W for `PS/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java`, T for `P/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java`, DB for `fineract-provider/src/main/resources/db/changelog/tenant/parts`.

- H1: `SD/SavingsAccount.java` 141-353, 734-740. H2: `SD/SavingsAccountSummary.java` 39-88. H3: `SD/SavingsAccountTransaction.java` 69-152, 384-413, 651-667, 851-949; `C/SavingsAccountTransactionType.java` 35-54, 180-188. H4: `SD/SavingsAccount.java` 348-349, 3611-3621. H5: `SD/SavingsAccount.java` 2790-3060; `SD/SavingsAccountTransaction.java` 908-949. H6: `SD/SavingsAccount.java` 299-300, 3265-3275; `SD/DepositAccountOnHoldTransaction.java` 115-117. H7: `SD/SavingsAccount.java` 3254-3289; `PS/SavingsAccountReadPlatformServiceImpl.java` 563-572, 1115-1122. H8: `SD/SavingsAccountSummary.java` 39-88. H9: `P/infrastructure/configuration/domain/ConfigurationDomainServiceJpa.java` 364-385, 443-447, 634-641; `DB/0002_initial_data.xml` 364-383; `DB/0251_add_disallow_backdated_transactions_configuration.xml`. H10: `SD/SavingsAccountTransactionReplacement.java`; `SD/SavingsAccount.java` 326-327. H11: `T` whole; `fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/SavingsAccountTransfersServiceImpl.java` 42-115. H12: `P/interoperation/service/InteropServiceImpl.java` 633-638.
- O1, O2, O3: `SD/SavingsAccount.java` 794-900; `SD/SavingsAccountTransactionComparator.java` 27-44. O4: `PD/SavingsAccountAssembler.java` 342-397. O5, O6, O7: `SD/SavingsAccountSummary.java` 93-252; `SD/SavingsAccountTransactionSummaryWrapper.java` 34-144. O8: `SD/SavingsAccount.java` 695-723. O9: `SS/SavingsAccountPostInterestServiceImpl.java` 45-189. O10: `SD/SavingsAccount.java` 1253-1442, 2335-2357.
- O11: `W` 282-349; `PD/SavingsAccountDomainServiceJpa.java` 194-252; `SD/SavingsAccount.java` 915-1002. O12: `W` 269-280. O13: `W` 356-420; `PD/SavingsAccountDomainServiceJpa.java` 100-172; `SD/SavingsAccount.java` 1036-1223. O14: `W` 422-487. O15: `W` 1894-1940; `P/portfolio/savings/data/SavingsAccountTransactionDataValidator.java` 92-108, 240-326. O16: `W` 1942-1988; same validator 328-352. O17: `W` 794-870; `SD/SavingsAccount.java` 2195-2306. O18: `W` 744-792; `PD/SavingsAccountDomainServiceJpa.java` 316-373. O19: `W` 872-972. O20: `W` 979-993. O21: `W` 513-553. O22: `W` 555-662. O23: `W` 1457-1588. O24: `W` 1516-1534 and `P/portfolio/savings/jobs/payduesavingscharges/PayDueSavingsChargesTasklet.java`. O25: `W` 489-511; `P/portfolio/savings/jobs/applyannualfeeforsavings/ApplyAnnualFeeForSavingsTasklet.java`; `P/portfolio/savings/handler/ApplyAnnualFeeSavingsAccountCommandHandler.java` 46. O26: `W` 1363-1432. O27: `W` 1615-1677. O28, O93, O94: `W` 1237-1361, 1434-1455; `SD/SavingsAccount.java` 2768-2862. O29: `W` 198-267; `SS/SavingsAccountActivationServiceImpl.java` 41-82. O30: `W` 175-196. O31: `PS/SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java` 653-681; `P/portfolio/client/service/ClientWritePlatformServiceJpaRepositoryImpl.java` 315, 718-744. O32, O65 to O70: the same application service 119-137, 287-300, 383-402, 441-540, 542-600. O33, O102: `W` 1021-1128; `SD/SavingsAccount.java` 2587-2652; validator 177-217. O34, O71 to O75: `W` 1841-1892, 1990-2090. O35, O76, O77, O78: `W` 1130-1235; `P/portfolio/transfer/service/TransferWritePlatformServiceJpaRepositoryImpl.java` 403-421.
- O36, O37, O38, O79: `T` 105-233, 624-681. O39, O80 to O87: `T` 299-493; `PS/DepositAccountWritePlatformServiceJpaRepositoryImpl.java` 177, 281; `P/portfolio/loanaccount/service/LoanWritePlatformServiceJpaRepositoryImpl.java` 470-528, 819, 875-885, 1779-1799; `P/portfolio/loanaccount/service/LoanChargeWritePlatformServiceImpl.java` 655-700; `PD/DepositAccountDomainServiceJpa.java` 97-153, 218-548. O40: `P/portfolio/account/jobs/executestandinginstructions/StandingInstructionItemWriter.java` 63-114; `fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/StandingInstructionExecutionServiceImpl.java` 30-75. O41: `P/portfolio/loanaccount/jobs/transferfeechargeforloans/TransferFeeChargeForLoansTasklet.java` 60-125. O42: `P/portfolio/savings/jobs/transferinteresttosavings/TransferInterestToSavingsTasklet.java`. O43, O105: `T` 235-295, 534-596; loan service 957. O44: `ShareAccountSchedularServiceImpl` 41-50; `P/portfolio/shareaccounts/jobs/postdividentsforshares/PostDividentsForSharesTasklet.java` 59; `PD/SavingsAccountDomainServiceJpa.java` 262-272. O45, O46, O47, O88, O89, O90, O106: `P/portfolio/loanaccount/guarantor/service/GuarantorDomainServiceImpl.java` 93-462; `GuarantorWritePlatformServiceJpaRepositoryIImpl.java` beside it 125-135, 325-340. O48, O49, O50: `P/interoperation/service/InteropServiceImpl.java` 343-504, 633-638.
- O51: `P/portfolio/savings/jobs/postinterestforsavings/PostInterestForSavingTasklet.java` 62-150; `PS/SavingsAccountReadPlatformServiceImpl.java` 252-275, 340-750; `PD/SavingsAccountAssembler.java` 399-424; `W` 686-725; `SS/SavingsSchedularInterestPoster.java` 60-450. O52: `SS/SavingsAccountInterestPostingServiceImpl.java` 58-692; `C/data/SavingsAccountSummaryData.java` 94-267; `C/domain/SavingsAccountTransactionDataSummaryWrapper.java` 31-144; `SD/SavingsAccountTransactionDataComparator.java`; `C/data/SavingsAccountTransactionData.java` 302-308, 391-397, 523-600, 730. O53: `PS/SavingsAccrualWritePlatformServiceImpl.java` 69-191. O54, O91, O92: `P/portfolio/savings/jobs/updatesavingsdormantaccounts/UpdateSavingsDormantAccountsTasklet.java` 40-75; `W` 1781-1808; `SD/SavingsAccount.java` 3320-3354. O55: `P/portfolio/collectionsheet/service/CollectionSheetWritePlatformServiceJpaRepositoryImpl.java` 144-160; `PS/DepositAccountWritePlatformServiceJpaRepositoryImpl.java` 1261-1286. O56, O57: `P/infrastructure/bulkimport/importhandler/savings/SavingsImportHandler.java` 350-390, `SavingsTransactionImportHandler.java` 120-165. O58: `fineract-core/src/main/java/org/apache/fineract/batch/service/BatchApiServiceImpl.java` 98-170, 258-347; the batch command list 143-197. O59, O97 to O101: `PS/DepositAccountWritePlatformServiceJpaRepositoryImpl.java` 177-860, 1047-1258; `PD/DepositAccountDomainServiceJpa.java`. O60, O104: `PS/SavingsAccountReadPlatformServiceImpl.java` 229, 563-572, 1115-1122, 1210. O61, O95, O96: `W` 1685-1779. O103: `P/interoperation/service/InteropServiceImpl.java` 343. O107: `GenerateAdhocClientSchedule` tasklet. O62: `PD/SavingsAccountDomainServiceJpa.java` 295-314. O63: `DB/0005`, `0009`, `0016`, `0118`, `0128`, `0256` and the savings module's `2003` to `2005`. O64: `fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java` 89-264; `CommandSourceService.java` 79-125; `RetryConfigurationAssembler.java` 56-120.
- Starts of O11 to O35 by request: `P/portfolio/savings/api/SavingsAccountTransactionsApiResource.java` 283-405, `SavingsAccountsApiResource.java` 150-602, `SavingsAccountChargesApiResource.java` 173-276.
- I1, I2: `SD/SavingsAccountRepository.java` 37-158; `SD/SavingsAccountRepositoryWrapper.java` 48-100. I3, I4, I6, I7, I9: `SD/SavingsAccountTransactionRepository.java` 32-62; for I9 also `W` 1536-1550. I5: `W` 979-993. I8, I12: as O51. I10: as O48. I11: `W` 1457-1470. I13: loan and deposit services as O39. I14: `SS/SavingsSchedularInterestPoster.java` 345-385. I15: `SD/SavingsAccount.java` 794-884.
- T1 to T14: `SD/SavingsAccountRepositoryWrapper.java` 48-100; `SD/SavingsAccount.java` 141-142; `SS/SavingsSchedularInterestPoster.java` 83-120, 288-385; the entries of the operations named.
- R1: `README.md` 61, 137-143, 219; `P/portfolio/savings/handler`; `CommandSourceService.java` 116. R2: `SD/SavingsAccountRepository.java` 42-49; `SD/SavingsAccountTransactionRepository.java` 44-55. R3: `SD/SavingsAccount.java` 141-142; `SS/SavingsSchedularInterestPoster.java` 436-442. R4: `fineract-provider/src/main/resources/application.properties` 524; `DataSourcePerTenantServiceFactory.java` 85-111; `ExtendedJpaTransactionManager.java` 60-77; `P/infrastructure/core/config/JdbcTransactionConfig.java`; `SS/SavingsSchedularInterestPoster.java` 83. R5: `application.properties` 580-584, 605-609. R6: `DB/0001_initial_schema.xml` 3838-3876. R7: `DB/0128_savings_audit.xml`; `SD/SavingsAccountTransactionComparator.java`. R8: `P/infrastructure/core/config/jpa/JPAConfig.java` 96-101. R9: `DB/0001_initial_schema.xml` 3625-3876; the money class 40-53; `application.properties` 78. R10: `DB/0016_changed_unique_constraint_of_ref_no.xml`; the savings module's `2005`. R11: `PD/SavingsAccountAssembler.java` 356-424; `W` 1894-1988. R12: as H9. R13: uses only. R14: the ad hoc job `GenerateAdhocClientSchedule` tasklet; `fineract-savings/src/main/java/org/apache/fineract/cob/savings`. R15: `W` 1942-1988, 794-870.

Not followed, or not searched:
- The documentation of the databases, the persistence library and the connection pool is not in the project; what they promise beyond the project's own words was not read.
- Whether the persistence library raises the account's version when only its rows change (R3).
- The working of the interest, tax and period calculations beyond what they do to rows and totals.
- The checks inside applying for, changing, approving, rejecting and withdrawing an application were read at the service only (O32, O65 to O69).
- Fixed and recurring deposit services were read in parts (O59, O84 to O87, O97 to O101); their own replays in their domain classes were only located.
- Who triggers each guarantor event inside the loan code, and every loan path that undoes transfers, were found by their listeners and calls, not followed to each start (O89, O105, O106). Two further ways of reversing transfers, by giving account and by loan entries, are written in the transfer service; no caller of them was found.
- The charge record's own rules for due dates and free withdrawals, and the batch strategies one by one.
- Reports, data exports and the second version of the request interface were not searched for writers beyond a search for direct writes to the savings tables, which found only the scheduled posting.
- Whether the prepared savings close-of-business process is run by anything outside this project (R14).
- When the setting for the mode is changed, whether operators are told to do anything (R12).
