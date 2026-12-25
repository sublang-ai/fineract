# Account: savings balances, the replay of dated history, and holds

Words used throughout:

- **Whole-history mode** and **pivot mode** are the two ways the application replays an account. One installation-wide setting (H9) picks the mode for some operations; the others always use whole-history mode. As installed, the setting gives whole-history mode.
- **Live row**: a dated row that is neither marked reversed nor itself a reversal record.
- **Saving the account**: writing the account's own record together with its attached rows and charges, on the condition described in R1.

## Held

### H1 Savings account

One record per account.

- Identity: an internal number, an account number and an optional external reference, each unique across accounts.
- Type: ordinary savings, fixed deposit, recurring deposit, current. All types share the same record kind and the same kind of dated rows.
- Status: submitted, approved, active, transfer in progress, transfer on hold, rejected, withdrawn by applicant, closed (also matured and pre-closed for term deposits).
- Sub-status: none, inactive, dormant, escheated, blocked, credits blocked, debits blocked.
- Dates: submitted, approved, activated, closed, start of interest calculation, accrued-until.
- Terms: currency with its number of decimals and rounding multiple; yearly interest rate; overdraft allowed, its limit and its rate; required minimum balance and whether it is enforced; lien allowed and its limit; lock-in period; whether the withdrawal fee applies to transfers; whether tax is withheld.
- A change counter, raised by saves (R1).
- Owner (client and/or group), office, savings officer.
- The totals of H3, the hold totals of H4 and H5 and the charges of H7 sit on or under this record.

### H2 Dated row

One record per event on an account. Its own internal number makes it distinct; it can also carry a unique external reference.

- Kind. Adds to the balance: deposit, interest posting, dividend payout. Takes from the balance: withdrawal, withdrawal fee, annual fee, payment of a charge, overdraft interest, withheld tax. Neither adds nor takes: waived charge, accrual, client-transfer markers (proposed, accepted, withdrawn, rejected), written off, escheat, **hold**, **release**.
- Date, optional time of day, amount (up to six decimals), office, payment details (payment type, receipt number, routing code and others).
- **Reversed** mark: yes or no. A row is not removed when undone; it is marked.
- **Reversal record** mark: yes or no, with the number of the row it reverses. A reversal record repeats the kind, date and amount of the original and is itself not marked reversed.
- Replay results: running balance after the row; overdrawn part of the amount; end date until which the balance stood; number of days; balance multiplied by days.
- Reference number: random; a withdrawal and its fee share one. Not unique; rows of different accounts can carry the same one. Holds carry none.
- For a hold: the reason, the lien mark and the number of the release row once released.
- For fees and waivers: links to the charge paid or waived, with the amount.
- Creation time and submitted-on date.

A **replacement** is an ordinary live row that takes the place of a row marked reversed. It arises from O3, O4, O5 and O30 (same date and amount, other overdrawn part) and from O19 (new date and amount). Nothing on the replacement row itself names the row it replaced.

### H3 Book balance and account totals

Kept on the account record, one set per account: total deposits, withdrawals, interest earned, interest posted, withdrawal fees, annual fees, fee payments, penalty payments, overdraft interest, withheld tax, book balance, date of last interest calculation, and "interest posted until" date. A total of zero is stored as empty by a full refresh. Book balance starts at zero. The totals of waived charges exist only in memory.

### H4 Savings-hold total

One amount on the account record: the sum reserved by hold rows. Empty reads as zero. It is raised and lowered by an amount; no operation recomputes it from the hold and release rows.

### H5 Guarantor-hold total and guarantor-hold records

A second amount on the account record, reserving money that backs somebody's loan, with its own dated records (hold or release, amount, date, reversed or not) linked to the account and the loan guarantee. These records are apart from the dated rows of H2.

### H6 Saved pivot balance and pivot date

- The pivot date is the "interest posted until" date of H3. It is set from the latest live interest row by every summary refresh that finds one, and by O30.
- The pivot balance is not stored as a value of its own. It exists in memory for one operation, starts at zero, and is filled from the running balance stored on an earlier row (O2, O30).

### H7 Charge on an account

A fee or penalty attached to an account: kind (withdrawal, annual, monthly, weekly, activation, no-activity, on a date), amount or percentage, due date, paid, waived and outstanding amounts, active or not, count of free withdrawals used and its reset date. An internal number makes it distinct. An account has at most one annual fee.

### H8 Transfer record

Links the two sides of a transfer: savings row to savings row, savings row to loan entry, or loan entry to savings row. Has an amount, a date and a reversed mark. Several transfers can hang on one shared description, as with a standing instruction.

### H9 Installation-wide settings

| Setting | As installed | Effect |
| --- | --- | --- |
| Allow backdated transactions before interest posting | on | On gives whole-history mode; off gives pivot mode |
| Allow them for a number of days before interest posting | off, 0 | In pivot mode, moves the start of the replayed rows back by that many days |
| Post reversal records when reversing | off | Whether a deposit or withdrawal replay that replaces a row also writes a reversal record |
| Allow forced withdrawal, with a limit | off, 0 | How far below zero a forced withdrawal may go |
| Disallow backdated transactions, with a tolerance in days | off, 0 | Refuses deposits and withdrawals older than the tolerance |
| Post interest at the end of the current period | off | Interest dates |

### H10 Business date

The date the application treats as today, per tenant. It is the date of releases, waivers, scheduled fees and the end date of the last balance span.

### H11 Payment-network transfer code

Not a record of its own. A code from the outside payment network, kept as receipt number in the payment details of a hold, release, withdrawal or deposit row, together with a fixed payment type and routing code.

### H12 Group savings parent

One record over several members' accounts, with a combined deposit figure, a status and a number of child accounts.

### H13 Command record

One record per request that changes something: action, target, content, result, status and an idempotency key (R6).

### H14 Standing instruction

An order to transfer repeatedly between two accounts: amount, dates, status and last run date.

### H15 Ledger entries

Accounting entries derived from the dated rows. They are written after the replay and are not read back by it, except for withheld tax in O30.

## Operations

Unless an entry says otherwise, all steps of an operation belong to one database transaction. A refusal or a failure at any step then leaves everything held as it was before the operation, and success makes all its changes visible together.

### O1 Load an account for whole-history work

- Started by: every operation said to use whole-history mode.
- Given: the account's number.
- Steps: 1. read the account without waiting for or stopping anybody; 2. read its dated rows and charges.
- Order of rows: date, creation time, internal number.
- Ends: loaded; refused when the account does not exist or is outside the user's offices. Nothing is changed.

### O2 Load an account for pivot work

- Started by: the operations that follow the setting, when it gives pivot mode.
- Steps:
  1. Read the account and reserve it until the transaction ends (R2).
  2. Read the pivot date. If empty: read and reserve all rows, reversed ones and reversal records included; pivot balance zero.
  3. If present, with the extra-days setting off: read and reserve the rows dated on or after the pivot date. The pivot balance is not filled and stays zero.
  4. If present, with the extra-days setting on: read and reserve the rows dated on or after the pivot date less the days; set the account's start of interest calculation to that date when there are such rows; look for live rows dated exactly one day before it and take the stored running balance of the one with the highest number as pivot balance. Where that day has no live row, the pivot balance stays zero.
- Ends: loaded and reserved; refused as in O1.

### O3 Full replay from zero and refresh of the totals

- Started by: O6 to O13 and O17, O18, O23, O28, O29 in whole-history mode, and always by O16, O19 to O22, O27, O31 as stated there, O36 to O41, O42 with withdrawal, O48 to O50, O52 to O63, O66. It works on the rows in memory.
- Steps:
  1. Balance starts at zero. Sort rows by date, creation time (rows without one last), internal number.
  2. For each row marked reversed or being a reversal record: empty its running balance, day count, end date and balance-days.
  3. For every other row: add the amount of an adding kind, subtract the amount of a taking kind, leave the balance for the other kinds, holds and releases among them; write the result as the row's running balance.
  4. Work out the overdrawn part: for an adding row on a negative balance, the part that repays it; for a taking row on a negative balance, its whole amount; otherwise, when the result is negative and the row is not a hold, the negative amount.
  5. Where the account calculates no interest and no overdraft interest, or the row is new, or its stored overdrawn part is zero: write the overdrawn part on the row.
  6. Otherwise, when the overdrawn part differs and the row is not an accrual: make a replacement with the same kind, date, time, amount, payment details and reference, its fee links, the new overdrawn part and the same running balance; mark the original reversed (its running balance stays as written in step 3 until the next replay); where asked for, add a reversal record.
  7. Going from the latest live non-interest row back to the earliest: write end date, days and balance-days.
  8. Only for accounts with an interest rate, or with an overdraft allowed, a limit and an overdraft rate: work out interest periods, total interest earned and date of last calculation.
  9. Refresh the totals: every total is recomputed from all live rows. Book balance is deposits (dividends included) plus interest, less withdrawals, withdrawal fees, annual fees, fee payments, penalty payments, overdraft interest and withheld tax. It is computed from the totals, not from the last running balance. The pivot date is set where a live interest row exists.
- The hold totals of H4 and H5 are neither read nor changed. A payment of a charge without a link to its charge counts in the running balance and in neither charge total.
- Ends: changes are in memory; the calling operation saves them.

### O4 Replay from the pivot and refresh of the totals

- Started by: O6 to O9, O17, O18, O23, O28, O29 in pivot mode.
- Steps: as O3 with these differences.
  1. The balance starts at the pivot balance of O2.
  2. Only the rows loaded by O2, plus rows the operation added to that set, are replayed.
  3. Replacements and reversal records are added to that set.
  4. The totals: deposits, withdrawals, interest posted, overdraft interest and withheld tax are recomputed from the loaded live rows only. Book balance is the pivot balance plus deposits and interest, less withdrawals, withheld tax and overdraft interest. The totals of withdrawal fees, annual fees, fee payments and penalty payments are not recomputed and are not part of this sum.
- Before the replay, an added deposit, withdrawal, fee payment or waiver has already moved the totals by its own amount: a withdrawal fee raises both the withdrawal-fee and the fee total, an annual fee both the annual and the fee total, and each lowers the book balance; a dividend payout moves nothing. The refresh in step 4 then writes deposits, withdrawals and book balance again.
- Ends: changes are in memory; the calling operation saves the loaded rows and the account.

### O5 Post or correct interest inside another operation

- Started by: deposits, withdrawals, fee payments, waivers, undo, reversal, change of a transaction, and O29, when the date lies before the last interest posting (or on request).
- Steps: 1. run O3 or O4; 2. if the account yields no interest periods, stop here; 3. otherwise add, reverse or replace interest, overdraft-interest and tax rows; 4. replay again if rows changed; 5. refresh the totals again.
- Ends: as O3 and O4.

### O6 Deposit

- Started by: a person or program through the interface, one row of O12, one part of O13.
- Given: account, date, optional time, amount, payment details, optional external reference, note.
- Mode: follows the setting.
- Steps:
  1. Load (O1 or O2). Refuse when client or group is not active, when the date is too old under the "disallow backdated" setting, or, in pivot mode, before the pivot.
  2. Refuse when the account or its credits are blocked, is not active, or when the date is in the future, before activation or before the client joined the office.
  3. Whole-history mode: mark accrual rows dated on or after the deposit as reversed.
  4. Add the live deposit row with a random reference. Clear an inactive or dormant sub-status.
  5. Replay and refresh (O3, O4 or O5).
  6. Write the new row; in pivot mode write the loaded rows; save the account.
  7. Write ledger entries and point transfer records from replaced rows to replacements; tell listeners.
  8. Write the external reference; for a member of a group savings, raise the parent's combined figure by the amount.
- Ends: done; refused with nothing changed; at step 6 refused because the account changed meanwhile, with nothing changed (R1, R5).

### O7 Group deposit

- Started by: a request naming a group savings and a list of member accounts with amounts.
- Steps: runs O6 for each listed account in turn, in one transaction.
- Ends: all done, or none.

### O8 Withdrawal

- Started by: a person or program, one row of O12, one part of O13.
- Mode: follows the setting.
- Steps:
  1. Store payment details. Load (O1 or O2). Refusals of O6 step 1.
  2. Refuse when the account or its debits are blocked, when transactions are not allowed in its status, or when the date is in the future, before activation, inside the lock-in period or before the client joined the office.
  3. For each active withdrawal fee that applies to the payment type: either use up a free withdrawal, or add a live fee row sharing the withdrawal's reference and mark the charge paid. In pivot mode the fee row goes to the loaded set, except for charges with free withdrawals, where it goes to the whole list.
  4. Whole-history mode: mark accrual rows dated on or after the withdrawal as reversed. Add the live withdrawal row. Clear an inactive or dormant sub-status.
  5. Replay and refresh (O3, O4 or O5).
  6. Read the guarantor-hold records when that total is above zero.
  7. Check the balance: walk the rows again from zero or the pivot balance. Without overdraft, refuse when the balance after any withdrawal, withdrawal fee or other checked row is below the required minimum plus guarantor holds up to that date; with overdraft, check only the final balance against the limit. Refuse when the final balance less the savings-hold total (and the minimum, where enforced) is below zero.
  8. Write the withdrawal row; in pivot mode write the loaded rows; save the account; ledger entries, transfer references, listeners; external reference; lower the group savings parent's figure for a member.
- Ends: as O6.

### O9 Forced withdrawal

- As O8. In step 7, where the setting allows it, a balance down to minus the configured limit is accepted in the minimum-balance check. The savings-hold part of the check is the same as in O8.

### O10 Deposit from a collection sheet

- Started by: a field officer's collection sheet for a group or centre.
- Mode: whole-history. Steps: per listed ordinary savings account, load through the deposit-account path (O1), then O6 steps 2 to 7.
- Ends: as O6, for the sheet as a whole, together with the loan repayments of the same sheet.

### O11 Dividend payout

- Started by: the scheduled job that pays share dividends to a linked savings account.
- Mode: whole-history. Steps: load, then O6 steps 2 to 7 with a dividend row; mark the dividend as paid. One transaction for each dividend.
- Ends: done; failed for this dividend, others continue and the job reports failures.

### O12 Import of deposits and withdrawals from a spreadsheet

- Started by: a user's upload.
- Steps: for each row not yet marked imported, issue O6 or O8 as a separate request; mark the row imported or write the error.
- Ends: each row done or refused by itself. A stop partway leaves earlier rows done.

### O13 Batch of requests

- Started by: a program sending several requests at once.
- Steps: runs each contained request as its own operation in order. When the caller asks for all-or-nothing, they share one transaction, and a refusal undoes them all; otherwise each stands alone.

### O14 Hold an amount

- Started by: a person or program. Given: amount, date, reason, optional lien mark, optional external reference.
- Mode: follows the setting.
- Steps:
  1. Load (O1 or O2). Refuse when client or group is not active.
  2. Read the book balance.
  3. Refuse when the amount is not above zero, the reason is missing, the account is not active, or the date is in the future or before the last transaction. Without the lien mark, refuse when the amount exceeds what can be withdrawn: book balance less required minimum, guarantor-hold total and savings-hold total. With the lien mark, the account must allow liens, and lien and overdraft limits apply instead.
  4. Create a live hold row; raise the savings-hold total by the amount; write the book balance of step 2 as the row's running balance, and the reason.
  5. Refuse a date before the pivot. Write the hold row; in pivot mode write the loaded rows; save the account.
- No replay and no refresh of the totals takes place.
- Ends: done; refused; refused at the save because the account changed meanwhile.

### O15 Release a held amount

- Started by: a person or program. Given: account number and number of the held row.
- Mode: follows the setting.
- Steps:
  1. Read the row by number and account. Refuse when missing.
  2. Empty its reason. Refuse when it already names a release or the account is not active. The kind of the row is not looked at, nor its reversed mark.
  3. Make a release row dated the business date with the row's amount, payment details, references and reversed mark.
  4. Load the account (O1 or O2, which in pivot mode is where it waits). Refuse when client or group is not active.
  5. Write the book balance as the release row's running balance. Lower the savings-hold total by the amount.
  6. Write the release row; write its number on the held row; in pivot mode write the loaded rows, otherwise add the release row to the list; save the account.
- No replay. Ends: as O14.

### O16 Undo a transaction

- Started by: a person or program; O27; O62; O63.
- Mode: whole-history always.
- Steps:
  1. Load (O1). Read the row by number and account; refuse when missing, or when the date is refused by the backdating settings.
  2. Refuse when it belongs to a transfer (unless started by O62 or O63), the account type does not allow it, or the account is not active.
  3. Refuse client-transfer markers and dates before the client joined the office. Mark the row reversed. The operation does not look at whether it was already marked. Where the row is a fee payment or a waiver, undo it on the charge; for a recurring fee refuse unless it is the latest.
  4. For a withdrawal: also mark its fee reversed (I6).
  5. Replay and refresh (O3 or O5) without reversal records.
  6. Check the balance over the rows; without overdraft refuse when it falls below the required minimum plus guarantor holds. The savings-hold total is not part of this check.
  7. Set a closed account with a balance other than zero active again. Save the account; ledger entries and transfer references.
- For a hold or release row, step 3 marks the row; the savings-hold total and the link between hold and release stay as they are.
- Ends: done; refused; refused at the save.

### O17 Reverse a transaction

- Started by: a person or program asking for a reversal with a record.
- Mode: follows the setting.
- Steps:
  1. Load (O1 or O2). Read the row by number and account. Refusals of O16 step 2, and when client or group is not active.
  2. Make a reversal record: same kind, date and amount, linked to the original and to its charges. Refuse when the original is already marked reversed or is a client-transfer marker. Mark the original reversed; undo it on the charge where it is a fee or waiver. A withdrawal's fee is not touched.
  3. Replay and refresh (O3, O4 or O5), with reversal records for replaced rows. The new reversal record is not among the rows replayed.
  4. Refuse a date before the pivot. Check the refreshed book balance against the required minimum (without overdraft) and against the savings-hold total.
  5. Set a closed account with a balance other than zero active again. Save the account; write the reversal records and, in pivot mode, the loaded rows; ledger entries.
- For a hold or release row the savings-hold total stays as it is.
- Ends: as O16.

### O18 Reverse all transactions sharing a reference

- As O17, for every row that carries the chosen row's reference, whichever account the row belongs to. Steps 2 for all rows, then steps 3 and 4 once per row, on the account named in the request. A row of another account is marked reversed; that other account's totals are not refreshed.
- Ends: as O17. An already reversed row among them refuses the whole request.

### O19 Change a deposit or withdrawal

- Started by: a person or program. Given: the row, a new date, amount, payment details.
- Mode: whole-history always.
- Steps:
  1. Read the row by number and account. Refuse unless it is a deposit or withdrawal not marked reversed, and not part of a transfer.
  2. Load the account (O1). Refuse when not active.
  3. Mark the row reversed; mark a withdrawal's fee reversed (I6).
  4. Add a new live deposit or withdrawal with the refusals of O6 step 2 or O8 step 2 (blocks are not looked at) and, for a withdrawal, a new fee.
  5. Write the new row. Replay and refresh (O3 or O5).
  6. Check as O16 step 6. Reopen as O16 step 7. Save the account; ledger entries.
- Ends: as O16.

### O20 Pay a charge

- Started by: a person or program. Given: charge, date, amount.
- Mode: whole-history always.
- Steps:
  1. Read the charge by number and account and reach the account through it, without reserving either. Refuse holidays and non-working days unless allowed.
  2. Read from the store the latest row, by date then number, dated on or before the payment date and not marked reversed (reversal records are not left out). Without overdraft, refuse when there is none or its stored running balance less the amount is below zero.
  3. Refuse when the account is closed or not active, the charge is inactive, waived, already paid or an activation charge, the date is before activation or in the future, or the amount exceeds what is outstanding. An annual fee is also refused before its due date or on a date that already has one.
  4. Raise the charge's paid amount; a recurring charge moves to its next due date once fully paid. Add a live fee row linked to the charge.
  5. Replay and refresh (O3 or O5). Check as O16 step 6.
  6. Write the fee row; save the account; ledger entries.
- Ends: as O16.

### O21 Pay charges that are due (scheduled job)

- Started by: the job for due savings charges. It lists unpaid, active, unwaived charges of active accounts due by the business date, in due-date order.
- Steps: for each charge, repeatedly: a new transaction reads the charge, and when it is due before the business date and not fully paid does O20 steps 2 to 6 with the outstanding amount, dated the business date.
- Ends: each instalment stands alone. A shortfall ends the work on that charge. Another error is noted, the next charge follows and the job ends as failed. Paid instalments stay.

### O22 Apply the annual fee

- Started by: the annual-fee job, for each active account with an annual fee due, or a person.
- Steps: while the fee is due before the business date, O20 steps 2 to 6 dated the due date. All instalments of one fee share one transaction.
- Ends: all due years paid, or none for that account. The job logs an error and goes on.

### O23 Waive a charge

- Started by: a person or program. Mode: follows the setting, but the account is reached through the charge and is not itself reserved. In pivot mode its rows are reserved (O2 steps 2 to 4).
- Steps: 1. read the charge and the account; 2. load rows; 3. refuse when the account is closed or not active, or the charge is inactive, a withdrawal fee, waived or paid; 4. mark the charge waived and add a waiver row dated the business date; 5. replay and refresh; 6. check as O16 step 6; 7. in pivot mode write the loaded rows; save the account; ledger entries.
- Ends: as O16.

### O24 Add a charge

- Steps: load (O1); refuse on a closed account, another currency, a bad due date, or a second annual fee; attach the charge; save. No row, balance or total changes.

### O25 Change a charge

- Steps: load the account; read the charge by number and account; change amount or due date; write the charge. No row, balance or total changes.

### O26 Delete a charge

- Steps: load the account; read the charge; refuse on an active, approved or closed account; remove it; save.

### O27 Inactivate a recurring charge

- Started by: a person or program. Mode: whole-history.
- Steps: 1. load; read the charge; refuse when not recurring or currently due; 2. while it is paid ahead: find its live payments, take the one with the highest number and run O16 on it; 3. mark the charge inactive.
- Ends: all steps done, or none. Without payments ahead, only the charge changes.

### O28 Calculate interest on request

- Mode: follows the setting. Steps: load; replay and refresh (O3 or O4) to the business date; in pivot mode write the loaded rows; save the account; ledger entries. For an account without interest this is a replay with a refresh and nothing more.
- Ends: done; refused when client or group is not active; refused at the save.

### O29 Post interest on request

- Given: account, optional "as on" date. Mode: follows the setting.
- Steps: 1. load; refuse an old date, and an "as on" date before activation, before any row or in the future; 2. where the account has an interest rate or an overdraft rate with overdraft allowed: O5, write new rows, save the account, ledger entries. Otherwise nothing is replayed or written; 3. tell listeners.

### O30 Post interest for all accounts (scheduled job)

- Started by: the interest job, with a number of parallel workers and a batch size. Reads active accounts of every type in pages by rising number.
- Steps:
  1. Read one page of accounts with their totals, change counter and rows, in plain reads, for accounts whose pivot date is empty or before the business date. In pivot mode only rows on or after the pivot date, or activation. The next page is read while the current one is being worked on.
  2. The read takes the reversed mark of each row. It does not take the reversal-record mark; every row read counts as "not a reversal record". It does not take the day count either.
  3. In pivot mode with a pivot date: drop rows before the first live interest or overdraft-interest row and take that row's running balance as pivot balance.
  4. For each account with an interest rate or an overdraft rate: replay with the arithmetic of O3 or O4 on copies, ordered by date, submitted-on date and number; replace rows whose overdrawn part differs, whatever the interest rate; add, reverse or replace interest rows; refresh the totals. In whole-history mode the fee and penalty totals are then those of waived charges. In pivot mode the interest part of the book balance is the change against the earlier interest total.
  5. For each account without either rate: nothing is replayed; the totals and rows stay as read.
  6. When any account of the batch failed in step 4, write nothing for the batch.
  7. When no account of the batch has a new row with an amount, write nothing for the batch.
  8. Otherwise write totals, book balance, last-calculation date and pivot date of **every** account in the batch, accounts of step 5 included, each only if its change counter is still the one read, and raise the counter. Where the pivot date is empty, the last-calculation date is written in its place. The hold totals are not written.
  9. For accounts whose counter matched: add the new rows, then write reversed mark, amount, overdrawn part, end date, day count, running balance, balance-days and reversal-record mark of each row read, by its number, with the values held in memory. Accounts whose counter did not match are skipped with a warning until the next run.
  10. Write tax details and ledger entries.
- Ends: steps 8 to 10 are one transaction for each batch, tried up to three times. A failed batch leaves its accounts as before; other batches stand; the job ends as failed.

### O31 Accrue interest (scheduled job or request)

- Reads active accounts with an interest rate above zero whose product uses accrual accounting; overdraft products only where an interest-receivable account is set up.
- Steps: for each: load (O1), work out interest until the date, add accrual rows (which leave the balance alone), set accrued-until, save, ledger entries. No replay and no refresh of the totals.
- Ends: one transaction for all accounts. Errors are collected, and the job ends as failed.

### O32 Submit a savings application

- Started by: a person or program, or a spreadsheet import. Creates an account in status submitted with terms from the product and its charges; no rows; book balance zero.

### O33 Change a savings application

- Started by: a person or program. Load; refuse unless submitted; change terms and charges; save.

### O34 Approve, undo approval, reject or withdraw an application

- Four requests. Each loads the account, refuses a wrong status or date, sets status and dates, and saves. No rows, balances or holds change.

### O35 Delete an application

- Load; refuse unless submitted; delete the account's record with its rows and charges.

### O36 Activate an account

- Started by: a person or program; O37. Mode: whole-history.
- Steps: 1. load; refuse when client or group is not active or the account is not approved; 2. set active, activation date and lock-in; set due dates of recurring charges; 3. where a minimum opening balance is due: O6 steps 2 to 7 with that amount on the activation date (this saves the account); 4. pay activation charges as live fee rows, replay and refresh (O3); 5. check as O16 step 6; 6. save; ledger entries.
- Ends: as O16.

### O37 Activate a group's member accounts

- Runs O36 for each member account of a group savings in one transaction; sets the parent active when the count is reached.

### O38 Create an active account when a client is activated

- Started by: activation of a client with a default savings product. Creates, approves and activates an account in one go, then O36 steps 3 to 6.

### O39 Mark an account inactive (scheduled job)

- Started by: the dormancy job, for active accounts of tracked products without a live deposit or withdrawal for the set number of days.
- Mode: whole-history. Steps: 1. load; 2. set sub-status inactive; 3. for each active no-activity charge add a live fee row dated the business date and mark the charge paid; 4. replay and refresh, always; 5. save; ledger entries. No balance check. The status is not looked at again after the list was read.
- Ends: O39, O40 and O41 for all accounts of one run belong to one step of the job, run in one transaction. A failure ends the run with nothing changed.

### O40 Mark an account dormant (scheduled job)

- As O39, for inactive accounts past their number of days: sets the sub-status and saves. No replay.

### O41 Escheat an account (scheduled job)

- As O39, for dormant accounts past their number of days. Steps: set closed and escheated; where the book balance is above zero add an escheat row with that amount; replay and refresh; save; ledger entries. An escheat row neither adds nor takes, so the book balance stays. The hold totals are not looked at.

### O42 Close an account

- Started by: a person or program; O43. Mode: whole-history.
- Steps: 1. load; refuse when there are holds, the account is blocked or it is linked to an active loan; 2. where asked: refuse unless interest was posted on the closing date; 3. where asked and the book balance is above zero: O8 steps 2 to 8 for the whole book balance without fee; 4. refuse unless active, the closing date is not before the last row or in the future, and the book balance is zero; 5. set closed; save; 6. switch off its standing instructions.
- Ends: as O16.

### O43 Close a group's member accounts

- Runs O42 for each member account; sets the parent closed when the count is reached.

### O44 Block or unblock an account

- Load; refuse a wrong status; set or clear the sub-status and reason; save. No rows, totals or holds change.

### O45 Block or unblock credits or debits

- Four requests, each as O44 with its own sub-status.

### O46 Assign or unassign a savings officer

- Load; change officer and history; save. Nothing the rule speaks of changes, apart from the change counter.

### O47 Switch tax withholding

- Load; change the flag; written when the transaction ends. No rows or totals change.

### O48 Propose a client's transfer to another office

- Started by: a request on the client, for each of its active savings accounts. Mode: whole-history.
- Steps: refuse when rows are dated after the transfer date; add a marker row; set status transfer in progress; replay to the transfer date and refresh (O3); write the marker; save; ledger entries.
- Ends: all accounts of the client together, or none.

### O49 Accept a client's transfer

- As O48 with an accepted marker for the new office; sets status active and, where given, the officer.

### O50 Withdraw a client's transfer

- As O48 with a withdrawn marker; sets status active.

### O51 Reject a client's transfer

- Sets status transfer on hold and saves. No row and no replay.

### O52 Transfer between two savings accounts

- Started by: a person or program. Mode: whole-history.
- Steps: 1. reserve both accounts in the order of their numbers (R2); 2. load both; refuse different currencies; 3. on the source: O8 steps 2 to 8 (fee only where the account says so for transfers); 4. on the target: O6 steps 2 to 7; 5. write the transfer record.
- Ends: both sides, or neither.

### O53 Transfer from savings to a loan

- As O52 without step 1: load the savings account; withdrawal; loan repayment; transfer record.

### O54 Transfer from a loan to savings

- Load both; refund on the loan; deposit on the savings account; transfer record.

### O55 Refund of a loan paid in advance to savings

- As O54, refused when the amount is above what was paid in advance.

### O56 Transfer started by the application itself

- Started by: O57 to O61 and O72. Given: accounts, amount, date, whether to skip the balance check, sometimes an account already read by the caller, sometimes an existing transfer description.
- Mode: whole-history. Steps:
  - Savings to loan: load the source, or take the account given; withdrawal; loan repayment or charge payment; transfer record.
  - Savings to savings: without an existing description, reserve both accounts in number order and load the target, and load the source or take the one given; with one, take both accounts from it without reserving. Then withdrawal, deposit, transfer record.
  - Loan to savings: load the target, or take it from the description; deposit; transfer record.
- When the balance check is skipped, O8 step 7 leaves out the minimum-balance part without overdraft; the savings-hold part stays.
- Ends: within the caller's transaction.

### O57 Run standing instructions (scheduled job)

- For each due instruction: claim it by writing today's date as last run, only if not already written today; then O56 and a history line in the same transaction.
- Ends: done; failed: transfer and claim are undone and the failure is written separately; the next instruction follows.

### O58 Pay a term deposit's interest into savings (scheduled job)

- For each due interest row of a fixed or recurring deposit: O56 from the deposit account to the linked savings account.

### O59 Fund, close or mature a term deposit

- Activating a fixed or recurring deposit can withdraw its amount from a linked savings account; closing, closing early or maturing it can deposit the proceeds into one. The savings side is O56.

### O60 Pay out a loan into savings, or collect from savings for a loan

- Paying out a loan to a savings account deposits there; charges due at disbursement, a down payment and a single loan charge can be withdrawn from the linked savings account. The savings side is O56, in the transaction of the loan operation.

### O61 Collect loan charges from savings (scheduled job)

- For each loan instalment charge due that is set to be paid by transfer: O56 from the linked savings account. A failure is noted and the next follows.

### O62 Undo a transfer

- Started by: a person or program. Steps: read the transfer; refuse when already reversed or when it paid out a loan; O16 on the source savings row, then O16 on the target savings row (or the matching loan correction); mark the transfer reversed.
- Mode: whole-history; neither account is reserved. Ends: both sides, or neither.

### O63 Undo transfers because a loan entry is undone

- Started by: undoing a loan payout or repayment. Steps: for each transfer of that loan or entry not yet reversed: O16 on the savings side; mark the transfer reversed. In the transaction of the loan operation.

### O64 Quote for a payment-network transfer

- Read the account by external reference; for a payer refuse when what can be withdrawn is below amount plus fee; answer the fee. Nothing is changed.

### O65 Prepare a payment-network transfer

- Given: account by external reference, role, transfer code, amount, fee, commission. For a payee nothing is read or changed.
- Steps for a payer: 1. read the account without reserving it; 2. total is amount plus fee less commission, at least zero; refuse when what can be withdrawn is below it; 3. refuse when a hold with this code exists, released or not; 4. add a hold row dated the business date with the book balance as running balance; raise the savings-hold total; save. No replay.
- Ends: held; refused; refused at the save.

### O66 Commit a payment-network transfer

- Steps:
  1. Read the account without reserving it. Refuse when a withdrawal (payer) or deposit (payee) with this code exists.
  2. Payer: find the hold with this code; refuse when missing or when its amount differs from the total; refuse when what can be withdrawn plus the hold is below the total.
  3. Payer, hold not yet released: write a release row without a running balance; write its number on the hold; lower the savings-hold total; add the row; save. A hold already released is accepted and this step left out.
  4. Payer: O8 steps 2 to 8 in whole-history mode with the requested amount and a withdrawal fee. Payee: O6 steps 2 to 7.
- Ends: all steps, or none.

### O67 Release a payment-network transfer

- Steps: read the account; find the hold with this code; refuse when missing or released; write a release row dated the business date with the book balance as running balance; write its number on the hold; lower the savings-hold total by the hold's amount; add the row; save. No replay.

### O68 Assign a guarantor's savings to a loan

- Reached through the guarantee, without reserving the account. Raises the guarantor-hold total; refuses when what can be withdrawn is then below zero; writes a dated guarantor hold. No row, no replay, no change to the savings-hold total.

### O69 Hold guarantors' money when a loan is approved

- For each active guarantee of the loan: 1. while the loan is approved and not paid out, refresh the account's totals from only the rows dated up to the approval date; 2. raise the guarantor-hold total; make the dated record; 3. note a shortfall when what can be withdrawn is below zero; 4. refresh the totals from all rows. Step 4 uses the full calculation of O3 step 9 in both modes. No replay of running balances.
- Ends: refused as a whole on any shortfall; otherwise the account is written when the transaction ends.

### O70 Release a guarantor

- Lowers the guarantor-hold total by what remains and writes a dated release.

### O71 Release or restore guarantor holds as the loan moves

- Started by: repayment, write-off, undone approval or undone repayment of the loan. Lowers or raises the guarantor-hold total and writes, or marks reversed, the dated records. No row or total changes.

### O72 Recover a loan from its guarantors

- Started by: a person. For each active guarantee: O56 savings to loan with the balance check skipped, using the account reached through the guarantee; then the guarantor hold is released.

### O73 Show an account

- Started by: a person or program; also client and loan pages. Reads the stored totals. "Available balance" is computed at that moment: book balance less guarantor-hold total less savings-hold total. The required minimum and the overdraft limit are not part of it. The payment-network view shows the figure used for withdrawals instead, which also takes off the required minimum. Nothing is replayed or changed.

### O74 Show or search transactions

- Reads rows as stored, newest first, reversed rows and reversal records included, with their stored running balance.

### O75 Reports

- Read accounts and rows as stored. Nothing is changed.

### O76 Upgrade the database at start-up

- Started by: starting the application on an older database. Adds columns and settings; fills submitted-on date and creation details of older rows. Amounts, marks, running balances and totals are not changed by the steps found.

### O77 Change an installation-wide setting

- Started by: an administrator. Writes the setting. No account is replayed because of it; the next operation on each account uses the new value.

## Identification

### I1 The account of a request

By internal number, or by external reference first turned into the number. Matches none (refused) or one. O10 also asks for the account type.

### I2 The dated row of a request

By row number together with account number, or by external reference first turned into the number. None (refused) or one. O16 then finds the row again among the loaded rows of the account. The row's kind and marks are only used where the operation says so.

### I3 Rows of a replay

All rows of the account (whole-history), or those dated on or after a start date (pivot). None, one or many; takes all, ordered by date, creation time, number. O30 orders by date, submitted-on date, number.

### I4 The row that gives the pivot balance

- O2 with extra days: live rows dated exactly one day before the start. None: pivot balance zero. Several: the highest number.
- O2 without extra days: no row is looked up.
- O30: among the rows read, the first live interest or overdraft-interest row. None: zero.

### I5 Rows sharing a reference (O18)

By reference number across all accounts. One or many; takes all. For a row without a reference, the lookup is made with an empty reference; what that matches was not established.

### I6 The fee of a withdrawal (O16, O19)

Where the withdrawal has a reference: live withdrawal-fee rows of the same account with that reference. None, one or several; takes those found. Where it has none: the row whose number is one higher on the same account, and only if it is a live withdrawal fee.

### I7 The charge

By charge number and account number: none (refused) or one. Within the account by charge number. The annual-fee and due-charge jobs list charges first and look each up again.

### I8 The latest row before a fee payment (O20 to O22)

By account, dated on or before the payment, not marked reversed; newest date, then highest number; takes the first. Holds, releases, markers and reversal records can be that row. None: refused without overdraft.

### I9 Payments of a recurring charge (O27)

Live fee rows linked to the charge; none, one or many; takes the highest number.

### I10 The row of a payment-network code (O65 to O67)

Among the account's rows, by kind, payment type, routing code and receipt number equal to the code. None, one or several; takes the first in the list. Neither the reversed mark nor the release number is part of the lookup.

### I11 The accounts of the interest job

Active accounts with a number above the last one seen, up to the page size; the limit itself is applied without a stated order, the result is ordered by number. Each is written by number and change counter: matches one or, after another change, none.

### I12 The transfer of an undo (O62)

By transfer number; none (refused) or one. Its two rows and accounts are those it links to. O63 finds transfers by loan or loan entry: none, one or many; takes all not reversed.

### I13 Transfer records of replaced rows

By the numbers of rows replaced in a replay; none, one or many; each found reference is moved to the replacement.

### I14 Member accounts of a group savings

By parent number; all found. O7 takes the account numbers listed in the request.

### I15 Accounts reached by link

Term deposits, loans, guarantees, dividends, standing instructions and transfer descriptions carry a link to one savings account; it is followed without a further check of type, except what each operation refuses.

### I16 Accounts for inactivity steps

By status, sub-status, product setting and days since the latest live deposit or withdrawal, or activation. None or many; takes all, by number afterwards.

## Together

Groups used below:

- **A, follow the setting and load the account by O1 or O2**: O6, O7, O8, O9, O14, O15, O17, O18, O28, O29, and O12 and O13 through them.
- **B, whole-history or no replay, never reserve the account**: O10, O11, O16, O19, O20, O21, O22, O23, O24, O25, O26, O27, O31, O33, O34, O35, O36, O37, O39, O40, O41, O42, O43, O44, O45, O46, O47, O48, O49, O50, O51, O53, O54, O55, O62, O63, O65, O66, O67, and O56 (with O57 to O61) for loans or with an existing transfer description.
- **C, reserve both accounts first**: O52, and O56 savings to savings without an existing description.
- **D, guarantor work**: O68, O69, O70, O71, O72.
- **E, only read**: O64, O73, O74, O75.

"Refused at the save" means: the transaction finds that the account's change counter is no longer the one it read, all its steps are undone, and what follows is in R5.

### T1 Any two of group A on one account, and each with itself, in pivot mode

Not both past loading: the second waits at loading the account until the first ends, then reads what the first left. O15 reads the held row and the account's status before that point and is given no further read of the row by its own steps.

### T2 Any two of group A on one account, and each with itself, in whole-history mode

Both can be in progress. Each reads its own picture of account, rows and holds, and works from it. The one that saves the account first succeeds. The other is refused at the save, or waits at the save for the first to end and is then refused. New rows are written shortly before the account's save, inside the same transaction, and are undone with it.

### T3 Any two of group B on one account, and each with itself

As T2, in both modes. For pairs that both change the account's own record, the later one is refused at the save. O25 writes only the charge and O47 writes at the end of the transaction; whether a save that changes only attached charges or rows raises the account's counter was not established (R1).

### T4 Group A with group B on one account

- Whole-history mode: as T2.
- Pivot mode: B does not wait at loading and reads the last finished state. When A holds the reservation, B's write of the account waits until A ends and is then refused at the save if A changed the account. When B has already written the account, A waits at loading until B ends and reads what B left. When B has read but not written, A proceeds and B is refused at the save. O23 waits for A at loading the rows.

### T5 Group C with group C on a shared account, and each with itself

The later one waits at reserving, before loading, until the earlier ends. Both reserve in the order of account numbers, whichever way the money goes.

### T6 Group C with groups A and B on one account

- With A in pivot mode: the later waits at its reservation.
- With A in whole-history mode, or B: A or B reads without waiting. Its write waits while C holds the reservation and is refused at the save when C changed the account. When A or B wrote first, C waits and then loads what was left.

### T7 Group D with groups A, B and C, and with itself, on one account

D reaches the account through the guarantee and does not reserve it. Both can be in progress; the later save of the account is refused, as in T2 and T4. Two loans guaranteed by the same account meet in the same way.

### T8 The interest job (O30) with every operation of groups A, B, C and D

- Both can be in progress. The job reads a page in plain reads, up to two pages before it writes.
- When the other operation finishes between the job's read and write, the counter differs: the job skips totals and rows of that account in this run.
- When the job writes first, the other operation, if it read before, is refused at the save. In pivot mode, a member of group A that holds the reservation makes the job's write wait, then the counter decides.
- The job writes rows by their number after its counter check, in the same transaction, so between check and row writes the account's record is held by the job.
- An operation that changed rows without raising the counter does not make the job skip the account (R1).

### T9 The interest job with itself

Within one run, pages do not overlap, and each account belongs to one worker's batch. A second run, scheduled or started by a person, is turned away by the scheduler while the first is marked as running (R17). Nothing in the job itself keeps two runs apart; where two are in progress under the conditions R17 names, the counter lets one of the two write an account.

### T10 Group E with everything that writes

Both can be in progress and neither waits. The reader sees the last finished state. O73 reads all its figures in one read; an account page and a transaction list are separate reads, and another operation can finish between them. O64 changes nothing, so its answer describes the moment it read.

### T11 Two releases of the same held row (O15 with itself, O15 with O66 or O67, O66 with O67)

- Pivot mode, O15 with itself: both can have read the row as unreleased before the first ends; the later waits at loading the account and goes on from there. Whether the row is read afresh after the wait was not established.
- Whole-history mode, and any pair with O66 or O67: as T2; both lower the savings-hold total on the account's record, so the later is refused at the save. A repeated attempt reads the release number: O15 and O67 then refuse; O66 goes on without releasing again.

### T12 Hold with withdrawal, hold with hold (O14, O65 with O8, O9, O20 to O22, O52, O53, O56, O66)

Both read the savings-hold total and book balance of their own picture. What keeps them apart is the reservation or the counter, as in T1, T2, T4 and T6. O20 to O22 do not read the savings-hold total.

### T13 Undo, reversal and change of the same row (O16, O17, O18, O19, each pair and each with itself)

As T1 to T4. A repeated attempt of O17 or O18 finds the row marked reversed and refuses; O19 refuses too; O16 marks it again and replays. O19 reads the row before the account. O18 also changes rows of other accounts, whose own counters it does not check or raise.

### T14 Two payments of one charge (O20, O21, O22, O23, O27, each pair and each with itself)

Both can read the charge as unpaid. Each saves the account with it, so the later is refused at the save. A repeated attempt reads the paid amount and refuses what exceeds it.

### T15 Two uses of one payment-network code (O65 with itself, O66 with itself, O65 with O66 or O67)

Both can find no earlier row. Both change the same account's record, so the later is refused at the save; a repeated attempt finds the earlier row and refuses.

### T16 Transfers undone twice, or while either side changes (O62, O63 with themselves and with groups A to D)

O62 and O63 load the two accounts one after the other without reserving. Each side meets others as group B. A second undo finds the transfer marked reversed and refuses, or, when both read it before, the later is refused at the save of the first account.

### T17 Standing instructions (O57 with itself)

The claim is one conditional write; the later run waits for the earlier to end and finds the date written, so it leaves the instruction out for that day. After a failure of the earlier the claim is undone, and the later can take it.

### T18 The inactivity job (O39, O40, O41) with others and itself

The list is read first; an account can change before its turn. The job loads each account then and does not repeat the list's conditions. All its accounts are written in one transaction, so a written account stays held until the run ends: later writers of that account wait, then are refused at the save. When another operation changes an account between the job's load and save, the job's transaction is refused as a whole. A second run of the job is turned away as in T9; the same holds for the jobs of O11, O21, O22, O31, O57, O58 and O61.

### T19 Accrual job (O31) with others and itself

As T3 and T4, with the accounts of one run in one transaction, as T18.

### T20 Operations on different accounts

All can be in progress at once without waiting, except through shared records: a group savings parent (O6 to O8, O37, O43), a transfer record, a charge definition, or O18 marking rows of another account while that account is being replayed. In that last case nothing keeps them apart in whole-history mode; in pivot mode the replay holds the loaded rows until it ends.

### T21 Creating and deleting applications (O32, O35, O38) with the rest

O32 and O38 make an account nobody else can name until they finish. O35 with O33, O34 or O36 on the same account: the later finds the account gone or its counter changed and is refused.

### T22 Change of a setting (O77) with everything

Both can be in progress. An operation reads the mode at loading and other settings as it goes. Two operations on one account can run in different modes; they then meet as A in pivot mode with A in whole-history mode, which is as T4.

### T23 Upgrade at start-up (O76) with everything

On the starting copy, requests are taken after the upgrade. Whether another running copy of the application keeps working on the same database during it was not established.

## Relied on

### R1 The account's change counter

- Source: the version field declared in `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java`; column in `fineract-provider/src/main/resources/db/changelog/tenant/parts/0001_initial_schema.xml`; the interest job's own condition in `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java`. The behavior behind the declaration is EclipseLink's; its documentation is not in the project.
- Configurations: the same for PostgreSQL, MySQL and MariaDB.
- Promises: a write of the account's record succeeds only while the counter equals the one read, and raises it. Applied at every "save the account" step and, spelled out by the application, at O30 step 8.
- Does not cover: dated rows, which have no counter; charges, guarantor-hold records and transfer records. The project states nothing on whether a save that changes only attached rows or charges raises the account's counter. O30 step 9 and O18's rows of other accounts are written without the owning account's counter being checked at that write.

### R2 Row reservations in the database

- Source: lock declarations in `SavingsAccountRepository.java` and `SavingsAccountTransactionRepository.java` under `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/`; ordering in `SavingsAccountRepositoryWrapper.java`. Database documentation: none in the project.
- Configurations: PostgreSQL, MySQL, MariaDB. How long a waiter waits, and whether reading a date range also keeps new rows out of it, is the database's and differs between them; the project sets neither.
- Promises: nobody else can reserve or change a reserved record until the transaction ends. Applied at O2, and at the start of O52 and O56 savings to savings.
- Does not cover: plain reads; whole-history loading; O23's account; group D; O62 and O63.

### R3 One transaction for each operation

- Source: transaction declarations on the operations and in `fineract-core/src/main/java/org/apache/fineract/commands/service/CommandSourceService.java`; connection set-up in `fineract-core/src/main/java/org/apache/fineract/infrastructure/core/service/database/DataSourcePerTenantServiceFactory.java`; `fineract-core/src/main/java/org/apache/fineract/infrastructure/core/persistence/ExtendedJpaTransactionManager.java`; `fineract-provider/src/main/resources/application.properties`.
- Configurations: the "repeatable read" level in the properties belongs to the connection pool of the tenant list; the pool built for each tenant's database does not take it over. Each tenant database therefore works at its own default or at what its connection parameters say. By the vendors' general documentation, not in the project, that is "read committed" for PostgreSQL and "repeatable read" for MySQL and MariaDB. Under the first, two reads in one transaction can see different finished states; under the second, plain reads see one state while reserving reads see the latest.
- Promises: all changes of an operation or none; others do not see unfinished changes in plain reads at these levels.
- Does not cover: O12, O21, O57, O61 and O11 across their parts; O30 (R4); a batch not asked to be all-or-nothing.

### R4 The interest job's transaction

- Source: annotation and comments in `SavingsSchedularInterestPoster.java`; `fineract-provider/src/main/java/org/apache/fineract/infrastructure/core/config/JdbcTransactionConfig.java`; page read in `fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountReadPlatformServiceImpl.java`.
- Configurations: asks for "read uncommitted". By the vendors' general documentation, not in the project, PostgreSQL treats this as "read committed", while MySQL and MariaDB let reads see unfinished changes.
- Promises: the writes of one batch succeed or fail together.
- Does not cover: the page read, which happens before and outside that transaction, on the job's own reading connection.

### R5 Repeating a refused request

- Source: `fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java`; retry settings in `application.properties` (three attempts, one second, doubling); `fineract-doc/src/docs/en/chapters/resilience/saving.adoc`, which describes savings retries only in outline.
- Promises: a request refused because of a concurrent change is carried out again from its start, up to three attempts in all; then the caller gets an error. The job of O30 repeats a batch up to three times with the data read before.
- Does not cover: requests inside an all-or-nothing batch; the jobs of O11, O21, O22, O31, O39 to O41, O57, O58 and O61, which do not go through it unless they issue a request.

### R6 Repeated sending of the same request

- Source: `SynchronousCommandProcessingService.java`, `CommandSourceService.java`; the key is part of the command record.
- Promises: a request sent again with the same idempotency key gets the earlier result instead of being carried out again.
- Does not cover: requests without a key of the caller's, which get a new one; the same business event under two keys; jobs.

### R7 Writing back what changed in memory

- Source: attachment of rows and charges to the account in `SavingsAccount.java`; weaving and session set-up in `fineract-provider/src/main/java/org/apache/fineract/infrastructure/core/config/jpa/JPAConfig.java`. EclipseLink's documentation is not in the project.
- Promises: changed attached rows, new rows and the account are written when the account is saved or the transaction ends. Whole-history operations apply it to all rows; group D applies it to an account it never saves explicitly.
- Does not cover: rows of the pivot set, which are kept apart and written one by one by the operation; writes of O30.

### R8 Reads from the database, not from a shared memory

- Source: `JPAConfig.java`, shared cache off by default.
- Promises: a new transaction reads the account from the database. Within one transaction, a record already read is handed out again.
- Does not cover: whether a reserving read refreshes a record already read in the same transaction; not stated in the project.

### R9 Order of rows

- Source: sort declaration in `SavingsAccount.java`; `fineract-core/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountTransactionDataComparator.java`; creation times from the application's clock; numbers from the database.
- Promises: rows of one date are ordered by creation time, then number. New rows without a creation time come last.
- Does not cover: agreement of the clocks of several application copies; the order of time-of-day values given by users, which is not used; O30 orders by submitted-on date in place of creation time.

### R10 Business date

- Source: the tenant's business-date setting and time zone, read through `DateUtils` in `fineract-core`; `fineract-doc/src/docs/en/chapters/features/`.
- Promises: one date for all operations of a tenant at a time. Applied to "in the future", releases, waivers, scheduled fees and the end of balance spans.
- Does not cover: a change of the date while operations are in progress.

### R11 Settings

- Source: `fineract-provider/src/main/java/org/apache/fineract/infrastructure/configuration/domain/ConfigurationDomainServiceJpa.java`; `fineract-doc/src/docs/en/chapters/features/global-configuration-allowed-values.adoc` and `savings-interest-posting.adoc`.
- Configurations: whole-history mode (as installed) and pivot mode, the latter with or without extra days. The values go through a cache whose kind can be chosen.
- Promises: the current value is handed out. The documents found state no promise about replay results in either mode.
- Does not cover: the moment at which several copies of the application see a change.

### R12 Unique numbers and references

- Source: `0001_initial_schema.xml` and later parts in the same folder. The uniqueness of the shared reference number is dropped in part 0016.
- Promises: one account per number and external reference; one row per number and external reference. Applied to I1 and I2.
- Does not cover: the reference number (random, R16), the payment-network code (I10), and one release per hold.

### R13 Exact amounts

- Source: column definitions in `0001_initial_schema.xml` (nineteen digits, six of them decimals); the currency's decimals and rounding.
- Promises: amounts and balances are stored exactly up to six decimals. Totals and running balances round to the currency's decimals and multiple.
- Does not cover: amounts that carry more decimals than the currency; the hold total is raised by the amount as given, while the hold row is rounded to the currency.

### R14 No other writer of these records

- Source: none found.
- Relied on by O3, O4, O14 to O18 and O73, which take stored rows, totals and hold totals as they stand. A program writing to the database directly, a restored backup or a data load meets none of the refusals. Within the project the only direct writer found besides the normal path is O30; sample-data scripts exist for demonstration.

### R15 Callers that hand over an account already read

- Source: `fineract-provider/src/main/java/org/apache/fineract/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java`.
- Promises: none stated. O56 takes the account given, or the one linked in an existing description, as the current one in the same transaction.
- Does not cover: when the caller read it.

### R16 Random reference numbers

- Source: random identifiers of the Java runtime.
- Promises: two references are practically never the same. Applied to I5, I6 and to finding O30's new rows after adding them.
- Does not cover: rows from before references existed, which carry none. Replacements, reversal records and releases carry the reference of the row they come from.

### R17 The job scheduler

- Source: `fineract-provider/src/main/java/org/apache/fineract/infrastructure/jobs/service/JobRegisterServiceImpl.java` and `SchedularWritePlatformServiceJpaRepositoryImpl.java`; step set-up in the job folders under `fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/jobs/`.
- Also: `SchedulerVetoer.java` and `SchedulerJobListener.java` in the same service folder.
- Promises: before each run, scheduled or started by a person, reserves the job's record, and turns the run away when the job is marked as running; otherwise sets the mark, in a transaction of its own, and clears it when the run ends. A job's step runs in a transaction. Applied to T9, T17 and T18.
- Does not cover: a run whose claim keeps failing after its repeats, which is then let through; the mark is cleared when a job is put on its schedule again, as at a start of the application, whether or not a run is in progress elsewhere; O22 and O31 asked for by request rather than as a job.

### R18 The payment network

- Source: `fineract-provider/src/main/java/org/apache/fineract/interoperation/service/InteropServiceImpl.java`. No statement of the network's promises was found.
- Relied on to send one code for prepare, commit or release of one transfer, with the same amount, fee and commission each time, and to send a commit or release after a prepare. A hold it never commits or releases stays until O15.
