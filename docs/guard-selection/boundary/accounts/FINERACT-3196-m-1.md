# What the code does around replaying a savings account

"Row" below means one dated entry in an account's history.
"Live" means a row that is neither marked reversed nor itself a reversal record.

## Held

### H1 Savings account

One record per account, for ordinary savings, fixed deposits and recurring deposits alike. A deposit type tells them apart.

- Distinct by an internal number. The account number and the outside identifier, where given, are each unique too.
- Belongs to a client, a group, or both, and to a product. It may belong to a group of accounts opened together (H9).
- Status: submitted and waiting, approved, active, office transfer in progress, office transfer on hold, withdrawn by applicant, rejected, closed, and deposit-only end states such as matured.
- Second status: none, inactive, dormant, taken over as unclaimed, blocked, credits blocked, debits blocked.
- Dates: submitted, approved, activated, closed, locked in until.
- Currency: code, number of decimals, and the multiple amounts are rounded to.
- Settings: interest rate (zero or empty means no interest), overdraft allowed, overdraft limit, overdraft interest rate, required minimum balance and whether it is enforced, whether a lien is allowed and its limit, tax withheld on interest, minimum opening balance, whether the withdrawal fee applies to transfers, start date for interest.
- Holds the totals (H3), the savings hold total (H4) and the guarantee hold total (H5).
- A version number that rises when a value of the account record itself is saved changed.

### H2 Row in the account's history

One record per dated entry. Distinct by an internal number given by the database when it is first saved. An outside identifier, where given, is unique. A reference number groups rows made together, such as a withdrawal and its fee. It need not be unique.

- Type and its effect on the balance:
  - adds: deposit, interest posted, dividend paid out;
  - subtracts: withdrawal, withdrawal fee, annual fee, other charge paid, overdraft interest, tax withheld;
  - no effect: charge waived, interest accrued, the four office-transfer markers, written off, taken over as unclaimed, amount held, amount released.
- Date, and optionally a time of day. Also the business date it was submitted and the moment it was created.
- Amount, kept to six decimals.
- Reversed mark, yes or no.
- Reversal record mark, yes or no, with the number of the original row.
- Derived fields: balance after the row, overdraft part of the amount, end date of that balance, number of days it stood, and the balance times those days.
- For a hold: the number of the row that released it, empty while it is outstanding, plus a reason and a lien mark.
- Links to the charges it paid or waived. A row of type "charge paid" counts as a fee or a penalty by its first linked charge. With no link it counts as neither.
- Payment details, tax split and office.
- No version number.

Order used for a replay: date, then moment of creation with missing ones last, then internal number where both rows have one.

### H3 Totals of the account

Kept inside the account record.

- Deposits (dividends included), withdrawals, interest earned, interest posted, withdrawal fees, annual fees, fee charges, penalty charges, overdraft interest, tax withheld.
- Book balance, zero for a new account.
- Date interest was last calculated.
- Date interest was last posted, called "last posting date" below. Empty where none was posted.
- Waived fees and penalties are worked out but not saved.

### H4 Savings hold total

One amount on the account. Empty counts as zero. It rises and falls with each hold and release. It is not worked out again from the rows by any replay.

### H5 Guarantee hold total and guarantee hold records

- One amount on the account for what it guarantees for loans. Empty counts as zero.
- One record per guarantee hold or release: account, amount, kind (hold or release), date, reversed mark. Distinct by an internal number.

### H6 Amount available to withdraw

Not saved. Two calculations exist:

- For checks: book balance, less the enforced minimum balance after taking the overdraft limit off it, less the guarantee hold total, less the savings hold total. A variant leaves the minimum balance out.
- For display: book balance, less the guarantee hold total, less the savings hold total.

### H7 Opening balance of a partial replay

A working value, never saved. It is zero, or the saved balance after one earlier row (O2, O42).

### H8 Charge on an account

One per charge on one account. Distinct by an internal number.

- Kind, such as withdrawal fee, annual fee, monthly fee, due on a date, at activation, or for no activity.
- Amount, paid, waived, outstanding, due date, penalty or fee, active or not, count of free withdrawals used.

### H9 Group of accounts opened together

One parent record per group: number of accounts, status, and a total of deposits less withdrawals made through the group's accounts.

### H10 Transfer between accounts

One details record with the accounts at both ends, and one record per transfer with the savings row or loan entry at each end, the amount, the date and a reversed mark. Distinct by internal numbers.

### H11 Standing instruction

An order to transfer again and again: accounts, amount or rule, status, last run date. One history entry is kept per run.

### H12 Replay settings

System settings read by the operations. They can be changed while the system runs.

- Backdating before the last interest posting allowed, on as shipped. On means every replay is a full one. Off means the operations marked "either kind" replay from a saved balance.
- Number of days before the last posting date still accepted, 0 and off as shipped.
- Separate reversal records when a replay replaces rows, off as shipped.
- Limit for forced withdrawals, 0 and off as shipped.
- Refusal of dates older than a tolerance before the business date.

### H13 Request record

One per request that changes something: action, target, key against duplicates, status and result. Distinct by action, target and key together.

### H14 Scheduled job mark

One per job: running or not, and when it is due next.

## Operations

Unless an entry says otherwise:

- One operation is saved as a whole at its end. A refusal, an error or a stop before that leaves everything held as it was before, apart from the request record (H13).
- "Full" means O1 and O3. "Partial" means O2 and O4. "Either kind" means the first replay setting (H12), read as the operation starts, chooses.
- "Replays" means O3 or O4, whichever goes with how the account was read. "Checks the balance" means O6.
- On an account with interest or overdraft interest, a movement dated before the last posting date also posts interest again. That can reverse and add interest rows. On an account with neither this step is only the replay.

### O1 Read an account for a full replay

- Started by most operations below. Given the account number.
- Reads the account without holding it, then its charges and all its rows.
- Ends with the account in memory, or refused if there is none, or if the person's office may not see it where that is asked.

### O2 Read an account for a partial replay

- Started by the operations marked "either kind" while the first replay setting is off.
- Reads the account and holds it against other holders until the operation ends.
- Then reads the rows the replay will cover, holding them too:
  - No last posting date: all rows. The opening balance is zero.
  - Last posting date, no extra days set: the rows dated on or after that date. The opening balance is left at zero.
  - Last posting date with extra days: the rows dated on or after that date less the extra days. The start date for interest in memory becomes that date if there are such rows. The opening balance is the saved balance after the live row with the highest number dated exactly one day earlier than that, or zero if that day has no live row.
- Ends with account and covered rows in memory, or refused if there is no such account.

### O3 Full replay and refresh of the totals

- Started by the operations below. Given the account and all its rows in memory, new ones included. Changes only what is in memory.
- Starts from zero and takes the rows in the order of H2.
- Reversed rows and reversal records: their saved balance, balance end date, days and balance-times-days are emptied, and they are passed over.
- Every other row: an adding row raises the balance, a subtracting row lowers it, a row without effect leaves it. The balance is written on every one of these rows.
- Works out the overdraft part of each. On an account with neither interest nor overdraft interest it is written onto the row.
- On an account with interest or overdraft interest, a saved row whose non-zero overdraft part changes is marked reversed and replaced by a new row with the same type, date and amount, plus a reversal record where asked. Old and new are remembered as a pair.
- Works backward through the live rows other than interest to write end date, days and balance-times-days.
- Works out interest if the account has any.
- Works out every total again from the live rows. Sets the last posting date from the last live interest or overdraft interest row, or leaves it if there is none.
- The book balance is deposits plus interest posted, less withdrawals, withdrawal fees, annual fees, fee charges, penalties, overdraft interest and tax withheld. It is taken from the totals, not from the last row's balance.
- Touches neither hold total.

### O4 Partial replay and refresh of the totals

- Started by the "either kind" operations. Given the account, the covered rows and the opening balance. Changes only what is in memory.
- Goes over the covered rows as O3 does, starting from the opening balance.
- Then replaces the totals of deposits and withdrawals by those of the covered rows. Replaces interest posted, overdraft interest and tax by those of the covered rows. Sets the last posting date from the last live interest row covered.
- The book balance becomes the opening balance plus those deposits and that interest, less those withdrawals, that tax and that overdraft interest.
- Withdrawal fees, annual fees, fee charges and penalties are not part of this sum. Their own totals stay as they were.
- Touches neither hold total.

### O5 Step change of the totals when a row is added

- Started by adding a row during a partial replay, before O4 runs. Given one row.
- Deposit: raises deposits and book balance. Withdrawal: raises withdrawals, lowers book balance.
- Withdrawal fee: raises withdrawal fees and fee charges, lowers book balance once. Annual fee: raises annual fees and fee charges, lowers book balance once.
- Charge paid: raises fee charges or penalties, lowers book balance. Waiver: raises the unsaved waived totals only.
- Overdraft interest and tax: raise their total, lower book balance.
- Reversal records, dividends, holds, releases and the rest: no change.

### O6 Check the balance over the history

- Started by the operations that say so. Changes nothing.
- Goes over the same rows from the same opening balance, adding and subtracting as the replay does. Takes the guarantee holds of each date into account.
- Refuses if the balance falls under what is required after a checked row. With an overdraft only the end is checked. For withdrawals it also refuses if there is a savings hold total and the end balance less that total is under zero, or under the enforced minimum.
- A forced withdrawal, and a caller's exemption, skip the first check within their limits.
- Reversing (O25, O26) uses a shorter check on the refreshed book balance and the savings hold total.

### O7 Save and pass to accounting

- Started by the operations below after the replay.
- Full: saves the account, and with it every changed or added row. Partial: saves the covered rows, then the account.
- Sends accounting the rows that are new or newly reversed since the operation read the account, except reversal records.
- Points transfers at the replacing row where O3 or O4 replaced one.

### O8 Submit an application

- Started by a person, another program or an import. Given client or group, product, dates, settings and charges.
- Creates the account as submitted, with zero book balance and no rows, then gives it a number.
- Ends created, or refused on a rule or on a number or outside identifier already used.

### O9 Submit applications for a group of accounts

- Started by a person or program. Given the group and one application per member.
- Creates or finds the parent, then does O8 for each member and counts it on the parent.
- Ends with all created, or none.

### O10 Change an application

- Started by a person or program. Given new settings, which may include the interest rate, minimum balance and overdraft.
- Reads the account (O1), changes its settings, saves. No replay.
- Refused unless still submitted.

### O11 Change the applications of a group of accounts

- Started by a person or program. Does O10 for each account of the group, and changes the parent.

### O12 Delete an application

- Started by a person or program. Reads the account, deletes its notes, then the account with any rows and charges.
- Refused unless still submitted.

### O13 Approve an application

- Started by a person or program, also for a whole group of accounts. Sets status approved and the date. No row, no replay. Refused from any other status than submitted.

### O14 Undo an approval

- Started by a person or program, also for a whole group. Sets status back to submitted. No row, no replay.

### O15 Reject an application

- Started by a person or program, also for a whole group. Sets status rejected and the date. No row, no replay.

### O16 Record that the applicant withdrew

- Started by a person or program. Sets status withdrawn and the date. No row, no replay.

### O17 Activate an account

- Started by a person, program or import. Given the date.
- Reads the account (O1). Sets it active.
- If there is a minimum opening balance or an activation charge, adds a deposit covering both on the activation date, as O20 does with a full replay, and saves it.
- Pays each activation charge: marks it paid, adds a charge row, replays in full.
- Checks the balance, saves, passes to accounting.
- Ends active, or refused with nothing kept.

### O18 Activate a group of accounts

- Started by a person or program. Does O17 for each account found by the group, one after another, then sets the parent active when the count is reached. All or none.

### O19 Create an active account with a new client

- Started when a client is activated together with a savings product. Creates, approves and activates an account in one go, with the opening deposit and activation charges as in O17, and saves it.

### O20 Deposit

- Started by a person, program or import. Given account, date, time, amount, payment details, outside identifier.
- Reads the first replay setting. Reads the account, either kind.
- Refuses an inactive client or group, and a date older than allowed.
- Saves payment details. Refuses if the account or its credits are blocked, it is not active, or the date is in the future, before activation, before the client joined the office, or before the partial limit.
- Full: marks accrual rows dated on or after the date as reversed, then adds the deposit row. Partial: adds the row to the covered rows and does O5.
- Clears an inactive or dormant second status.
- Replays. Saves the new row, then O7. No balance check.
- Writes the outside identifier on the row. If the account is in a group (H9), reads the parent total and writes it back raised.
- Ends with the row's number, or refused.

### O21 Deposit to several accounts of a group

- Started by a person or program. Does O20 for each listed account in turn. All or none.

### O22 Withdraw

- Started by a person, program or import. Given the same as O20.
- Reads the setting and the account, either kind. Same refusals as O20, with debits blocked instead of credits, and also a date within the lock-in.
- First, for each active withdrawal fee that applies: takes a free withdrawal and counts it, or marks the fee paid and adds a fee row with the withdrawal's reference number.
  - Full: the fee row joins all rows.
  - Partial: it joins the covered rows with O5, except a fee charged because the free withdrawals are used up. That row joins the full list and not the covered rows, and O5 is not done for it.
- Then marks later accrual rows reversed (full only), adds the withdrawal row, with O5 when partial. Clears an inactive or dormant second status.
- Replays. Checks the balance. Saves the new row, then O7.
- Lowers the parent total of a group.
- Ends with the row's number, or refused, for example for too little money.

### O23 Withdraw by force

- Started by a person or program. As O22, with the balance check allowing the balance to go down to the limit in the settings.

### O24 Undo a row

- Started by a person or program. Given account and row numbers.
- Reads the account (O1), then finds the row in it.
- Refuses: no such row, a date older than allowed, a row belonging to a transfer unless a transfer undo asks, a deposit type that forbids it, an account that is not active, an office-transfer marker, a date before the client joined the office.
- Marks the row reversed. No reversal record is made. Neither a row already reversed nor a reversal record is refused here.
- If it paid or waived a charge, gives the amount back to the charge. For a repeating fee this is refused when a later payment or waiver stands in the way.
- If it is a withdrawal, also marks reversed the live withdrawal fee rows of the account with the same reference number. Without a reference number it takes the row with the next number if that is a live withdrawal fee.
- Neither hold total changes, whatever the row's type.
- Full replay, balance check, reopens a closed account that has a balance again, O7.

### O25 Reverse a row with a reversal record

- Started by a person or program. Given account and row numbers.
- Reads the setting and the account, either kind, then finds the row by its number and the account.
- Refuses as O24, and also a row already reversed. A reversal record is not refused.
- Makes a reversal record: a copy with type, date, amount and links of the original, marked as a reversal record and carrying the original's number. Marks the original reversed. Gives any charge its amount back.
- A withdrawal's fee is not touched.
- Neither hold total changes, whatever the row's type.
- Replays. The reversal record is not among the rows of this replay. In a partial replay, the original is among them only if its date is covered.
- Refuses a date before the partial limit, then does the shorter balance check. Reopens a closed account with a balance.
- Saves the account, then the reversal record and any covered rows, passes to accounting.
- Ends with the number of the reversal record, or refused.

### O26 Reverse all rows with one reference number

- Started as O25 with the "all together" choice. Finds the given row, then every row with its reference number, in any account and in any state.
- Does the marking of O25 for each. Refused if one is already reversed.
- Then replays the named account, checks and reopens once per row. Saves as O25.

### O27 Adjust a deposit or withdrawal

- Started by a person or program. Given the row and a new date, time, amount and payment details.
- Finds the row by number and account, before the account is read. Refuses a missing or reversed row, one that is neither deposit nor withdrawal, and one of a transfer.
- Reads the account (O1). Refuses if not active.
- Marks the old row reversed, and its withdrawal fee as in O24.
- Adds a new deposit, or a new withdrawal with its fee, under a new reference number. Saves that row.
- Full replay, balance check, reopening, O7.
- Ends with the new row's number, or refused with the old row as it was.

### O28 Hold an amount

- Started by a person or program. Given amount, date, reason, lien choice.
- Reads the setting and the account, either kind. Refuses an inactive client or group.
- Refuses: amount not above zero, no reason or one that is too long, account not active, a date before the last row's date, an amount above the available amount (with an overdraft, above both it and the overdraft limit), or for a lien above the lien rules.
- Makes a hold row whose saved balance is the book balance as it stands. Raises the savings hold total.
- Refuses a date older than allowed.
- Saves the row, covered rows if partial, then the account.
- No replay, no refresh of totals, nothing to accounting.

### O29 Release a held amount

- Started by a person or program. Given account and hold row numbers.
- Finds the row by number and account. Refuses if missing, already released, or the account is not active. It does not check that the row is a hold or that it is live.
- Clears the row's reason. Makes a release row with the same amount, reference number and reversed mark as the hold row, dated the business date.
- Then reads the setting and the account, either kind. Refuses an inactive client or group.
- Gives the release row the book balance as it stands. Refuses a date older than allowed. Lowers the savings hold total.
- Saves the release row, writes its number on the hold row, saves the account.
- The hold row is not looked at again after the account has been read.
- No replay, nothing to accounting.

### O30 Add a charge to an account

- Started by a person or program. Reads the account (O1), adds the charge (H8), saves. No row, no replay.

### O31 Change a charge

- Started by a person or program. Changes amount or due date of the charge. No row, no replay.

### O32 Delete a charge

- Started by a person or program. Removes the charge from the account. Refused when the account is approved, active or closed. No row, no replay.

### O33 Waive a charge

- Started by a person or program. Reads the charge and its account without holding it, then the setting, then the rows to cover, either kind.
- Marks the outstanding amount waived, adds a waiver row, dated the business date. Replays, checks the balance, O7.
- The waiver row has no effect on the balance.

### O34 Pay a charge

- Started by a person or program. Given charge, amount and date. Always full.
- Refuses a date on a holiday or a non-working day where those are not allowed.
- Reads the charge, and through it its account. Reads the newest unreversed row up to that date, reversal records not left out, and without an overdraft refuses if that row's saved balance less the amount is under zero, or if there is no such row.
- Refuses: account closed or not active, charge inactive, waived or already paid, date before activation or in the future, activation charge, annual fee before its due date or already paid that day, amount above what is outstanding.
- Marks the charge paid, moves the due date of a repeating one, adds a fee row, full replay, balance check, saves the row, O7.

### O35 Pay a due charge from the scheduled job

- Started by the job that pays due charges. For each due charge pays the whole outstanding amount dated the business date, as O34 does, and repeats while that charge has a next due date in the past.
- Each payment is saved on its own.
- Too little money: skipped, the job goes on. Other errors: remembered, the job goes on and fails at the end. Payments already saved stay.

### O36 Apply the annual fee

- Started by a person or program. Reads the account (O1). While the annual fee's due date is before the business date, pays it as O34 does, dated its due date. Replays in full, checks and saves.

### O37 Apply annual fees from the scheduled job

- Started by schedule or by hand. Reads the list of accounts with a due annual fee and does O36 for each charge. An error on one is logged and the job goes on.

### O38 Make a repeating charge inactive

- Started by a person or program. Reads the account (O1) and the charge.
- Refuses a charge that does not repeat, or that is due.
- While the charge is paid beyond its next due date, undoes its latest payment by O24, which saves each time within the same operation.
- Then marks the charge inactive.

### O39 Calculate interest

- Started by a person or program, on any account. Reads the setting and the account, either kind. Replays to the business date, saves covered rows if partial, saves the account. On an account without interest this is a replay and refresh and nothing else.

### O40 Post interest

- Started by a person or program. Reads the setting and the account, either kind.
- Without interest or overdraft interest: changes nothing.
- Otherwise works out interest, reverses postings that no longer match, adds new ones and tax rows, replays, O7.

### O41 Post interest as on a given date

- As O40, with a date given, which is checked first.

### O42 Post interest from the scheduled job

- Started by schedule or by hand. Reads the first replay setting once for the whole run.
- Reads active accounts of every deposit type in pages, lowest number first. Leaves out accounts with no rows and accounts whose last posting date is today or later. No account or row is held. The following page is read while the present one is worked on.
- With partial replay it reads only rows dated on or after the last posting date, or activation. It takes as opening balance the saved balance of the first live interest or overdraft interest row read, and drops the rows up to that one. If there is none, it drops all rows and the opening balance stays zero.
- What it reads leaves out the reversal record mark, the number of days, and holds. An empty saved balance is read as zero.
- For an account with interest or overdraft interest: replays its own copy of the rows, posts interest and works out the totals. Its totals of fee charges and penalties are taken from waived amounts in a full run.
- For an account with neither: no replay. Rows and totals go on as read.
- A page is split among several workers. For each worker's share:
  1. If no account in the share has a new non-zero row, nothing is written.
  2. Otherwise writes the totals, the book balance and the last posting date of every account in the share, accounts without interest included, where the version number is still the one read. Raises the version. Where the last posting date is empty it writes the date interest was last calculated, if any.
  3. An account whose version has moved on is left out, with a warning.
  4. For the others adds the new rows, then writes every row that was read back by its number: reversed mark, amount, overdraft part, end date, days, saved balance, balance-times-days, and the reversal record mark as "no". No check is made on the row's present state.
  5. Writes tax details and accounting entries.
- Hold totals and the link from hold to release are not written.
- A share is saved as a whole. On an error it is undone and tried again up to three times in all. Then the job fails at its end. Shares already saved stay.

### O43 Add accrued interest from the scheduled job

- Started by schedule or by hand. Takes active accounts with an interest rate above zero and accrual accounting. Adds accrual rows and sets the date accrued till. No replay. Accounts without interest are not taken.

### O44 Close an account

- Started by a person or program. Given the date, and whether to pay out the balance.
- Reads the account (O1). Refuses if there is a savings hold total, if the account is blocked, or if it is linked to an active loan. On request it refuses if no interest was posted that day.
- If asked and the book balance is above zero, withdraws it all as O22 does, without a fee and in full.
- Refuses if the last row is dated after the closing date or the book balance is not zero. Sets status closed. Saves. Disables the account's standing instructions.

### O45 Close a group of accounts

- Started by a person or program. Does O44 for each account of the group, then closes the parent when the count is reached. All or none.

### O46 Block an account

- Started by a person or program. Sets the second status to blocked, with a reason. No row, no replay.

### O47 Unblock an account

- Clears the second status and the reason. No row, no replay.

### O48 Block credits

- Sets the second status to credits blocked. No row, no replay.

### O49 Unblock credits

- Clears that second status. No row, no replay.

### O50 Block debits

- Sets the second status to debits blocked. No row, no replay.

### O51 Unblock debits

- Clears that second status. No row, no replay.

### O52 Assign a savings officer

- Changes the officer and the officer history. No row, no replay.

### O53 Remove the savings officer

- Clears the officer and ends the officer history entry. No row, no replay.

### O54 Change the tax-withholding choice

- Changes that setting on the account. Refused without a tax group. No row, no replay.

### O55 Propose moving an account to another office

- Started when a client's move is proposed, for each active account of the client. Adds a marker row, sets status "transfer in progress", full replay, saves, O7.

### O56 Withdraw the move of an account

- Started when the client's proposed move is withdrawn. Adds a marker row, sets status active, full replay, saves, O7.

### O57 Reject the move of an account

- Started when the client's move is rejected. Sets status "transfer on hold". No row, no replay.

### O58 Accept the move of an account

- Started when the client's move is accepted. Adds a marker row for the new office, sets status active, may change the officer, full replay, saves, O7.

### O59 Mark an account inactive

- Started by the dormancy job for active accounts whose last live deposit or withdrawal, or else activation, is old enough. The list is read before the accounts.
- Reads the account (O1), sets the second status inactive, pays each active no-activity fee with a fee row. Full replay without working out interest, and refresh of the totals. No balance check. Saves, passes to accounting.
- One failure stops the rest of the job, and what the job did is undone.

### O60 Mark an account dormant

- Started by the same job for inactive accounts. Sets the second status dormant. No row, no replay.

### O61 Take over an unclaimed account

- Started by the same job for dormant accounts. Closes the account with the second status "taken over". If the book balance is above zero, adds a take-over row for it.
- Full replay and refresh. The take-over row changes neither the running balance nor the totals, so the book balance stays. Saves, passes to accounting.

### O62 Transfer from savings to savings

- Started by a person or program. Given both accounts, date, amount.
- Holds both accounts, lower number first. Then reads both (O1). Refuses unequal currencies.
- Withdraws from the first as O22 does, with a fee if the account charges it on transfers. Deposits to the second as O20 does. Always full, always saved in that order.
- Saves the transfer record. All or none.

### O63 Transfer from savings to a loan

- Started by a person or program. Reads the savings account (O1) without holding it. Withdraws as O22 does, in full, then records the loan repayment and the transfer. All or none.

### O64 Transfer from a loan to savings

- Started by a person or program. Records a refund on the loan, deposits as O20 does, in full, and saves the transfer. All or none.

### O65 Refund an overpaid part of a loan to savings

- Started by a person or program. As O64, refused if the amount is above what was paid ahead.

### O66 Undo a transfer

- Started by a person or program. Finds the transfer by its number. Refuses if missing, already reversed, not visible to the person, or a loan pay-out.
- Does O24 on the savings row at the paying end, then at the receiving end, saving each. Reverses the loan entry where there is one. Marks the transfer reversed. All or none.

### O67 Undo the transfers of a loan whose pay-out is undone

- Started when a loan's pay-out is undone. For every transfer with that loan at either end does O24 on each savings row and marks the transfer reversed. All or none, with the loan change.

### O68 Carry out a standing instruction

- Started by the standing instruction job, for each instruction due that day.
- Where a partial amount is allowed and the source is savings, reads that account first (O1) and works out from the available amount, less the fee, what can be covered. The same copy of the account is used for the transfer.
- Claims the instruction for the business date. If already claimed, nothing is transferred.
- Transfers savings to savings, savings to loan or loan to savings, as O62, O63 or O64 do. Savings to savings holds both accounts, after the source may already have been read.
- Writes the run history.
- Up to 100 instructions are saved together. If one fails, all of that lot are undone and done again one at a time, and the failing one is skipped and recorded.

### O69 Pay loan charges from savings by the scheduled job

- Started by schedule or by hand. For each due loan charge paid by transfer: withdraws from the linked savings account as O63 does and pays the charge. An error on one is recorded, the job goes on and fails at the end.

### O70 Pay a loan charge from savings

- Started by a person or program from the loan. Withdraws from the linked savings account, in full, and pays the charge. All or none.

### O71 Pay out a loan to savings

- Started when a loan is paid out to the linked account. Deposits as O20 does, in full, records the pay-out and the transfer. Raises the parent total of a group. All or none, with the loan.

### O72 Take the down payment of a loan from savings

- Started at the pay-out of a loan with automatic down payment. Withdraws from the linked account, in full, and records it on the loan. All or none, with the pay-out.

### O73 Take charges due at pay-out from savings

- Started at the pay-out of one loan, or of several from a collection sheet. Withdraws each charge from the linked account, in full. All or none, with the pay-out.

### O74 Recover a loan from guarantors' savings

- Started by a person or program from the loan. For each guarantor with money held, transfers what remains held from savings to the loan as O63 does, with the check after each row exempted. The repayment then releases that guarantor's hold as O88 does. The first one with too little money ends it, and the whole is refused.

### O75 Fund a fixed or recurring deposit from savings

- Started when such a deposit linked to a savings account is activated. Transfers savings to savings as O62 does, then activates the deposit. All or none.

### O76 Pay a closed or matured deposit into savings

- Started at closure, early closure or maturity of a fixed or recurring deposit, by a person or the maturity job. Finds the ordinary account by number and type. Hands the already read account to the transfer, which holds both accounts and then withdraws and deposits in full.

### O77 Transfer deposit interest into savings by the scheduled job

- Started by schedule or by hand. For each posted interest amount due, transfers from the deposit to the linked savings account as O62 does, dated its posting date or the day after by a setting. Too little money and refusals are collected, the job goes on and fails at its end.

### O78 Pay a share dividend into savings

- Started by the dividend job for each unpaid dividend. Reads the savings account (O1), adds a dividend row dated the business date as O20 adds a deposit, full replay, saves, marks the dividend paid. Errors are collected and the job goes on.

### O79 Deposit from a collection sheet

- Started by a person or program with many amounts. For each: finds the account by number and deposit type, deposits as O20 does, always full. A refusal of one is passed over silently and the next is taken, except a missing permission, which stops all.

### O80 Quote a payment for an outside payment network

- Started by the payment network. Finds the account by its outside identifier. For a payment out, refuses if the available amount is under amount plus fee. Changes nothing.

### O81 Prepare a payment out

- Started by the payment network. Given a transfer code and amount.
- Finds the account by its outside identifier, always full, without holding it.
- Refuses if the available amount is under the total, or if there is already a hold row with this code.
- Adds a hold row dated the business date with the book balance as its saved balance. Raises the savings hold total. Saves.
- No replay. For a payment in, does nothing.

### O82 Complete a payment out

- Started by the payment network. Given the same code.
- Refuses if a withdrawal row with this code exists, reversed ones included, if there is no hold row with the code, if the amounts differ, or if available amount plus hold is under the total.
- If the hold is not released: adds and saves a release row, writes its number on the hold, lowers the savings hold total, saves the account.
- Then withdraws as O22 does, with its fee, full replay and balance check. All or none.

### O83 Complete a payment in

- Started by the payment network. Refuses if a deposit row with this code exists, reversed ones included. Deposits as O20 does, in full.

### O84 Release a prepared payment out

- Started by the payment network. Finds the hold row with the code. Refuses if none, or already released.
- Adds a release row with the book balance as its saved balance, writes its number on the hold, lowers the savings hold total, saves. No replay.

### O85 Hold a guarantor's money

- Started when a guarantor is added to a loan already approved. Raises the guarantee hold total, refuses if the available amount falls under zero, adds a guarantee hold record. No row, no replay.

### O86 Release a guarantor's money

- Started when a guarantor is removed. Lowers the guarantee hold total and adds a release record. No row, no replay.

### O87 Hold all guarantors' money when a loan is approved

- For each guarantor with own savings: works out the totals in memory from only the rows dated up to the approval date by the last two steps of O3, raises the guarantee hold total, notes too little money, then works out the totals again from all rows. Row balances are not worked out again.
- Refuses the approval if any had too little. Otherwise saves the hold records and the accounts.

### O88 Release guarantors' money on a loan repayment

- For each guarantor lowers the guarantee hold total by the share freed, or by all that is left when the loan is covered, and adds release records. No row, no replay.

### O89 Release guarantors' money when a loan is written off

- Lowers the guarantee hold total by all that is left and adds release records. No row, no replay.

### O90 Undo guarantee holds when an approval is undone

- Marks all guarantee records of the loan reversed. Each reversed hold lowers the guarantee hold total. No row, no replay.

### O91 Undo guarantee releases when a pay-out, repayment or write-off is undone

- Marks the matching release records reversed. Each raises the guarantee hold total. No row, no replay.

### O92 Import deposits and withdrawals from a sheet

- Started by a person uploading a sheet. Sends one deposit (O20) or withdrawal (O22) request per line. Each is saved on its own. An error is written on its line and the next is taken.

### O93 Import accounts from a sheet

- Started by a person uploading a sheet. Sends O8, O13 and O17 for each line as separate requests. A line can stop with only the first of them done.

### O94 Run several requests in one call

- Started by another program. Either each request is saved on its own, or all in one, undone together if one fails.

### O95 Carry out a request that waited for approval

- Started when a second person approves a stored request. Carries out that operation then, reading everything afresh.

### O96 Try a request again

- Started by the system when a request failed because the account changed meanwhile, or another run with the same key is in progress. Runs the whole operation again from its first read, three runs in all. After that it is refused.
- A repeated request with the key of a finished one is given the earlier result and changes nothing.

### O97 Show an account

- Started by a person or program. Reads the account and shows saved totals and the display amount of H6. Changes nothing.

### O98 Show the rows of an account

- Started by a person or program. Reads saved rows and shows their saved balances, reversed ones included. Changes nothing.

### O99 Tell the client by message

- Started after an activation, deposit or withdrawal, where a message campaign is set for it. Reads the available amount after the refresh and prepares a message. Changes neither account nor rows.

### O100 Change a replay setting

- Started by a person or program. Changes one of H12. Operations that start later read the new value. No account is worked out again.

### O101 Upgrade the stored data at start-up

- Started when the system starts with a newer release. Adds fields to accounts and rows, such as the reversal record mark and outside identifier, and loosens the uniqueness of the reference number. No upgrade step was found that works out balances or totals again.

### O102 Start and mark scheduled jobs

- Started by the scheduler. Reads the job's mark while holding it. Refuses a job marked running, otherwise marks it running and clears the mark at its end. At start-up running marks are cleared when jobs are scheduled again, and jobs that were stopped partway are started again.

## Identification

### I1 Account by number

By its internal number. None or one. None is refused. Used by all operations where a person or program names the account.

### I2 Account by outside identifier

O80 to O84, by a unique identifier. None or one. None is refused.

### I3 Account by number and deposit type

O76 and O79. None or one. None is refused, which O79 passes over.

### I4 Account through another record

Through its charge (O33 to O35), transfer (O66, O67), standing instruction (O68), linked loan (O69 to O74), linked deposit (O75, O77), dividend (O78) or guarantee (O85 to O91). At most one per record. A loan without a linked account is refused where one is needed.

### I5 Accounts of a group

O11, O18, O45, by the parent record. None, one or several. All are taken.

### I6 Accounts for a job

By status, date and number range (O42), by status, last movement date and second status (O59 to O61), by status, rate and accounting kind (O43). None, one or several. All are taken.

### I7 Accounts of a client moving office

O55 to O58, by client. None, one or several. All active or moving ones are taken.

### I8 Row by number and account

O24, O25, O27, O29. None or one. None is refused. O24 then looks for the same number among the account's rows and is refused if it is not there.

### I9 Rows by reference number

O26: every row with that number, in any account and any state. One or several. All are taken. A row without a reference number is looked up with an empty value; the code does not tell what the search then gives.

### I10 Withdrawal fee of a withdrawal

O24, O27. By reference number, limited to the same account and to live withdrawal fee rows. None, one or several. All are taken. Without a reference number, the row with the next number in the account, if it is a live withdrawal fee. None or one.

### I11 Rows of a full replay

By account. All. None is allowed and gives zero.

### I12 Rows of a partial replay

By account and by date on or after the limit of O2. None, one or several. All are taken, reversed ones included.

### I13 Row giving the opening balance

O2 with extra days: live rows of the account dated exactly the day before the covered dates. None, one or several. The highest number is taken. None gives zero.
O42: the first live interest or overdraft interest row in the order read. None gives zero.

### I14 Row checked before paying a charge

O34, O35. Unreversed rows of the account dated up to the payment, reversal records included. None, one or several. The latest date, then the highest number, is taken.

### I15 Row by payment code

O81 to O84. By type, by routing code of the payment and by transfer code, in the account's rows. None, one or several. The first in the account's order is taken. Reversed rows count.

### I16 Charge on an account

By charge number and account. None or one. None is refused.

### I17 Payments of a charge

O38. Live payments of the charge. None, one or several. The highest row number is taken.

### I18 Transfer

O66 by its number, none or one, none is refused. O67 by loan, none, one or several, all are taken.

### I19 Guarantee records

By loan, by guarantor or by loan entry. None, one or several. All are taken.

### I20 Rows written back by the interest job

O42. By row number. One each, whatever the row's present state. New rows are found again by a random reference number, one each.

### I21 Request

By action, target and key. None or one. One means it was done, failed or is in progress.

## Together

How the operations take an account decides the answers.

- Without holding it: O10 to O19, O24, O27, O30 to O32, O34 to O38, O44 to O61, O63 to O67, O69 to O74, O78, O79, O81 to O91. Also O20 to O23, O25, O26, O28, O29, O33, O39 to O41 while the first replay setting is on.
- Holding it: O20 to O23, O25, O26, O28, O29, O39 to O41 while that setting is off. O33 then holds the covered rows, not the account.
- Holding both accounts: O62, O68 between savings accounts, O75 to O77.
- Writing without having held anything: O42.
- O1 to O7 run only inside the others and share their answers.

### T1 Any two that take the account without holding it, and a second run of each

Yes, both can be in progress at once. Each works on the account and rows as it read them.
The one that saves second finds the version number moved on, if the first changed a value on the account record, and if the second itself changes one. Then it is refused as a whole. A request is run again from the start (O96). A job does what its entry says for an error.
This covers O20 with O20, O20 with O22, O20 with O24, O22 with O28, O24 with O27, O34 with O22, O28 with O28, O81 with O22, O85 with O22, O63 with O20 and the like.

### T2 Two of the kind in T1 where one changes no value on the account record

Yes, both can be in progress, and both are saved. This is so for an operation that changes only rows, charges or guarantee records. Examples are O24 on a hold, release, waiver or accrual row that leaves all totals as they were, O31, and O43 apart from its date.
Rows are written by number with no check that they changed since. The later write of the same field stands.

### T3 Two that hold the account, and a second run of each

No. The database lets one hold it. The later one waits at its read of the account, then reads the account as the first left it and goes on, or is refused if the wait is broken off.
This covers O20, O22, O23, O25, O26, O28, O39, O40 and O41 with each other while the first replay setting is off.

### T4 A second release of the same hold

O29 with O29, O29 with O84, O29 with O82, O82 with O82, O84 with O84.
- Account not held: yes, both can be in progress and both can read the hold as outstanding. The second to save is refused by the version number, since both change the savings hold total. On a new run it finds the hold released and is refused.
- Account held (O29 while the setting is off): both can read the hold row before either holds the account. The later one then waits, and goes on with the hold row as it read it. The code has no second look at the hold after the wait.

### T5 One that holds with one that does not

Yes, both can be in progress. The one that does not hold reads without waiting. Its save waits for the holder to end, then the version number is compared as in T1. If it saved first, the holder waits at its read and then sees that result.

### T6 Transfers holding both accounts

O62, O68, O75, O76, O77 with each other and with a second run of themselves on either account: no. The later waits. Crossing transfers wait in the same order, lower number first.
O68 and O76 can have read an account before they hold it. The version number is compared at the save, as in T1.
With the operations of T1: as T5. With those of T3: the later waits.

### T7 The interest job with any operation that changes the account

O42 with every other operation: yes, both can be in progress. The job reads without waiting, and at a reading level that can see changes not yet saved.
- Another operation saved between the job's read and its write, and changed the account record: the version number differs and the job leaves the account alone until its next run.
- Another operation changed only rows (T2): the version number is the same, and the job writes the rows back as it read them.
- The job saved first: the other operation is refused at its save by the version number and handled as in T1.
- Writing at the same moment: the later write waits for the first.

### T8 The interest job with itself

Within one run each account is in one worker's share. Two runs: the job mark (O102) refuses the second. If the check of the mark itself keeps failing, the job is let through, and then T7 applies between the two.

### T9 Any other job with itself

O35, O37, O43, O59 to O61, O68, O69, O77, O78: the job mark refuses a second run, with the same exception as T8. Different jobs can run at once, and their accounts then follow T1.
O68 also claims each instruction for the day, so a second claim transfers nothing.

### T10 Operations inside one group request

O9, O11, O18, O21, O45, O67, O79 and the all-in-one form of O94 take their accounts one after another. The parent total (H9) is read and written back raised. The code read shows no version number or holding for the parent, so two deposits to different accounts of one group can both be in progress there, and the later write stands.

### T11 Guarantee operations

O74, O85 to O91 with each other, with themselves and with the movements: yes, as T1. Those of one loan action run in that action's own save.

### T12 Changing a setting

O100 with any operation: yes. An operation already started keeps the way it read the account. Some checks of dates read the setting again within the operation and can see the new value. O42 keeps the value of its start for posting, while each page it reads looks at the setting again when choosing the opening balance.

### T13 Reading for display

O80, O97, O98, O99 with anything and with themselves: yes. They take nothing and see what is saved at that moment. O97 reads account and totals together, so it shows one state of the account. O97 and O98 are separate reads and can show different moments. O99 runs inside the operation that started it and sees that operation's result.

### T14 The same request sent twice

With the same key: no. The second is refused, or run again while the first is in progress, and is given the first's result once that is finished. With different keys, or none given, they are two requests and follow T1 or T3.

### T15 New applications

O8, O9, O19, O93 with anything: no other operation can reach the account before it is saved. Two at once get different accounts. The same account number or outside identifier is refused for the later.

### T16 Start-up

O101 with the rest: it runs before the system takes requests or jobs. With several servers starting, one upgrades at a time. O102 with the rest: it touches only job marks.

## Relied on

### R1 All-or-nothing save

- Source: transaction annotations in `fineract-provider/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java`, its command handlers under `.../portfolio/savings/handler/`, and `fineract-core/src/main/java/org/apache/fineract/commands/service/SynchronousCommandProcessingService.java`. Setup in `JPAConfig.java`, `ExtendedJpaTransactionManager.java` and `JdbcTransactionConfig.java`. The database's own promise is in no document in the project.
- Configurations: PostgreSQL is the supported database, MariaDB and MySQL are still supported but being phased out (`README.md`, `fineract-doc/src/docs/en/chapters/architecture/persistence.adoc`). No difference in this promise is stated.
- Promise: all changes made inside one operation are kept together or not at all. Applied to every operation that changes something. O35 applies it per payment, O42 per worker's share, O68 per lot or single instruction, O92 and O93 per request.
- Not covered: the request record, saved apart. Work of a job between its separate saves. The interest job uses a second manager for the same database, so its saves and those of other operations are never one.

### R2 What one operation sees of another's unsaved or newly saved changes

- Source: `fineract-provider/src/main/resources/application.properties` sets "repeatable read" as default for the main connection pool. `DataSourcePerTenantServiceFactory.java` builds the pool of each tenant and does not copy that setting. `config/docker/mariadb/conf.d/mariadb_compat.cnf` and `README.md` switch snapshot isolation off for MariaDB. `SavingsSchedularInterestPoster.java` asks for "read uncommitted" for O42.
- Configurations: tenant connections thus use the database's own default. From general knowledge, not from the project, that is "read committed" on PostgreSQL and "repeatable read" on MariaDB and MySQL. "Read uncommitted" acts as "read committed" on PostgreSQL, while on the other two it shows unsaved changes.
- Promise: saved changes only, apart from O42. On "repeatable read" plain reads also stay at one moment. Applied to all reads that do not hold.
- Not covered: two reads in one operation, such as account and rows, are not promised to be of one moment on "read committed". No operation asks for a stricter level.

### R3 Version number of the account

- Source: the version field in `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccount.java`, and the update condition in `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java`. The manual of the persistence library (EclipseLink) is not in the project.
- Configurations: same for all databases.
- Promise, by general knowledge of the library: a save of a changed account succeeds only if the version is the one read, and raises it. Otherwise the save fails. Applied at the save of the account in every operation, and by O42 itself in its own write.
- Not covered: saves that change only rows, charges, guarantee records or the group parent. Rows have no version. The writes of rows in O42 depend on the account's version alone.

### R4 Holding an account

- Source: write locks in `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/domain/SavingsAccountRepository.java`, `SavingsAccountTransactionRepository.java` and `SavingsAccountRepositoryWrapper.java`.
- Configurations: database row locks on all three. How long a wait lasts before it is broken off is not set in the project files read.
- Promise: only one holder at a time, until that operation ends. The order "lower number first" for two accounts is stated in the comment in `SavingsAccountRepositoryWrapper.java`. Applied to O2, and to the start of O62, O68, O75 to O77.
- Not covered: O1 and the reads of O42, which do not ask for the lock. Records read before the lock, such as the hold row in O29 and the account in O68, O76 and O33. Whether the library refreshes an account already in memory when it takes the lock is not told in the project.

### R5 Trying again after a clash

- Source: `application.properties`, the retry entries for commands and interest posting. `SynchronousCommandProcessingService.java`. `SavingsSchedularInterestPoster.java`.
- Configurations: three runs in all, starting one second apart and doubling, by default. All can be set.
- Promise: the operation is run again from its start with fresh reads. Applied to requests and to O42's shares.
- Not covered: requests inside an all-in-one call, where the whole call is tried again instead. Operations started by other jobs, which follow their own entry.

### R6 One run of a job at a time

- Source: `SchedularWritePlatformServiceJpaRepositoryImpl.java`, `SchedulerVetoer.java`, `JobRegisterServiceImpl.java`, `StuckJobExecutorServiceImpl.java`.
- Configurations: one server, or several sharing the database. The mark is in the database. No difference is stated.
- Promise: a job marked running is refused. Applied to O35, O37, O42, O43, O59 to O61, O68, O69, O77, O78.
- Not covered: when the check itself fails three times, the job is let through. Different jobs at once. Marks cleared at start-up.

### R7 One claim per standing instruction and day

- Source: `fineract-account-transfer/src/main/java/org/apache/fineract/portfolio/account/service/StandingInstructionExecutionServiceImpl.java`.
- Configurations: same whether the lots run on one server or on several workers.
- Promise: a conditional write of the last run date lets one run through. Applied to O68, in the same save as the transfer.
- Not covered: the same transfer entered by hand.

### R8 One result per request key

- Source: `CommandSourceService.java`, `SynchronousCommandProcessingService.java`, and the unique rule on the request records.
- Configurations: the key comes from the caller in a header whose name can be set. Otherwise it is made up afresh.
- Promise: a second request with the same action, target and key does not run again after the first finished. Applied to all requests by people and programs.
- Not covered: requests without a key from the caller, and jobs.

### R9 Unique numbers and identifiers

- Source: `fineract-provider/src/main/resources/db/changelog/tenant/parts/0001_initial_schema.xml`, `0016_changed_unique_constraint_of_ref_no.xml`, and `fineract-savings/src/main/resources/db/changelog/tenant/module/savings/parts/parts/2005_add_external_id_to_savings_transaction.xml`.
- Configurations: same rules on all databases.
- Promise: row number, account number and outside identifiers are unique. Applied to I1, I2, I8 and the save of new rows.
- Not covered: reference numbers and payment codes, which are not unique in the database. Nothing limits an original row to one reversal record, or a hold to one release row.

### R10 Order of rows with the same date

- Source: `SavingsAccountTransactionComparator.java` in the savings domain folder, the row reading order in `SavingsAccount.java`, and the audit fields of `SavingsAccountTransaction.java`.
- Configurations: the moment of creation comes from the clock of the server that saved the row.
- Promise: date, then moment of creation, then number. Row numbers are given by the database in rising order, by general knowledge. Applied to O3, O4 and O6.
- Not covered: servers whose clocks differ. New rows not yet saved have no moment or number and sort last within their date, equal to each other. The time of day given with a movement is not used for the order.

### R11 Business date

- Source: `DateUtils.java` in the core module, with the business date setting and its job.
- Configurations: tenant's own date and time zone, or a kept business date where that is switched on.
- Promise: one date for "today". Applied to rows dated by the system (O28 is dated by the person), and to refusals of future dates.
- Not covered: a change of business date while an operation is in progress. The code does not hold it still.

### R12 Rounding of amounts

- Source: `Money.java` in the core module, and the amount fields of `SavingsAccountTransaction.java`.
- Configurations: decimals and multiples per currency, rounding mode by system setting.
- Promise: each amount taken into a replay is rounded to the currency first. Applied to O3 to O6.
- Not covered: hold amounts are added to the savings hold total as given, not rounded, in O28. The row keeps the amount rounded.

### R13 Setting that chooses the kind of replay

- Source: `ConfigurationDomainServiceJpa.java`, `GlobalConfigurationConstants.java`, and the shipped values in `0002_initial_data.xml` and `0000_upgrade_to_1.6.xml` under `fineract-provider/src/main/resources/db/changelog/tenant/`.
- Configurations: full by default. Partial when switched off, with or without extra days.
- Promise: read when an operation starts. Applied to the "either kind" operations and O42.
- Not covered: operations that are always full, whatever the setting. Accounts on which both kinds have been used are not marked as such.

### R14 Saved balance used as the opening balance

- Source: `SavingsAccountAssembler.java` in the provider module's savings domain folder. No document stating a promise was found.
- Configurations: partial replay with extra days, and O42 with partial replay.
- Promise: none stated. The code takes the saved balance of the chosen row as the balance of all rows before the covered ones. Applied to O2, O4, O6 and O42.
- Not covered: rows saved with the book balance of the moment instead of a replayed one (O28, O29, O81, O84), and rows changed later without a replay reaching them.

### R15 No other writer

- Source: none found. A search of the main code found one place that writes accounts and rows directly in the database, `SavingsSchedularInterestPoster.java`.
- Configurations: any set-up in which other programs, reports, custom modules or people reach the same database.
- Promise: none stated. The code takes for granted that rows, totals and hold totals change only through the operations above.
- Not covered: direct changes in the database, which neither raise the version number nor start a replay.

### R16 Entries already in memory

- Source: `JPAConfig.java`, which switches the shared store of entries off, and `application.properties`, which ends the memory of entries with each operation.
- Configurations: same for all.
- Promise: a new operation reads from the database. Applied to every operation's first read.
- Not covered: within one operation an entry read twice is the same copy, so a later step does not see a change saved by others in between.

### R17 Accounting

- Source: the journal entry service called from `SavingsAccountDomainServiceJpa.java` in the provider module's savings domain folder.
- Configurations: no accounting, cash or accrual, by product.
- Promise: entries are written in the same save as the movement. Applied to O7. O42 writes its own.
- Not covered: holds and releases, which are not sent.
