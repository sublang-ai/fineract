# Account: savings interest postings

"Business today" means the date the system works on, which can differ from the calendar date (H9).
"Up-to date" means the last date a run may date a posting on.
A posting is "live" when it is not marked reversed.

## Held

### H1 Savings account transaction

One record per movement on a savings, fixed deposit, recurring deposit or current account. Interest postings are records of this kind.

- Belongs to one account and one office.
- Type: deposit, withdrawal, interest posting (credit interest), overdraft interest, withholding tax, charge payments and waivers, annual fee, withdrawal fee, dividend, accrual, amount hold, amount release, transfer start/approval/withdrawal, escheat, and others. An interest result of zero or more is held as credit interest; a negative result is held as overdraft interest with the positive amount.
- Date. Optional time of day with its offset. The business day on which it was submitted.
- Amount, with up to six decimal places.
- Reversed mark: no or yes. Nothing found sets it back from yes to no.
- Manual mark: yes on an interest posting whose period ended at a manual cutoff, otherwise no.
- Reversal-record mark and the number of the record it reverses. A reversal record is itself held with reversed = no.
- External identifier, optional, at most 100 characters.
- Batch reference number, optional. It is random and shared by the records of one deposit, withdrawal or their fees. The scheduled run gives each new posting its own. Interest posted by the account-by-account way of posting (O7) has none.
- Derived values: running balance, number of days the balance stood, the last day it stood, cumulative balance, and the part of the amount that was overdraft.
- Further marks: forced withdrawal, lien, loan disbursement, block reason, link from a hold to its release.
- Tax details and links to the charges it paid.
- Who created and last changed it, and when.

One record is distinct from another by its generated number. The external identifier, when present, is also distinct over all records. The store holds no rule that an account has one interest posting per date, per type, or per date and type.

### H2 Savings account

- Kind: savings, fixed deposit, recurring deposit, current.
- Status: submitted, approved, active, transfer in progress, transfer on hold, rejected, withdrawn, closed, premature closed, matured, invalid. Sub-status: none, inactive, dormant, escheat, block, block credit, block debit.
- Interest terms copied from the product at application: yearly rate, compounding period, posting period (daily, monthly, quarterly, half-yearly, yearly, activation anniversary), calculation by daily or average balance, days in the year, smallest balance that earns interest.
- Overdraft allowed or not, overdraft limit, overdraft rate, smallest overdraft that bears interest.
- Activation date, start date for interest calculation (optional), locked-in-until date, closing date.
- Withholding tax applied or not, and the tax group.
- Balance summary: total deposits, withdrawals, interest earned, interest posted, overdraft interest, tax, fees, the account balance, the date interest was last calculated, and the interest-posted-till date.
- Amount on hold, last closed business date, accrued-till date.
- A version number, raised by one at each recorded change.

Distinct by a generated number, by account number and by external identifier when present.

### H3 Interest-posted-till date

A part of H2 with its own effect. It is the date of the last live interest posting, of either type, in the transactions the operation has loaded. In the account-by-account way, a recalculation that finds none keeps the earlier value. The scheduled run writes its summary's value, or the last interest calculation date when that is empty.

### H4 Posting period (worked out, not stored)

Start day, end day, opening and closing balance, interest earned with its sign, whether the end is a manual cutoff, and, for split accounts in the scheduled run, whether it is the overdraft part. Its posting date is its last day when H8 "post at current period end" is on, otherwise the day after its last day. Periods are worked out anew by each operation.

### H5 Withholding tax transaction

A transaction of H1 of type withholding tax on the same date as the interest posting it was taken from. It holds no link to that posting. The date is all that joins them.

### H6 Product and its account mapping

The savings product holds the accounting rule (none, cash, periodic accrual) and a mapping from purposes to ledger accounts. "Interest receivable mapping" is one such purpose, offered under periodic accrual. It is present when the mapped ledger account number is there and is not 0.

### H7 Journal entries

Ledger lines per transaction, with debit or credit, amount, account, the transaction they belong to, and whether they are reversed or manual.

### H8 Settings that change what a run does

- Post interest at current period end: on or off. Delivered off; the interface text says to set it at database level before any interest is posted.
- First month of the financial year: 1 to 12, delivered as 1; taken as 1 when the setting is off.
- Allow backdated transactions before interest posting: delivered on. Off means "only recent history is used" (called short history below).
- Relaxing days: how many days before the interest-posted-till date a short-history operation may still reach. Delivered off.
- Reversal transactions allowed: on or off. Decides whether a deposit or withdrawal that corrects interest also writes reversal records.
- Rounding mode.

### H9 Business date and close-of-business date

One value each per tenant. When the business-date feature is off, the tenant's calendar date is used.

### H10 Job, its running mark and its history

One record per job: schedule, active or not, currently running or not, next run time, stopped-while-suspended mark, last result. A tenant also has a scheduler suspended mark. The job runner keeps its own record of each run and its status.

### H11 Close-of-business lock

At most one per savings account: owner, date taken, error text, version.

### H12 Command record

One per requested change: action, target, request text, key that identifies a repeat, status (processing, processed, error, awaiting approval, rejected), stored answer.

### H13 Charge on a savings account

Kind, amount, amount paid, waived and outstanding, due date, next instalment, active or not, and links to the transactions that paid it.

### H14 Deposit term, maturity and closure details

For fixed and recurring deposits: term, maturity date and amount, premature-closure terms, instalments, on-closure instruction, linked savings account, whether interest is transferred out.

### H15 Transfers, standing instructions and holds that lead to savings transactions

An account transfer joins the transactions at its two ends. A standing instruction has a claim per due date. A guarantor hold and an interoperation hold each reserve an amount.

## Operations

O1 to O10 work out interest. The rest change transactions or terms and reach O7 or O8.
Unless an entry says otherwise, an operation asked for by a person or program starts through O70, is one unit of work, and on any refusal or failure leaves what was held before.

**Interest**

### O1 Post interest as of a chosen date

Started by a person or program on a savings account, with the "as on" mark, a date and optionally an external identifier.

1. Checks the request: known fields only, identifier length, true/false values.
2. Loads the account and its transactions (I1, I2) and checks access to its office, and that its client or group is active.
3. With short history, refuses a date before the interest-posted-till date less the relaxing days.
4. Refuses, in this order: no date; date before the submitted or activation date; any loaded transaction, reversed ones included, dated later than the chosen date; date after business today.
5. If the credit rate is above zero, or overdraft is allowed and the overdraft rate is above zero, does O7 with the chosen date as an extra cutoff, business today as up-to date, and no reversal records. Otherwise nothing is posted and the command still succeeds.
6. Puts the external identifier on one new manual interest posting: the one dated on the chosen date, else the last new manual one. If no new manual posting was made, the identifier is not stored.
7. Saves new transactions, then changed ones and the account, checking the account's version.
8. Writes journal entries for new and newly reversed transactions, and announces the posting.

The chosen date is the first day not paid: the period ends the day before. The posting is dated on the chosen date when H8 "current period end" is off, and on the day before when it is on.
All periods from the start of calculation through business today are gone through, not only the one ending at the cutoff.
Ends: posted; unchanged when every period already has a matching posting; refused; or failed.

### O2 Post interest without a chosen date

As O1, started without the "as on" mark. Steps 3 and 4 do not run on a date. No extra cutoff is added. Cutoffs held on earlier manual postings still count.

### O3 Post interest as of a date through the transactions address

The same as O1, reached by the "post interest as on" action of the account's transactions, by account number or external identifier. It is a separate command name but runs the same steps.

### O4 Post interest through the group-account address

The "post interest" action on the parent of a group savings account. The parent's number is passed on as if it were a savings account number, and O1 or O2 runs on the savings account that has that number. The child accounts are not gone through.

### O5 Scheduled "Post Interest For Savings" job

Started by the schedule (delivered as daily at midnight), by hand, by a replay of a missed run, or by O72. It is given a number of workers and a batch size.

1. Claims the job (O71).
2. Reads a page of active accounts, of every kind, in ascending number, with their transactions, product mapping, version and tax group. Left out: deposits whose maturity date has come, accounts with no transactions, accounts with an interest-posted-till date later than yesterday. With short history, only transactions from the interest-posted-till date (or activation) are read. The page is cut first and the left-out rules on transactions and posted-till date are applied to it after, so a page can hold fewer accounts or none.
3. Splits the page into parts, one per worker; an account is in one part only. Another worker reads later pages meanwhile. An empty page ends the reading.
4. Each part does O6.
5. Waits for all parts, collects failures and goes on with the next page.

Ends: success when no part reported a failure; failed when at least one did, with the results of the other parts kept; stopped when interrupted, with finished parts kept.

### O6 Post one part of the scheduled job

1. For each account, in memory: if a rate condition as in O1 step 5 holds, does O9 with business today as up-to date and no chosen date.
2. If working out any account failed, writes nothing for the whole part and reports a failure.
3. Keeps only accounts with a new posting of non-zero amount or an interest posting newly marked reversed. With none, ends without writing. New postings of zero are not written.
4. Writes each kept account's summary where the number and the version read earlier still match, and raises the version. Where nothing matches, leaves that account out with a warning. That is not reported as a failure.
5. Inserts the new transactions of the remaining accounts, each with a random reference. The external identifier is not written; the manual mark is.
6. Rewrites, by number, the reversed mark, amount, overdraft part, balances and reversal-record mark of every transaction of those accounts that was read, with the values it holds in memory. These rows have no version check of their own.
7. Reads the inserted ones back by reference, and writes tax details and journal entries, including opposite entries for newly reversed interest and tax.

Steps 4 to 7 are one unit of work: a failure undoes them for the whole part. A failure met in these steps is reported as a job failure.

### O7 Shared: work out and store postings on one loaded account

Started by O1 to O4, O10, O11, corrections in O20 onwards, and deposit operations. Given the loaded account, an up-to date, perhaps a chosen date, whether to write reversal records.

1. Takes the up-to date as given; for a recurring deposit not later than maturity.
2. Does O8, which gives the periods. With no periods, stops.
3. For each period whose posting date is not after the up-to date, in order: looks for a live interest posting of either type on that date (I4).
   - None: adds a posting of the period's net interest, zero included; credit interest when zero or more, overdraft interest when negative. Marks it manual when the period ended at a cutoff. Adds withholding tax if the account is subject to it.
   - Found, same amount as the net interest read by the found posting's type: leaves it.
   - Found, different: marks it reversed, adds a reversal record if asked, marks the withholding tax of that date reversed, adds a posting of the new amount (zero included, type by sign), and adds new tax only if an old tax was reversed.
4. If anything changed, recalculates running balances (O8 step 1).
5. Recalculates the balance summary.

It makes one net posting per period on every account, whether or not overdraft is allowed or an interest receivable mapping is present. It does not look at live interest postings on dates that are not the posting date of a period it worked out.
The result is in memory until the caller saves.

### O8 Shared: recalculate balances and interest without posting

1. Goes through live transactions in order and sets running balances and overdraft parts. Where a stored transaction, an interest posting included, already had a non-zero overdraft part and it now differs, marks it reversed and adds a copy with the new overdraft part. The copy keeps type, date, amount and manual mark, not the external identifier.
2. If the account has an interest rate, or overdraft with a limit and a rate, works out periods. It starts at the start-of-calculation date or activation, and cuts at the posting frequency and at each cutoff. The cutoffs are the dates of live manual interest postings (one day later when H8 "current period end" is on), plus the chosen date.
   - In a monthly period, the period ends on the last day of the month. Of the cutoffs after the period's start and not after its end, the first in the list as held ends the period on the day before. The next starts the day after that end.
   - The last period may run past the up-to date.
   - Interest is worked out on all live transactions other than interest postings, and carried forward by compounding.
3. Updates interest earned, the date of last calculation, the balance and the interest-posted-till date.

It adds and reverses no interest posting other than by the copy in step 1.

### O9 Work out postings in the scheduled run

As O7, on the data read by O5, with these differences.

- With short history and an interest-posted-till date, calculation starts at that date with the balance held then.
- Where overdraft is allowed and the interest receivable mapping is present, each period is worked out in two parts: overdrawn days and days in credit. Each part is present only when it has transactions in the period. This split does not depend on the kind of account.
- For such an account of the plain savings kind, a posting is looked for by date and by type, a part that earns zero adds nothing, and a found posting whose part now earns zero is only reversed.
- In every other case it is looked for by date alone, either type.
- Accounts without the split have one net period; it is left out when it has no transactions and no carried balance, or when opening and closing balances are both zero.
- Recalculating balances replaces transactions whose overdraft part changed, as in O8 step 1.
- No reversal records are written.

The result is in memory until O6 writes it.

### O10 Post interest in close of business

Started by the savings close-of-business job (delivered switched off, 01:00 daily) for each savings account not closed whose last closed business date is empty or the day before the close-of-business date. Its steps are held in settings; delivered order: accruals, post interest, pay due charges, annual fee, dormancy, deposit maturity.

1. In its own unit of work, locks accounts not yet locked (H11).
2. Loads each account it locked with full history.
3. For each step loads the account again and runs it. The interest step does O7 with business today as up-to date, no chosen date, no reversal records, then saves and writes journal entries. It runs for every kind of account.
4. Sets the last closed business date, saves with a version check and removes the lock, all in one unit of work for a group of accounts.

A failure undoes the group; the accounts are then done one at a time, and the one that fails is skipped and its lock keeps the error.

### O11 Close of business for named accounts on request

As O10 for accounts named in the request, once for each missed business date. An existing lock refuses the request unless it carries an error or the requester may bypass it. Version conflicts are tried up to three times. A failure ends the request.

### O12 Calculate interest on request

On a savings account or, through its parent's number, a group account. Loads the account, does O8 up to business today and saves. Adds no posting; may replace transactions whose overdraft part changed.

**Transactions on savings accounts**

### O20 Deposit

Refuses when the account is not active, is blocked or blocked for credit, or the date is in the future, before activation or otherwise not allowed. Loads the account, adds the deposit with a random reference, marks accruals from that date reversed. If its date is before the last posting period, does O7 up to business today (reversal records if H8 allows them), otherwise O8. Checks balance limits, saves with a version check, writes journal entries.

### O21 Deposit to a group savings account

As O20 for each child account in the request, in one unit of work.

### O22 Withdrawal

As O20 with a withdrawal and its fee. Refused also when blocked for debit or the balance does not allow it.

### O23 Forced withdrawal

As O22, marked as forced and allowed past the balance limit up to a set limit.

### O24 Undo a transaction

Given an account and transaction number. Loads full history whatever the settings. Refuses: not found, part of a transfer, already reversed, account not active, client not active, before the short-history limit. Marks the transaction reversed, with its withdrawal fee, and accruals from its date. Interest postings can be undone this way. If the transaction is a deposit, withdrawal, charge, dividend or interest posting and its date is before the last posting period, does O7 up to business today without a chosen date; otherwise O8. Checks balances and saves.

### O25 Reverse a transaction

As O24 with a reversal record added, on the history the settings allow, with reversal records written for corrected interest.

### O26 Reverse all transactions with one reference

As O25 for every transaction holding the same reference as the named one. The interest work is repeated once for each.

### O27 Modify a deposit or withdrawal

Refuses interest postings, reversed ones, transfers and blocked accounts. Marks the old one reversed, adds a new one with the new date and amount, then O7 if either date is before the last posting period, otherwise O8, and saves.

### O28 Hold an amount

Adds a hold transaction and raises the amount on hold. Does not post interest.

### O29 Release a held amount

Adds a release transaction, links it to the hold and lowers the amount on hold. Does not post interest.

### O30 Share dividend payout

A job that, for each unpaid dividend, does O20 with a dividend transaction on the linked savings account.

**Charges**

### O31 Add a charge

Stores a charge. Adds no transaction.

### O32 Change a charge

Changes amount or due date. Adds no transaction.

### O33 Waive a charge

Reaches the account through the charge, loads transactions as H8 allows, adds a waiver transaction, then O7 if the charge's due date is before the last posting period, otherwise O8, and saves.

### O34 Delete a charge

Removes a charge from an account that still allows it. Adds no transaction.

### O35 Pay a charge

Adds a charge transaction on the given date, then O7 if that date is before the last posting period, otherwise O8, checks the balance and saves.

### O36 Pay due charges job

For each charge due before business today, one unit of work each, does O35 per instalment as of its own due date. Skips on too little balance. Other failures are collected and fail the job at its end; earlier payments stay.

### O37 Pay due charges in close of business

As O36 on the account close of business holds, for active accounts, inside O10's unit of work.

### O38 Apply annual fee on request

As O35 for the annual fee.

### O39 Annual fee job

O38 for every account due. Failures are only logged.

### O40 Annual fee in close of business

As O39 on the account close of business holds.

### O41 Inactivate a charge

Undoes payments beyond what was due, each as O24 does, then marks the charge inactive.

### O42 Withdraw savings to pay a client charge

Locks the savings account, withdraws as O22 and records the client payment, in one unit of work. Undoing the client payment locks the account and undoes the withdrawal.

**Life of an account**

### O43 Submit an application

Creates an account with terms copied from the product and the request. No transactions.

### O44 Modify an application

Changes terms, rates and overdraft included. Refused unless submitted and not yet approved.

### O45 Delete an application

Removes the account with its transactions. Refused unless submitted and not yet approved.

### O46 Approve, undo approval, reject or withdraw an application

Changes status and dates. Adds no transaction.

### O47 Activate

Sets the activation date, adds the opening deposit, pays activation charges, then O7 if the activation date is before the last posting period, otherwise O8, and saves.

### O48 Activate a group savings account

O47 for each child account.

### O49 Open an account with a new client

When a client is activated with a default savings product, creates, approves and activates an account in one go.

### O50 Close

Refuses when an amount is on hold, the account is blocked, it is linked to an active loan, or, if the request asks for it, no live interest posting is dated on the closing date. May withdraw the whole balance (O22, which may do O7). Sets closed and turns off standing instructions.

### O51 Close a group savings account

O50 for each child account.

### O52 Transfer a client to another office

Starting, withdrawing, rejecting and accepting a client transfer each add a transfer transaction, change the status and do O8. Starting is refused where a transaction is dated after the transfer date. They post no interest.

### O53 Block, unblock

Of the account, of credits or of debits. Changes the sub-status only.

### O54 Dormancy job and close-of-business step

Sets inactive, then dormant. For escheat adds an escheat transaction of the whole balance and closes the account.

### O55 Change withholding tax

Turns withholding on or off for the account. Existing postings and tax are not touched.

### O56 Assign or remove a savings officer

Changes the officer record only, and saves the account.

### O57 Post accruals

Job, or close-of-business step. Adds accrual transactions and moves the accrued-till date. Leaves out plain savings accounts with overdraft allowed and no interest receivable mapping. Touches no interest posting.

**Transfers from elsewhere**

### O58 Transfer between accounts

Savings to savings: locks both accounts in ascending number, loads both with full history, does O22 on one and O20 on the other, in one unit of work. Savings to loan and loan to savings load the savings account without the lock.

### O59 Transfer started by other work

Used by loan charges, loan disbursement and its reversal, guarantors, standing instructions, deposit closures and interest pay-out. Does O20 or O22 on each savings end in the caller's unit of work. Where both ends are savings it first locks both in ascending number; an account the caller already holds is used as it is, otherwise it is loaded after the lock.

### O60 Undo or reverse a transfer

Does O24 on each savings end with transfers allowed.

### O61 Refund by transfer

As O59, from an overpaid loan to savings.

### O62 Standing instructions job

Claims an instruction for the date by a conditional change, then does O59.

### O63 Interoperation transfer

Prepare adds a hold; commit releases it and does O22 or O20; release only releases.

### O64 Guarantor holds

Raises or lowers the amount on hold on the guarantor's savings account. Adds no savings transaction.

### O65 Collection sheet savings deposits

Does O20 or O74 for each savings line.

### O66 File imports

Reads each row of an uploaded file and sends the ordinary command for it: open, approve, activate, deposit, withdraw, close, for savings, fixed and recurring deposits. A row that fails is marked; other rows stay.

**Settings and running**

### O67 Change a setting

Changes a value of H8 for all later work. A setting marked as locked once a product exists is then refused; the four settings on interest periods and backdating in H8 are delivered without that mark. Existing postings are not touched.

### O68 Change a product or its mapping

Changes product terms, accounting rule, tax group and ledger mapping, the interest receivable one included. Existing accounts keep their copied interest terms, but the accounting rule and mapping are read from the product by O5 at each run. Existing postings are not touched.

### O69 Move the business date

By request to any date, or by a job one day at a time. The close-of-business date follows one day behind when that is set. Refused when the feature is off. Starts no posting.

### O70 Run a requested change

1. Checks permission, and refuses while a job forbids changes.
2. Stores a command record (H12) in its own unit of work with the request's key, or a generated one.
3. A key already done returns the stored answer and does not run again; one in progress is refused; one that failed returns the failure.
4. Runs the operation and stores the result in one unit of work. If a second person must approve, everything the operation did is undone and the request waits; approval runs it anew from the stored text.
5. On a concurrency conflict tries again, three times in all with a growing pause. Inside a batch request the whole batch is one unit of work and is tried again as a whole.

### O71 Start a job

In its own unit of work, locks the job record, declines if it is marked running or, on a schedule, if the next run time is still to come or the scheduler is suspended (then marks it missed). Otherwise marks it running. After the job, clears the mark and stores the history, on failure too.

### O72 Start up

Schedules the jobs again and clears their running marks, by default lifts the scheduler's suspension, and clears the missed marks. Finds runs that a stopped process left unfinished and restarts them; O5 runs from its beginning. Missed runs are replayed only if that is switched on (delivered off).

**Deposits**

### O73 Post interest on a fixed or recurring deposit

On request. Loads the deposit, does O7 up to business today (a recurring one not past maturity), no chosen date, no reversal records, saves and writes journal entries.

### O74 Deposit, withdraw, undo or adjust on a fixed or recurring deposit

As O20, O22, O24 and O27 on the deposit. Undo and adjust are refused for transfers.

### O75 Activate a fixed or recurring deposit

Adds the opening deposit or a transfer from the linked savings account, pays activation charges, does O7 if activation is before the last posting period, otherwise O8, and works out maturity.

### O76 Pay or waive a charge on a deposit

As O35 and O33. Paying is refused on a holiday or non-working day where that is set.

### O77 Mature deposits

Job (one unit of work per account, failures collected) and close-of-business step. For an active deposit whose maturity date has come: works out its periods with dates not later than maturity; looks for a live posting on each date; adds, or reverses and replaces, credit interest; sets matured. Where instructed, closes it and reinvests or transfers the money.

### O78 Close a deposit at or after maturity

Posts maturity interest as O77, then withdraws, transfers (O59) or reinvests, and closes.

### O79 Close a deposit early

Works out interest at the early-closure rate and adds one posting on the closing date for the difference from interest already posted, when not zero. Earlier postings stay. Then as O78. Refused for a recurring deposit with no maturity date.

### O80 Transfer deposit interest to savings

Job that moves posted interest from deposits to their linked savings account through O59.

### O81 Change the recurring deposit amount

Changes the instalment amount and maturity amounts. Posts nothing.

**Upgrade and test**

### O82 Upgrade the database

The database changes delivered with a new version add columns and fill in the forced-withdrawal mark. None found changes, removes or merges interest postings.

### O83 Set an account status directly

Offered only in the test profile. Changes the status and nothing else.

## Identification

### I1 The savings account of a command

By its number, or by an external identifier turned into the number first. None: refused as not found. Never several.

### I2 The transactions of an account

By account number: all of them (ordered by date, then creation, then number), or with short history those on or after the interest-posted-till date less the relaxing days, and all when that date is empty. None or many; all are taken. If none are found under short history, the working list is left as it was.

### I3 A transaction named in a command

By transaction number and account number. None (refused) or one.

### I4 An interest posting to compare with a period (O7)

By account and posting date, live, not a reversal record, either type. Can match none, one or several. Takes the first in the order held.

### I5 An interest posting to compare with a period (O9)

- Split plain savings accounts: by posting date and type, live. None, one or several; takes the first.
- Others: by posting date, live, either type. None, one or several; takes the first.

Order: date, creation time, number.

### I6 The withholding tax of a posting

By date among the account's live tax transactions. None, one or several; takes the first.

### I7 The manual cutoffs

All live interest postings of either type with the manual mark; reversal records are left out, except in the account-by-account way with short history, where only the reversed mark and manual mark are looked at. None or many; all are used, a repeated date included.

### I8 The accounts of the scheduled run

By number higher than the last taken, active status and the conditions in O5 step 2. None or many; all in the page.

### I9 The account row the scheduled run writes

By number and version. None (left out) or one.

### I10 The transactions the scheduled run writes

Changes by transaction number: one. Inserted ones read back by random reference: one each.

### I11 Transactions reversed together (O26)

By reference, over all accounts. One or several; takes all. Where the named transaction has no reference, how the lookup treats the empty value was not established.

### I12 The interest receivable mapping

By product and purpose. None or one is expected; the read does not filter by payment type or charge. If there were several, how the reader would treat repeated rows was not followed.

### I13 The posting that takes the external identifier (O1)

Among new manual interest postings: the one on the chosen date, else the last. None: the identifier is dropped.

### I14 The live interest posting required at closing (O50)

By account and closing date, live. None (refused) or at least one.

### I15 The job, the close-of-business lock, the command record

Job by its key: one. Lock by account number: none or one. Command by action, target and key: none or one.

### I16 Tax details and journal entries of a reversed posting

Journal entries by transaction, not reversed and not manual: none or several; takes all.

### I17 A deposit's posting at maturity (O77)

By date, live, first match.

## Together

### T1 All commands that change one savings account

O1 to O4, O12, O20 to O29, O31 to O35, O38, O41, O44 to O56, O58 to O65, O73 to O76, O78, O79 and O81 can be in progress at once on one account. With the delivered settings they read the account without a lock. What keeps their results apart is the account's version: the one that saves second finds a changed version and fails, all its work is undone, and O70 runs it again from a fresh read. After three tries it is refused.

### T2 The same commands with short history

O1 to O4, O12, O20 to O23, O25, O26, O28 and O29 follow the short-history setting: the account row is locked as it is loaded, so a second one waits and then reads what the first left. O33 follows the setting for the transactions it loads, but reaches the account through the charge, without the row lock. The others, such as O24, O27, O35, O47, O50 and O53 to O56, load with full history and without that lock, and rely on the version, as T1.

### T3 Scheduled run with any command of T1

Can overlap. O5 reads accounts before O6 writes them, without a lock and outside O6's unit of work. O6 writes only if the version is the one it read. If the command saved first, O6 leaves the account out and says so in the log. If O6 wrote first, the command's save fails on the version and is tried again. If the command holds a lock, O6 waits for it.

### T4 Scheduled run with itself, one job

Its workers have different accounts. A second start is declined while the job is marked running (O71). By hand and by schedule go through the same claim.

### T5 Scheduled run after a stop

O72 clears the running mark and starts the unfinished run again. If the first process were still working, the version check of T3 is what remains between the two.

### T6 Scheduled run tried again within a part

A database concurrency failure can make the part run again. The second try uses the accounts read before, already changed in memory by the first, and adds them again to its list of results. Failures met while working out or writing are first wrapped as a job failure, which is not in the list of failures tried again; a concurrency failure raised outside that, such as at the end of the unit of work, is.

### T7 Scheduled run with close of business

Can overlap. The scheduled run does not look at close-of-business locks. The version keeps them apart: the scheduled run leaves the account out; close of business fails its group and does the accounts one at a time.

### T8 Close of business with itself

The lock per account keeps two runs apart. An account whose lock was not taken by this run is left out. O11 is refused on a locked account, with the exceptions in its entry.

### T9 Close of business with commands

Commands on savings do not look at the close-of-business lock. The version keeps them apart as in T1 and T7.

### T10 Manual posting twice (O1 to O4)

Two requests with the same key: the second gets the stored answer or is refused while the first runs. With different keys, or none, both run and T1 or T2 applies; the later one reads the first one's postings and compares amounts.

### T11 Transfers between savings accounts

O58, the savings-to-savings form of O59 and O42 lock the accounts in ascending number before loading, and fail if the version they had read is no longer current. A second one waits. A command under T1 does not take that lock when it reads; its save waits for it and then fails on the version.

### T12 Operations that reach a savings account through another record

Loan, guarantor, share, client-charge, standing-instruction and deposit work (O30, O42, O59 to O65, O77 to O80) changes the savings account in its own unit of work. The version of the savings account applies to each. Jobs among them that meet a conflict report or log it; whether each tries again was not followed for all.

### T13 Maturity work with the scheduled run

The scheduled run leaves out deposits whose maturity date has come, which are the ones O77 takes. A deposit close-of-business run (O10) posts interest on it in an earlier step of the same unit of work as its maturity step. O77 and O78 on one deposit are kept apart by the version.

### T14 Settings, product, mapping and business date with any posting

O67, O68 and O69 can run while postings are worked out. Nothing keeps them apart. An operation uses the values read at its own steps: O5 reads the mapping with each page, the short-history setting once at the start, and the business date and other settings as each account or page is done. Whether settings come from a cache for a time was not followed.

### T15 Undoing a posting while it is being posted

O24 to O26 on an interest posting and O1 to O11 on the same account are kept apart as in T1, T2 and T3.

### T16 Charge payments and accruals as jobs

O36 takes each charge in its own unit of work, O57 each account. Both rely on the version against everything else on the account.

### T17 Holds and releases with a posting

O28, O29 and O63 save their transaction and change the amount on hold on the account in one unit of work, so the version is raised and T1 to T3 apply. O64 changes the amount on hold only. Whether every other operation that adds a transaction also changes the account row was not established for each.

## Relied on

### R1 Account version check in the object store layer

- Source: the version field on the account (`SavingsAccount.java` 140-141); the object layer is EclipseLink. Its documentation is not in the project.
- Configurations: the same for PostgreSQL, MySQL and MariaDB.
- Promise as the code uses it: saving a changed account whose stored version is no longer the one loaded fails and undoes the unit of work. Applied to every saving step of the operations in T1, O10 and O57.
- Not covered: transactions have no version. An account whose own row did not change is not checked. The version is read when the account is loaded, not when its transactions are, and with full history the transactions are read later, at first use.

### R2 Version condition in the scheduled run's own statement

- Source: `SavingsSchedularInterestPoster.java`, the summary statement and its count check (339-454).
- Configurations: all three databases. It uses the number of rows each statement of a batch reports; the drivers' documentation of that number is not in the project.
- Promise: a row is changed only if number and version match, once at most. Applied to O6 step 4; steps 5 to 7 follow for accounts whose count was not 0.
- Not covered: transactions are inserted and rewritten without a condition of their own. Any count other than 0, unknown counts included, is taken as success.

### R3 Row locks

- Source: `SavingsAccountRepository.java` 43-53, `SavingsAccountRepositoryWrapper.java` 72-118, `SavingsAccountTransactionRepository.java` 44-55.
- Configurations: taken when short history is on, and in O42 and O58/O59 whatever the setting. The comment at the wrapper says that on MySQL and MariaDB with repeatable read a plain read after waiting may show old data where PostgreSQL fails, and that the default is read committed.
- Promise: a second locking reader or a writer of the row waits until the first ends. Applied to loading in T2 and T11.
- Not covered: plain reads, which do not wait: O5, O10, O24, O27 and all commands with the delivered settings.

### R4 Isolation between units of work

- Source: `application.properties` 540 (default read committed, changeable by an environment setting), applied to each tenant's connections; the scheduled part asks for read uncommitted on its own transaction manager (`SavingsSchedularInterestPoster.java`; `JdbcTransactionConfig.java`). `ExtendedJpaTransactionManager.java` 60-85 refuses other levels on the main one.
- Configurations: PostgreSQL, MySQL, MariaDB. The project does not state how they differ at read uncommitted.
- Promise: one unit of work is kept whole or not at all, and at read committed others see it only after it ends. Applied to every "one unit of work" above.
- Not covered: the same query twice in one unit of work can give different results at read committed. The scheduled run's page reading is outside O6's unit of work; under which level it runs was not established.

### R5 Uniqueness in the database

- Source: `0001_initial_schema.xml` 3838-3880, `0016_changed_unique_constraint_of_ref_no.xml`, `2005_add_external_id_to_savings_transaction.xml`, `2007_add_savings_account_locks.xml`.
- Promise: transaction numbers are distinct; external identifiers are distinct when present; one close-of-business lock per account.
- Not covered: account, date and type together. The reference number is no longer unique.

### R6 The single claim of a job

- Source: `SchedulerVetoer.java`, `SchedulerWritePlatformServiceJpaRepositoryImpl.java`, `JobRegisterServiceImpl.java` (scheduler told not to overlap runs), `ScheduledJobDetailRepository.java`.
- Configurations: jobs run on nodes set as batch manager; the job row is shared by all nodes of a tenant.
- Promise: one run of a job at a time. Applied to O5, O10, O36, O39, O54, O57, O77, O80.
- Not covered: marks cleared at start-up (O72); the restart of an unfinished run, which goes straight to the job runner; manual commands and O11.

### R7 The job runner

- Source: Spring Batch and Quartz as configured in `PostInterestForSavingConfig.java` and the savings close-of-business configuration; `application.properties` 150-156. Their documentation is not in the project.
- Promise used: steps run in order, a group in one unit of work, failing items singly, results recorded so that unfinished runs can be found. Applied to O5, O10, O72.
- Not covered: O5 has no record of which accounts it finished. A restart goes through all again.

### R8 Trying again after a conflict

- Source: `application.properties` 596-625 and the settings `executeCommand`, `postInterest`, `inlineCob`, job claim; library resilience4j, whose documentation is not in the project.
- Configurations: counts, pauses and the list of failures can be changed by environment settings. Delivered: three tries.
- Promise: the listed failures are run again as a whole. Applied to O70, O11, O6, O71.
- Not covered: failures not listed; accounts left out in O6 step 4, for which the next scheduled run is what the log refers to; work started inside a batch request is tried again only with the batch.

### R9 Repeat keys of commands

- Source: `SynchronousCommandProcessingService.java`, `CommandSourceService.java`, and the unique key on the command record.
- Promise: the same action, target and key runs to success once. Applied to O70 step 3.
- Not covered: callers that send no key; jobs and close of business.

### R10 Close-of-business locks

- Source: `2007_add_savings_account_locks.xml`; `ApplySavingsLockTasklet`, `InlineCommonLockableCOBExecutorService`.
- Promise: one close-of-business run holds an account at a time.
- Not covered: the scheduled job, manual posting and every other command, which do not read it. Locks left by a stopped run stay.

### R11 Clock and business date

- Source: business-date setting and records; `BusinessDateWritePlatformServiceImpl.java`; the tenant's time zone.
- Promise: gives "today". Applied to every up-to date, to the future-date refusal in O1 and to the selection in O5.
- Not covered: that it only moves forward; a request can set any date. The date is read again at separate steps.

### R12 Random references

- Source: the Java runtime's random identifiers, used in `SavingsSchedularInterestPoster.java`. No text on them in the project.
- Promise used: two references are never the same. Applied to reading back inserted postings (O6 step 7).
- Not covered: nothing in the store refuses an equal one.

### R13 The caller's choice of cutoff

- Source: `validatePostInterest` and the checks in `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java` 637-688.
- Promise: none beyond the checks in O1. The caller decides the date.
- Not covered: whether the date was used before; the checks do not ask.

### R14 Setting "current period end" kept as it was once interest is posted

- Source: the text at `GlobalConfigurationApiResource.java` 60-61 and the setting's own description in `0002_initial_data.xml`, which ask for it to be set before any interest is posted. The same is said of the first month of the financial year.
- Promise: a request to operators.
- Not covered: O67 has a refusal for settings locked once a product exists, but both are delivered without that lock, so a request can change them. Postings already held are not dated anew when the setting changes.

### R15 No writers other than the program

- Source: none found.
- What the code does: nothing outside the program is checked. Within it, the only statements found that write savings transactions without the object layer are those of O6 and one database upgrade.
- Not covered: direct changes to the database, and extension modules added by an installer.

### R16 Order of transactions as held

- Source: ordering on the account's list and in the queries (date, creation time, number).
- Promise: the "first" match of I4, I5 and I6 and the order in which cutoffs are listed.
- Not covered: the stored order applies when the list is read; transactions made in the same operation stand after the stored ones. The cutoff list is not sorted, and a chosen date is added at its end.

## Where read

Paths are from the project folder. `S/` is `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/`, `P/` is `fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/`, `C/` is `fineract-core/src/main/java/org/apache/fineract/portfolio/savings/`, `D/` is `fineract-provider/src/main/resources/db/changelog/tenant/parts/`, `W` is `P/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java`. Where only a file is named, its relevant methods were read and no lines were kept.

- H1, H5: `S/domain/SavingsAccountTransaction.java` 55-640; `C/data/SavingsAccountTransactionData.java` 60-761; `D/0001_initial_schema.xml` 3838-3880; `D/0005…`, `0016…`, `0118…`, `0128…`, `0256…`, `0288…`; `2005_add_external_id_to_savings_transaction.xml`.
- H2, H3: `S/domain/SavingsAccount.java` 135-346, 970-982; `S/domain/SavingsAccountSummary.java` 40-286; `C/data/SavingsAccountSummaryData.java` 40-285; `S/service/SavingsSchedularInterestPoster.java` 371-372.
- H4: `C/domain/interest/PostingPeriod.java` 40-612; `C/domain/interest/CompoundInterestHelper.java` 38-86.
- H6, I12: `C/data/SavingsAccountData.java` 296, 985-996; `SavingsProductToGLAccountMappingHelper.java` 205-275; `ProductToGLAccountMappingWritePlatformServiceImpl.java` 329-330; `P/service/SavingAccountMapperForInterestPosting.java` 60-491.
- H7, I16: `S/service/SavingsSchedularInterestPoster.java` 120-338.
- H8, O67, R14: `ConfigurationDomainServiceJpa.java` 180-194, 367-389, 446-450; `D/0002_initial_data.xml` 132-153, 364-391; `GlobalConfigurationPropertyUpdateService.java` 38-100; `GlobalConfigurationApiResource.java` 60-61.
- H9, O69, R11: `BusinessDateWritePlatformServiceImpl.java` 40-130.
- H10, O71, O72, R6, T4, T5: `SchedulerVetoer.java`, `SchedulerWritePlatformServiceJpaRepositoryImpl.java`, `SchedulerJobListener.java`, `JobStarter.java`, `JobRegisterServiceImpl.java`, `JobSchedulerServiceImpl.java`, `StuckJobListener.java`, `StuckJobExecutorServiceImpl.java`, `JobExecutionRepository.java` 51-72; `D/0002_initial_data.xml` 631-650; `application.properties` 111.
- H11, O10, O11, R10, T7 to T9: `PostInterestForSavingsBusinessStep.java`, `ApplyCommonLockTasklet.java`, `ApplySavingsLockTasklet.java`, `SavingsItemReader.java`, `AbstractCOBItemWriter.java`, `COBBusinessStepServiceImpl.java`, `InlineCommonLockableCOBExecutorService.java`, `CustomSavingsAccountLockRepositoryImpl.java` 36-58; changelogs `2004…`, `2007…`, `2008…`, `2009…`; `application.properties` 150-156.
- H12, O70, R8, R9, T10: `PortfolioCommandSourceWritePlatformServiceImpl.java`, `SynchronousCommandProcessingService.java`, `CommandSourceService.java`, `BatchApiServiceImpl.java`; `application.properties` 596-625.
- H13, O31 to O41, T16: `W` 570-592, 1341-1897; the pay-due-charges and annual-fee tasklets and business steps.
- H14, O73 to O81, I17, T13: `P/service/DepositAccountTransactionWritePlatformService.java` 60-190; `P/service/FixedDepositAccountWritePlatformService.java` 100-385; `P/service/RecurringDepositAccountWritePlatformService.java` 120-460; `P/domain/DepositAccountDomainServiceJpa.java` 90-590; `P/service/DepositAccountInterestCalculationServiceImpl.java` 131-208; `P/service/DepositAccountClosureWritePlatformService.java` 60-270; `S/domain/FixedDepositAccount.java` 216-236, 441-572; `S/domain/RecurringDepositAccount.java` 275-295, 579-690; the maturity and interest-transfer tasklets.
- H15, O58 to O62, T11, T12: `AccountTransfersWritePlatformServiceImpl.java` 105-690; `StandingInstructionExecutionServiceImpl.java` 36-80; `S/domain/SavingsAccountRepositoryWrapper.java` 72-118.
- O1 to O4, I1, I13, R13: `W` 637-766; `S/data/SavingsAccountTransactionDataValidator.java` 92-108, 372-405; `P/api/SavingsAccountsApiResource.java` 275-312, 515-585; `P/api/SavingsAccountTransactionsApiResource.java` 300-400; the two post-interest command handlers.
- O5, I8, T3: `P/jobs/postinterestforsavings/PostInterestForSavingTasklet.java` 55-214; `PostInterestForSavingConfig.java`; `P/service/SavingsAccountInterestPostingReadServiceImpl.java` 40-71; `P/domain/SavingsAccountAssembler.java` 339-428.
- O6, I9, I10, R2, R12, T6: `S/service/SavingsSchedularInterestPoster.java` 58-507; `W` 768-807; `P/starter/SavingsConfiguration.java` 581-598; `application.properties` 621-625.
- O7, I4, I6: `S/service/SavingsAccountPostInterestServiceImpl.java` 40-189; `S/domain/SavingsAccount.java` 525-549, 658-660.
- O8, I7, R16: `S/service/SavingsAccountInterestCalculationServiceImpl.java` 49-83; `S/domain/SavingsAccountInterestCalculator.java` 49-146; `C/domain/SavingsInterestCalculationUtil.java` 45-191; `S/domain/SavingsAccount.java` 632-650, 681-831.
- O9, I5: `S/service/SavingsAccountInterestPostingServiceImpl.java` 54-699.
- O12: `W` 594-635.
- O20 to O23: `W` 277-568; `P/domain/SavingsAccountDomainServiceJpa.java` 70-255; `S/domain/SavingsAccount.java` 862-950, 1214-1235.
- O24 to O27, I3, I11, T15: `W` 826-1079; `P/domain/SavingsAccountDomainServiceJpa.java` 319-378; `S/domain/SavingsAccount.java` 2178-2259.
- O28, O29, O53, O55, O56: `W` 1905-1999, 2065-2314.
- O30: `ShareAccountSchedularServiceImpl.java` 40-51; `P/domain/SavingsAccountDomainServiceJpa.java` 265-275.
- O42: `ClientChargeSavingsFundingServiceImpl.java` 45-80.
- O43 to O46, O49: `P/service/SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java` 118-690; `S/domain/SavingsAccount.java` 1459-1475; the deposit application service, 157-740.
- O47, O48: `W` 183-275; `S/service/SavingsAccountActivationServiceImpl.java` 35-85.
- O50 to O52, I14: `W` 1129-1339; `S/data/SavingsAccountTransactionDataValidator.java` 174-236; `TransferWritePlatformServiceJpaRepositoryImpl.java` 377-392.
- O54: `W` 2001-2032; the dormancy tasklet and business step.
- O57: `SavingsAccrualWritePlatformServiceImpl.java`.
- O63: `InteropServiceImpl.java` 360-497. O64: `GuarantorDomainServiceImpl.java` 169-204, 269, 333-361, 437-496. O65: `CollectionSheetWritePlatformServiceJpaRepositoryImpl.java` 88, 145, 172-188.
- O66: the savings, fixed and recurring deposit import handlers, from their command calls only.
- O68: `SavingsProductWritePlatformServiceJpaRepositoryImpl.java`, update.
- O82, R5, R15: the changelogs above, and a search of the Java sources for statements that write savings accounts or transactions.
- O83: `InternalSavingsAccountInformationApiResource.java`.
- I2, R3, T2: `P/domain/SavingsAccountAssembler.java` 339-428; `S/domain/SavingsAccountRepository.java` 43-53; `S/domain/SavingsAccountTransactionRepository.java` 44-55.
- I15: the files of H10 to H12.
- R1, T1, T2, T17: `S/domain/SavingsAccount.java` 140-141, 307-309, 1746-1793, 2634-2640; `W`, the loading call of each command; `InteropServiceImpl.java` 360-400.
- R4: `application.properties` 540; `DataSourcePerTenantServiceFactory.java` 96; `TenantDataSourceFactory.java` 61; `ExtendedJpaTransactionManager.java` 60-85; `JdbcTransactionConfig.java` 36-60.
- R7: `PostInterestForSavingConfig.java`; `application.properties` 150-156.
- T14: the files of O5, O7, O67 to O69.

Not followed or not searched:

- The documentation of the databases and their drivers, EclipseLink, Spring, Spring Batch, Quartz and resilience4j. It is not in the project, and the network was not used.
- Whether the object layer keeps a shared cache of accounts and transactions. No setting for it was found, so what it does by default was not established.
- Whether settings and business dates are served from a cache, and for how long.
- In which order the retry and the unit of work wrap each other in O6.
- How `D/0000_upgrade_to_1.6.xml` and `D/0296_add_client_charge_savings_funding.xml` touch savings records, in detail.
- The bodies of the import handlers, and of the loan, guarantor and collection-sheet callers beyond the lines that reach savings.
- The step for step order of checks inside deposits, withdrawals, closures and charges, beyond what is stated.
- Retry of each transfer, standing-instruction and share-dividend job on a conflict.
- Whether every operation that adds a transaction also changes the account row (T17).
- Custom report statements, extra data tables, message consumers and the modules under `custom/`. A name search of the Java there found no interest posting or savings transaction statement.
- Sample-data scripts, the tests, `guard-tests/`, and everything else under `guards/`.
