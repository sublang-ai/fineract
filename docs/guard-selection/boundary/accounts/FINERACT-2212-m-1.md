# Booking savings movements to ledger accounts

In this account "movement" means one line of a savings account's history, such as a deposit.
"Ledger entry" means one debit or credit line in the general ledger.
"Savings account" covers ordinary savings accounts, fixed deposits and recurring deposits, which are held as the same kind of record.
"In one unit" means that a failure anywhere in the step undoes all of it.

## Held

### H1 Savings movement

- Parts: number, savings account, office, payment details (optional), type, date, amount (six decimals), overdrawn part (optional), running balance after it, day-balance fields, reversed mark, reversal-record mark, number of the movement it reverses, reference text, manual mark, lien mark, reason, number of the release of a hold, charges it paid, taxes it holds, date entered.
- Types: deposit, withdrawal, interest posting, overdraft interest, dividend payout, withdrawal fee, annual fee, pay charge, waive charge, withheld tax, start, withdraw, accept and reject of a move between offices, written off, overdraft fee, amount on hold, amount released, escheat, accrual.
- Credits for the balance: deposit, interest posting, dividend payout. A release of a hold is added to the balance as well.
- Debits for the balance: withdrawal, the fees and charges, overdraft interest, withheld tax. A hold is taken off the balance as well. An escheat and the office-move movements change nothing.
- The overdrawn part is empty until balances are recomputed (O5). It is a figure on the movement, not a separate record.
- One movement is distinct from another by its number, which storage gives when the movement is first stored. The reference text is a random text for each deposit or withdrawal, and a withdrawal fee shares the text of its withdrawal. Copies share it too. Storage does not require it to be unique.
- A reversed movement stays in the history. A reversal record is a second movement of the same type and amount that names the one it reverses, itself not marked reversed.
- No movement of type accrual, written off or overdraft fee is created anywhere in the project. The booking rules for them exist.

### H2 Savings account

- Parts: number, client or group, office (that of the client or group), product, currency, status, sub-status (none, inactive, dormant, escheated, blocked in part or in full), balance summary, date up to which interest is posted, interest rate, whether an overdraft is allowed with its limit and rate, held amount, charges, change counter, list of movements.
- One account is distinct from another by its number.
- The change counter goes up when the account's own record is stored through the ordinary route.

### H3 Savings product

- Parts: number, kind (savings, fixed deposit, recurring deposit), currency, accounting choice, terms.
- Accounting choice: none, cash, periodic accrual. "Accrual upfront" is a named value too. The booking step treats it as accrual, but creating a savings product with it stores no account mapping.
- An account takes its accounting choice from its product when a movement is booked. It keeps no copy.

### H4 Account mapping of a product

- Parts: product number, product type (loan, savings, share), account name, ledger account, and optionally a payment type, a charge or a charge-off reason.
- Account names for savings with cash accounting: savings reference (1), savings control (2), interest on savings (3), income from fees (4), income from penalties (5), transfers in suspense (10), overdraft portfolio control (11), income from interest (12), losses written off (13), escheat liability (14).
- With periodic accrual there are also fees receivable (15), penalties receivable (16) and interest payable (17). There is no name for interest receivable.
- A line without payment type, charge or reason is the general line for its name. A line for savings reference with a payment type serves that payment type only.
- Two lines are told apart by their number. The program's own description of the record says that product, product type, account name and payment type are unique together. In the setup of the database only an index on product was found, and no such restriction.

### H5 Organization activity mapping

- Parts: number, financial activity, ledger account.
- Activities: asset transfer, liability transfer, main vault, teller cash, fund source, payable dividends, opening balances.
- Storage allows one line for each activity.

### H6 Ledger account

- Parts: number, name, code, type (asset, liability, equity, income, expense), use (detail or header), disabled mark, whether manual entries are allowed, parent.
- One ledger account is distinct from another by its number. The code is unique as well.

### H7 Ledger entry

- Parts: number, office, ledger account, currency, transaction text, savings movement number (or loan, client or share movement number), side, amount, entry date, manual mark, reversed mark, link to a reversing entry, kind and number of the owning account, payment details, description, date entered, running balances.
- For a savings movement the transaction text is the letter S followed by the movement number. Entries of one movement share it.
- Entries are told apart by their own number only. Nothing in storage limits how many entries a movement has.

### H8 Transfer link

- Parts: payer side (savings movement or loan movement), receiver side (savings movement or loan movement), date, amount, currency, description, reversed mark, and the transfer it belongs to (accounts, kind of transfer).
- It says that a savings movement is a side of a transfer. It is created after both sides were booked.
- A reversed link stays.

### H9 Accounting closure

- Parts: office, closing date, comment.
- The latest closing date of an office is the one that counts.

### H10 Payment type and payment details

- A payment type is a named way of paying. Payment details name one payment type and texts such as a cheque number.
- A movement has payment details only where the request that made it gave them. Interest postings and overdraft interest never have them.

### H11 System settings that steer the booking

- "Backdated transactions only after the last interest posting", with a number of extra days. It changes how accounts are read, see O10 to O12, O24 to O26, O28, O53, O62, O63 and T2.
- "Reversal records allowed". It decides whether corrections made during a deposit or withdrawal also add a reversal record.
- "Post interest at the end of the current period", "first month of the financial year", "next-day transfer of deposit interest".

### H12 Request record

- Parts: action, object, key that identifies a repeated request, content, person, state (in progress, done, awaiting approval, rejected, failed), result.
- Action, object and key are unique together.

## Operations

### Shared steps

These steps are started only by the operations that name them.

### O1 Book a batch of savings movements

- Started by: every operation below that says "books".
- Given: a savings account with its list of movements, the set of movement numbers known before the operation, the set of numbers already reversed before it, and a transfer mark for the whole batch.
- Steps:
  1. Goes through the account's list in its order. Takes each movement that is reversed now and was not before. Takes each other movement whose number was not known before.
  2. Passes on number, office, type, reversed mark, date, amount, overdrawn part, payment type, charges and taxes. It does not pass on that a movement is a reversal record.
  3. Reads the product's accounting choice. If it is none, nothing is booked.
  4. For each movement decides whether it is an account transfer. If the batch mark is set, every movement in the batch is one. If not, it looks up a transfer link by the movement number. From the first movement with a link on, all later movements in the batch count as transfers too.
  5. Books with O2 for cash or O3 for accrual, one movement after the other.
- A movement that was created and reversed within the same operation is taken once, as reversed.
- Ends: all entries stored; or a refusal from O2, O3 or O4, which undoes the whole surrounding operation where that runs in one unit.

### O2 Book movements under cash accounting

- Given: the batch from O1.
- Steps:
  1. Reads the latest accounting closure of the savings account's office.
  2. For each movement, refuses if its date is on or before the closing date.
  3. Books on the office of the movement, in the account's currency, on the movement's date, by the first matching line of the table.
  4. For a reversed movement, debit and credit are exchanged.

| Movement | Debit | Credit | Amount |
| --- | --- | --- | --- |
| Withdrawal with overdrawn part above zero, transfer | overdraft portfolio control | liability transfer | overdrawn part |
| and, if the rest is above zero | savings control | liability transfer | rest |
| Withdrawal with overdrawn part above zero, other | overdraft portfolio control | savings reference | overdrawn part |
| and, if the rest is above zero | savings control | savings reference | rest |
| Deposit with overdrawn part above zero, transfer | liability transfer | overdraft portfolio control | overdrawn part |
| and, if the rest is above zero | liability transfer | savings control | rest |
| Deposit with overdrawn part above zero, other | savings reference | overdraft portfolio control | overdrawn part |
| and, if the rest is above zero | savings reference | savings control | rest |
| Other deposit, transfer | liability transfer | savings control | whole |
| Other deposit, not a transfer | savings reference | savings control | whole |
| Dividend payout | payable dividends | savings control | whole |
| Other withdrawal, transfer | savings control | liability transfer | whole |
| Other withdrawal, not a transfer | savings control | savings reference | whole |
| Escheat | savings control | escheat liability | whole |
| Interest posting with overdrawn part above zero, amount above zero | interest on savings | overdraft portfolio control | overdrawn part |
| and, if the rest is above zero | interest on savings | savings control | rest |
| Other interest posting, amount above zero | interest on savings | savings control | whole |
| Interest posting of zero or less | none | none | none |
| Withheld tax | savings control | the credit account of each tax | each tax |
| Fee or penalty paid | overdraft portfolio control and savings control, split by the overdrawn part | income from fees or from penalties, by charge where mapped | split |
| Start of a move between offices | savings control | transfers in suspense | whole |
| Withdrawal or acceptance of a move | transfers in suspense | savings control | whole |
| Overdraft interest | savings reference | income from interest | whole |
| Written off | losses written off | overdraft portfolio control | whole |
| Overdraft fee | savings reference | income from fees | whole |

- Overdraft interest is booked without looking at the overdrawn part or at whether the amount is zero.
- Holds, releases, waivers, a rejected move and accruals are not booked.
- Entries are stored one by one, the debit and then the credit of each pair. They are marked as not manual. They name the movement and the savings account and carry no payment details.
- Ends: entries stored; refused for a closed period; refused by O4; refused for a fee movement that does not carry exactly one charge.

### O3 Book movements under periodic accrual accounting

- Given and steps: as O2, with these lines instead.

| Movement | Debit | Credit | Amount |
| --- | --- | --- | --- |
| Interest posting with overdrawn part above zero, amount above zero | interest on savings | overdraft portfolio control | overdrawn part |
| and, if the rest is above zero | interest on savings | savings control | rest |
| Other interest posting, amount above zero | interest payable | savings control | whole |
| Accrual, amount above zero | interest on savings | interest payable | whole |
| Overdraft interest | savings reference | income from interest | whole |

- Deposits, withdrawals, dividends, escheats, office moves and write-offs are as in O2.
- Nothing is booked to a receivable for overdraft interest, and nothing looks up what interest was recognized earlier.
- Ends: as O2.

### O4 Choose the ledger account

- Started by: every line of O2 and O3.
- Given: the product number, the account name, the payment type of the movement or none.
- Steps:
  1. For liability transfer and payable dividends reads the organization activity mapping (H5).
  2. For every other name reads the product's general line of type savings.
  3. For savings reference also looks for a line with the movement's payment type and takes that one if found. The movement's payment type is used for this name only.
- Ends: one ledger account; refused as not found where the organization has no line for the activity; an unexpected error where the product has no line for the name; an error from storage where more than one line answers.
- It does not look at whether the ledger account is disabled or a header account.

### O5 Recompute balances and overdrawn parts

- Started by: every deposit, withdrawal, undo, charge and interest step on an account. It runs at the start of each interest calculation and again after an interest posting was added.
- Given: the account's movements ordered by date, then time of entry, then number; a starting balance. The starting balance is zero, or, when only movements after the last interest posting are read, the balance kept for that date.
- Steps, for each movement in order:
  1. A reversed movement or reversal record gets empty balance fields and is skipped.
  2. For a credit or a release: if the balance before is below zero, the overdrawn part is the smaller of the amount and the size of the negative balance. Otherwise it is zero.
  3. For a debit or a hold: if the balance before is below zero, the overdrawn part is the whole amount. Otherwise it is zero for now.
  4. The balance after is computed.
  5. If the overdrawn part is still zero, the balance after is below zero and the movement is not a hold, the overdrawn part becomes the size of the negative balance after. This applies to every other type and also to movements of amount zero.
  6. If the account earns no interest and has no overdraft interest, or if the movement has no number yet, the overdrawn part is written on the movement as it is.
  7. Otherwise, if it differs from the stored one, the movement is marked reversed and a copy with the new overdrawn part is added. If reversal records were asked for, a reversal record is added as well.
- The copy takes over account, office, payment details, type, date, amount and reference text, and for a charge the charge. It does not take over a transfer link or taxes. The reversal record has no overdrawn part.
- An account counts as earning interest if a rate is set. It counts as having overdraft interest if an overdraft is allowed and both limit and overdraft rate are set.
- Step 6 for accounts without interest changes the figure on movements already booked. Those are not in the next batch of O1.
- Ends: movements changed in memory. The calling operation stores them.

### O6 Post interest for the periods up to a date

- Started by: O7, O8, O25, O27 to O29, O50 to O53, O82 to O85, O102, O103.
- Given: the account, the date, whether reversal records are wanted, an optional extra posting date.
- Steps:
  1. Runs O5, then works out interest for each posting period.
  2. For each period whose posting date is not after the given date, looks for an interest posting or overdraft interest movement on that date that is not reversed.
  3. None found: adds an interest posting if the interest is zero or more, otherwise an overdraft interest movement with the size of the negative interest. Adds withheld tax if it applies.
  4. Found with a different amount: marks it reversed, adds a reversal record if wanted, reverses its tax, and adds the new posting and tax.
  5. Found with the same amount: leaves it.
  6. If anything was added, runs O5 again.
- Each period gives one figure. Interest earned and overdraft interest of the same period are not posted apart.
- Ends: movements changed in memory.

### O7 Take a withdrawal

- Started by: O11, O30, O32, O33, O35, O47, O78 and O79, O89 to O94.
- Given: account, date, amount, payment details, whether it is a transfer, whether a fee applies, whether the balance check is waived.
- Steps, in one unit:
  1. Refuses a blocked account or blocked debits, and a kind of account that does not allow ordinary withdrawals.
  2. Notes the known movement numbers and those reversed.
  3. Refuses an inactive account, a future date, a date before activation, before the last interest posting (where set) or before an office move, and a locked-in account.
  4. Adds the withdrawal fee as a movement of its own, then the withdrawal.
  5. If the date is before the last posting period runs O6, otherwise only O5 with an interest calculation. Reversal records follow the setting.
  6. Refuses if the balance would go below what is allowed.
  7. Stores the withdrawal, then the other movements and the account.
  8. Books the batch (O1) with the transfer mark it was given. The mark also covers the fee, interest and re-created older movements in the batch.
- Ends: movements and entries stored; refused with nothing stored.

### O8 Take a deposit

- Started by: O10, O12, O14, O15, O16, O32, O34, O35, O44, O47, O49, O73, O74, O75, O88, O93.
- Given: account, date, amount, payment details, whether it is a transfer.
- Steps: as O7 without fee and balance check. It refuses blocked credits instead of blocked debits. It takes no withdrawal lock-in into account. An inactive or dormant account becomes ordinary again.
- Ends: as O7.

### O9 Reverse and re-enter in memory

- Started by: O27 to O29, O84, O85.
- Given: account and movement number.
- Steps: finds the movement in the account's list and marks it reversed. If it paid a charge, the charge is marked as unpaid by that amount. The movement's own amount and overdrawn part stay.
- Ends: changed in memory; refused as not found or not allowed for that movement.

### Everyday savings operations

### O10 Deposit

- Started by: a person or program through the service interface, a file import, a batch request, a teller's screen.
- Given: account, date, amount, payment type and details.
- Steps, in one unit: reads the "after the last posting" setting; reads the account (locked if the setting is on); stores the payment details; O8 as not a transfer.
- Ends: as O8.

### O11 Withdraw

- Started by: as O10.
- Given: account, date, amount, payment type and details.
- Steps, in one unit: as O10, then O7 as not a transfer and with fee.
- Ends: as O7.

### O12 Deposit to a group's joint savings

- Started by: a person or program.
- Given: the joint account and an amount for each member account.
- Steps, in one unit: for each member account a deposit as in O10.
- Ends: all stored; refused at any member, with none stored.

### O13 Switch withheld tax on or off

- Started by: a person or program.
- Steps: changes the mark on the account that decides whether O6 and O26 add withheld tax. No movement and no entry.
- Ends: stored; refused where the account has no tax group.

### O14 Activate a savings account

- Started by: a person or program, a file import.
- Given: account, date.
- Steps, in one unit: reads the account without a lock; marks it active; if the account has a minimum opening balance, takes it as a deposit with O8, without payment details and not as a transfer; notes the movement numbers again; charges activation fees; stores; books the fees (O1).
- Ends: stored; refused if the account is not approved or the date does not fit.

### O15 Activate a group's joint savings

- Started by: a person or program.
- Steps, in one unit: O14 for each member account.
- Ends: as O14 for all together.

### O16 Open an account that is active at once

- Started by: activating a client who has a default savings product.
- Given: client, product, date, person.
- Steps: creates the account approved and active; takes the opening deposit as in O14 with payment type none; charges activation fees; stores; gives an account number; books what is new (O1). It runs in the unit of the client's activation.
- Ends: as the client's activation.

### O17 Submit an application

- Started by: a person or program, for a savings account, a fixed deposit or a recurring deposit; for joint savings each member account too.
- Steps: records a new account with client or group, product, terms, overdraft and charges. No movement and no entry.
- Ends: stored; refused for the state of the account.

### O18 Change an application

- Started by: a person or program, for a savings account, a fixed deposit or a recurring deposit; for joint savings each member account too.
- Steps: changes the terms, the product or the overdraft of an application not yet approved. No movement and no entry.
- Ends: stored; refused for the state of the account.

### O19 Approve an application

- Started by: a person or program, for a savings account, a fixed deposit or a recurring deposit; for joint savings each member account too.
- Steps: sets the state to approved. No movement and no entry.
- Ends: stored; refused for the state of the account.

### O20 Undo an approval

- Started by: a person or program, for a savings account, a fixed deposit or a recurring deposit; for joint savings each member account too.
- Steps: sets the state back to submitted. No movement and no entry.
- Ends: stored; refused for the state of the account.

### O21 Reject an application

- Started by: a person or program, for a savings account, a fixed deposit or a recurring deposit; for joint savings each member account too.
- Steps: sets the state to rejected. No movement and no entry.
- Ends: stored; refused for the state of the account.

### O22 Withdraw an application

- Started by: a person or program, for a savings account, a fixed deposit or a recurring deposit.
- Steps: sets the state to withdrawn by the applicant. No movement and no entry.
- Ends: stored; refused for the state of the account.

### O23 Delete an application

- Started by: a person or program, for a savings account, a fixed deposit or a recurring deposit.
- Steps: deletes an account that was only submitted. No movement and no entry.
- Ends: stored; refused for the state of the account.

### O24 Calculate interest now

- Started by: a person or program.
- Given: account.
- Steps, in one unit: reads the account (locked if the setting is on); works out interest with O5 and no reversal records; stores the account. It does not book, even where O5 marked movements reversed and added copies.
- Ends: stored; refused if not found.

### O25 Post interest on request

- Started by: a person or program for one account.
- Given: account, optionally a date to post interest "as on".
- Steps, in one unit: with a date, refuses one that is before activation, before any existing movement or in the future; runs O6 without reversal records if the rate is above zero or an overdraft with a rate above zero is allowed; stores new movements and the account; books (O1), not as a transfer.
- Ends: stored; nothing done where no interest applies; refused for the date.

### O26 Post interest on schedule

- Started by: the timetable, or a person who starts the job.
- Given: number of threads and batch size. It takes all active savings accounts whose interest is not posted up to yesterday.
- Steps:
  1. Reads accounts page by page with their movements, summary, product terms, taxes and two ledger accounts: that of savings control and that of interest on savings. It reads pages ahead while earlier ones are worked on. These two are found by product number and account name alone. The product type, payment type and charge of the mapping line are not looked at. The first line returned for an account is used.
  2. Splits each page among the threads. Each part is one unit of its own.
  3. For each account works out interest and the new movements as in O5 and O6, on its own copy of the logic. New movements get an overdrawn part only if it is above zero. A stored movement whose overdrawn part differs is always reversed and copied, whether or not the account earns interest. No reversal records are made. It is tried up to three times on a storage conflict.
  4. If any account of the part failed, nothing of the part is written.
  5. If the part has at least one new movement, writes the balance summaries, adds the new movements with a random reference text, and overwrites reversed mark, amount, overdrawn part and balances of the movements it had read. The change counter of the account is neither checked nor raised.
  6. Reads the new movements back by reference text to learn their numbers.
  7. For every new movement of whatever type (interest posting, overdraft interest, withheld tax, copies of deposits, withdrawals and charges) adds two entries for the whole amount: credit savings control, debit interest on savings. It does so when both ledger accounts were found.
- Step 7 does not use O1 to O4. It does not look at the accounting choice, the overdrawn part, the payment type, a transfer, an amount of zero, the reversed mark or an accounting closure. It adds no entries for movements it marked reversed. It uses the office of the account.
- The entry's "kind of owner" is filled with the number of its side, 1 for the credit line and 2 for the debit line. 2 is also the number for savings, and 1 the number for loans.
- Ends: parts that worked are stored; a part that failed is undone, and its failure is written to the log. The job itself still ends as finished.

### O27 Undo a movement

- Started by: a person or program for one movement; O45 and O54 for others.
- Given: account, movement number, whether transfers may be undone.
- Steps:
  1. Reads the account without a lock and notes the numbers.
  2. Refuses if the movement is not on the account, is before the last interest posting where that setting is on, is part of a transfer (looked up by link) unless allowed, or if the kind of account does not allow it or the account is not active.
  3. Marks it reversed (O9). For a withdrawal, looks for the movement with the next number and, if that is a withdrawal fee not yet reversed, reverses it too.
  4. Runs O6 or O5, without reversal records. Refuses if the balance would go below what is allowed.
  5. Stores and books (O1), not marked as a transfer. A transfer is recognized by its link.
- It runs in the unit of the request that started it.
- Ends: stored; refused with nothing stored.

### O28 Reverse a movement with a reversal record

- Started by: a person or program for one movement, or for all movements with the same reference text.
- Given: account, movement number, whether to take all with the same reference.
- Steps:
  1. Reads the account (locked if the setting is on). Refuses as O27.
  2. Makes a reversal record for each movement, which also carries its charge, and marks the movement reversed.
  3. Runs O6 or O5 for each, always with reversal records. Refuses if the balance would go too low.
  4. Stores the account, the reversal records and, where only recent movements were read, those movements.
  5. Books (O1), not as a transfer. The reversal records of step 2 are not on the account's list and are not in the batch. Reversal records made in step 3 are on the list. They are in the batch as ordinary movements that are not reversed and have no overdrawn part.
- Ends: as O27.

### O29 Change a deposit or withdrawal

- Started by: a person or program.
- Given: account, movement number, new date, amount and payment details.
- Steps:
  1. Refuses unless it is a deposit or withdrawal that is not reversed and has no transfer link. Reads the account without a lock.
  2. Stores the new payment details. Marks the old movement reversed, and the movement with the next number if it is a withdrawal fee.
  3. Adds the new deposit or withdrawal (with fee) and stores it, so that it has a number before balances are recomputed.
  4. Runs O6 or O5 without reversal records. On an account with interest, a new movement with an overdrawn part above zero is therefore itself marked reversed, and a copy with the overdrawn part is added (O5, step 7).
  5. Checks the balance, stores, and books (O1), not as a transfer.
- Ends: stored; refused with nothing stored.

### O30 Close a savings account

- Started by: a person or program.
- Given: account, date, whether to pay out the balance, whether to insist on an interest posting on that date.
- Steps: refuses if a loan is linked, or if interest was asked for and is not posted on that date; if asked and the balance is above zero, takes the balance as O7, not as a transfer and without fee; closes the account; stores; switches off standing instructions. There is no booking of its own beyond O7.
- Ends: closed; refused with nothing stored.

### O31 Close a group's joint savings

- Started by: a person or program.
- Steps: O30 for each member account.
- Ends: as O30 for all together.

### Transfers between accounts

### O32 Transfer on request, savings to savings

- Started by: a person or program, also a client through self-service.
- Given: payer, receiver, date, amount.
- Steps, in one unit: reads the payer without a lock; withdrawal on the payer (O7, transfer, fee as the account says, no payment details), booked; reads the receiver; deposit on the receiver (O8, transfer), booked; refuses if the currencies differ; stores the transfer link.
- Ends: all stored; refused with all of it undone.

### O33 Transfer on request, savings to loan

- Started by: as O32.
- Steps, in one unit: withdrawal on the savings account (O7, transfer), booked; loan repayment; link stored.
- The withdrawal is booked against liability transfer. No savings account receives it.
- Ends: as O32.

### O34 Transfer on request, loan to savings

- Started by: as O32.
- Steps, in one unit: refund on the loan; deposit on the savings account (O8, transfer), booked; link stored.
- Ends: as O32.

### O35 Transfer started by another part of the system

- Started by: O36 to O43, O73, O74, O89 to O94.
- Given: kind of both sides, accounts, date, amount, kind of transfer, optionally payment details, an earlier transfer to add to, whether the balance check is waived.
- Steps, in one unit:
  - Savings to loan: withdrawal (O7, transfer), then charge payment, down payment or repayment on the loan, then link.
  - Savings to savings: withdrawal, then deposit, both as transfer, then link. For a transfer of deposit interest the date is one day later where the settings say so. The currencies are not compared here.
  - Loan to savings: disbursement or refund on the loan, deposit (O8, transfer), link, and the balance of a joint account where there is one.
  - Loan to loan: refused.
- Payment details, where given, go onto the savings movement.
- Ends: stored; refused with all of it undone.

### O36 Standing instructions

- Started by: the timetable, or a person who starts the job.
- Steps: for each active instruction that is due, O35, then a history line and the date of the last run. The step of the job is one unit.
- Ends: finished; if a validation problem or a low balance was met, the job goes on with the others, ends in error at the end, and the step is undone.

### O37 Pay deposit interest to linked savings

- Started by: the timetable, or a person who starts the job.
- Steps: for each deposit account with interest to hand over, O35 as an interest transfer.
- Ends: as O36.

### O38 Collect loan charges from savings

- Started by: the timetable, or a person who starts the job.
- Steps: for each due loan charge to be paid from savings, O35 savings to loan.
- Ends: as O36.

### O39 Pay out a loan to savings

- Started by: paying out a loan to its linked savings account.
- Steps: O35 loan to savings, in the unit of the loan operation.
- Ends: as the loan operation.

### O40 Take charges due at payout from savings

- Started by: paying out a loan with charges to be paid from linked savings.
- Steps: O35 savings to loan, in the unit of the loan operation.
- Ends: as the loan operation.

### O41 Take a down payment from savings

- Started by: paying out a loan with an automatic down payment from linked savings.
- Steps: O35 savings to loan, in the unit of the loan operation.
- Ends: as the loan operation.

### O42 Pay a loan charge from savings

- Started by: a person or program at the loan.
- Steps: O35 savings to loan.
- Ends: as O35.

### O43 Guarantor funds

- Started by: a loan repayment or shortfall that draws on a guarantor's savings.
- Steps: O35 savings to loan.
- Ends: as the loan operation.

### O44 Refund an overpaid loan

- Started by: a person or program.
- Given: loan, savings account, date, amount.
- Steps, in one unit: refund on the loan; deposit (O8, transfer), booked; link.
- Ends: stored; refused if the loan is not overpaid by that amount.

### O45 Undo the transfers of a loan

- Started by: undoing a loan payout, undoing the last payout, or another reversal at the loan.
- Given: the loan, or some of its movements.
- Steps, in one unit: for each transfer link found, reverses the loan side; undoes the payer's savings movement and then the receiver's with O27, transfers allowed; marks the link reversed. The link is still not marked when O27 books, and a marked link would count as well.
- Ends: all undone; refused with nothing changed.

### Payment hub, dividends and charges

### O46 Payment hub, prepare

- Started by: the payment hub.
- Steps, in one unit: checks the balance; adds a hold movement with the hub's transfer code; stores. Nothing is booked.
- Ends: stored; refused if already prepared or the balance is too low.

### O47 Payment hub, commit

- Started by: the payment hub.
- Given: account, side, amount, fee, transfer code.
- Steps, in one unit: refuses if a movement with that code exists already; for a payer finds the hold, checks its amount, adds a release and lowers the held amount, then O7 with fee; for a receiver O8. It is not marked as a transfer. The payment type is one looked up for the hub.
- Ends: stored; refused.

### O48 Payment hub, release

- Started by: the payment hub.
- Steps, in one unit: finds the hold, adds a release, lowers the held amount. Nothing is booked.
- Ends: stored; refused if the hold is not found.

### O49 Pay out share dividends

- Started by: the timetable, or a person who starts the job.
- Steps: for each dividend, O8 with type dividend payout on the linked savings account, then marks the dividend as posted.
- The booking debits payable dividends and credits savings control with the whole amount, also where the overdrawn part is above zero.
- Ends: stored; a failed one is logged, the job goes on with the others and ends in error, and the step is undone.

### O50 Pay a savings charge

- Started by: a person or program.
- Given: account, charge, date, amount.
- Steps, in one unit: refuses a holiday or a non-working day where the settings say so; reads the account through its charge, without a lock; checks the overdraft limit against the stored movements up to the date; adds the charge movement; runs O6 or O5 without reversal records; checks the balance; stores; books (O1), not as a transfer.
- Ends: stored; refused.

### O51 Collect due savings charges

- Started by: the timetable, or a person who starts the job.
- Steps: for each due charge the payment of O50, repeated while the charge is due before today and not fully paid, dated today. All run in the one unit of the job's step.
- Ends: finished; a failed charge is logged and the job goes on with the others, then ends in error, and the step is undone.

### O52 Collect annual fees

- Started by: the timetable, or a person who starts the job. A request for one account is accepted too, but does nothing.
- Steps: for each annual fee the payment of O50, once for each due date before today, dated on the due date. All run in the one unit of the job's step.
- Ends: finished; a failed fee is logged and the job goes on without an error of its own (R15).

### O53 Waive a charge

- Started by: a person or program.
- Steps, in one unit: reads the account through its charge, without a lock, and then its movements, locked if the setting is on; adds a waiver movement; runs O6 or O5 without reversal records; checks the balance; stores; books (O1). The waiver itself is not booked.
- Ends: stored; refused.

### O54 Switch off a charge

- Started by: a person or program.
- Steps: undoes the latest payment of the charge with O27, again and again while the charge is paid beyond its next due date; then switches the charge off.
- Ends: stored; refused for a charge that does not recur or is due.

### O55 Add a charge

- Started by: a person or program.
- Steps: in one unit, adds a charge to the account. No movement and no entry.
- Ends: stored; refused.

### O56 Change a charge

- Started by: a person or program.
- Steps: in one unit, changes amount or due date of a charge. No movement and no entry.
- Ends: stored; refused.

### O57 Delete a charge

- Started by: a person or program.
- Steps: in one unit, removes a charge from the account. No movement and no entry.
- Ends: stored; refused.

### Moves, holds and account state

### O58 Start a move to another office

- Started by: proposing a client's or group member's move.
- Given: account, date.
- Steps: refuses if there are movements after the date; adds a "start of move" movement; sets the state to "move in progress"; runs O5 with an interest calculation; stores; books (O1). It runs in the unit of the request.
- Ends: stored; refused.

### O59 Withdraw a move

- Started by: withdrawing the proposal.
- Steps: as O58 with a "withdraw move" movement. The state goes back to active.
- Ends: stored; refused.

### O60 Accept a move

- Started by: accepting the proposal, or proposing and accepting at once.
- Steps: as O58 with an "accept move" movement on the new office. The client's office is changed after that. The account's office follows the client's.
- Ends: stored; refused.

### O61 Reject a move

- Started by: rejecting the proposal.
- Steps: changes the state only. Nothing is booked.
- Ends: stored; refused.

### O62 Hold an amount

- Started by: a person or program.
- Steps, in one unit: reads the account (locked if the setting is on); adds a hold movement; raises the held amount. Nothing is booked. The hold is not in later batches of O1, but it counts in O5.
- Ends: stored; refused for too low a balance.

### O63 Release an amount

- Started by: a person or program.
- Steps, in one unit: as O62 with a release movement for the hold.
- Ends: stored; refused.

### O64 Block an account

- Started by: a person or program.
- Steps: reads the account without a lock and changes the sub-status. No movement and no entry. Deposits and withdrawals are then refused.
- Ends: stored; refused.

### O65 Unblock an account

- Started by: a person or program.
- Steps: reads the account without a lock and changes the sub-status. No movement and no entry.
- Ends: stored; refused.

### O66 Block credits

- Started by: a person or program.
- Steps: reads the account without a lock and changes the sub-status. No movement and no entry. Deposits are then refused.
- Ends: stored; refused.

### O67 Unblock credits

- Started by: a person or program.
- Steps: reads the account without a lock and changes the sub-status. No movement and no entry.
- Ends: stored; refused.

### O68 Block debits

- Started by: a person or program.
- Steps: reads the account without a lock and changes the sub-status. No movement and no entry. Withdrawals are then refused.
- Ends: stored; refused.

### O69 Unblock debits

- Started by: a person or program.
- Steps: reads the account without a lock and changes the sub-status. No movement and no entry.
- Ends: stored; refused.

### O70 Mark accounts inactive

- Started by: the timetable, or a person who starts the job. One job does O70, then O71, then O72, all in the one unit of its step.
- Steps: for each account without activity long enough, sets the mark; charges each no-activity fee it has with the due amount, as a fee movement; runs O5 without an interest calculation; stores; books (O1).
- Ends: stored; the first failure stops the job and undoes the step.

### O71 Mark accounts dormant

- Started by: the timetable, or a person who starts the job. One job does O70, then O71, then O72, all in the one unit of its step.
- Steps: sets the mark for each account inactive long enough. No movement and no entry.
- Ends: stored; the first failure stops the job and undoes the step.

### O72 Hand over unclaimed money

- Started by: the timetable, or a person who starts the job. One job does O70, then O71, then O72, all in the one unit of its step.
- Steps: for each account dormant long enough, closes it; if the balance is above zero adds an escheat movement for it; runs O5 without an interest calculation; stores; books (O1).
- Ends: stored; the first failure stops the job and undoes the step.

### Fixed and recurring deposits

### O73 Activate a fixed deposit

- Started by: a person or program, a file import.
- Steps, in one unit: marks active; takes the deposit amount either directly (O8, not a transfer) or from linked savings (O35); notes the numbers again; charges activation fees; stores; books what is new (O1).
- Ends: stored; refused.

### O74 Activate a recurring deposit

- Started by: as O73.
- Steps: as O73, for the first instalment.
- Ends: as O73.

### O75 Deposit to a recurring deposit

- Started by: a person or program, a file import; O88.
- Steps, in one unit: O8, not as a transfer; activation fees where still due, booked with a batch of their own; updates instalments and maturity.
- Ends: stored; refused.

### O76 Change the instalment of a recurring deposit

- Started by: a person or program.
- Steps: in one unit, changes the agreed amount. No movement and no entry.
- Ends: stored; refused.

### O77 Deposit to a fixed deposit

- Started by: a person or program.
- Steps: none. The request is always refused.
- Ends: refused.

### O78 Withdraw from a fixed deposit

- Started by: a person or program.
- Steps: in one unit, reads the account without a lock; stores the payment details; O7, not as a transfer, with the check of the kind of account.
- Ends: refused for a kind that allows no withdrawals; otherwise as O7.

### O79 Withdraw from a recurring deposit

- Started by: a person or program.
- Steps: in one unit, reads the account without a lock; stores the payment details; O7, not as a transfer, with the check of the kind of account.
- Ends: refused for a kind that allows no withdrawals; otherwise as O7.

### O80 Calculate interest on a fixed deposit

- Started by: a person or program.
- Steps: in one unit, as O24, but reads the account without a lock. It does not book.
- Ends: stored; refused if not found.

### O81 Calculate interest on a recurring deposit

- Started by: a person or program.
- Steps: in one unit, as O24, but reads the account without a lock. It does not book.
- Ends: stored; refused if not found.

### O82 Post interest on a fixed deposit

- Started by: a person or program.
- Steps: in one unit, reads the account without a lock; notes the known numbers; runs O6 up to today without reversal records; stores; books (O1), not as a transfer. The interest added when such an account matures or is closed is always an interest posting, never overdraft interest.
- Ends: stored; refused if not found.

### O83 Post interest on a recurring deposit

- Started by: a person or program.
- Steps: in one unit, reads the account without a lock; notes the known numbers; runs O6 up to today without reversal records; stores; books (O1), not as a transfer. The interest added when such an account matures or is closed is always an interest posting, never overdraft interest.
- Ends: stored; refused if not found.

### O84 Undo a movement of a recurring deposit

- Started by: a person or program.
- Steps: as O27 for a recurring deposit; then updates the instalments.
- Ends: stored; refused with nothing stored.

### O85 Change a movement of a recurring deposit

- Started by: a person or program.
- Steps: as O29 for a recurring deposit; then updates the instalments.
- Ends: stored; refused with nothing stored.

### O86 Undo a movement of a fixed deposit

- Started by: a person or program.
- Steps: none. The request is always refused.
- Ends: refused.

### O87 Change a movement of a fixed deposit

- Started by: a person or program.
- Steps: none. The request is always refused.
- Ends: refused.

### O88 Deposit from a collection sheet

- Started by: a person who submits a collection sheet.
- Steps: for each savings line, O8, for a recurring deposit the steps of O75, not as a transfer. For a recurring deposit activation fees follow in a second batch with the numbers noted anew. For an ordinary savings account a second batch is made as well, with the numbers noted anew after the first; it holds only movements that had no number when they were noted.
- Ends: all stored; refused with all undone.

### O89 Close a matured fixed deposit

- Started by: a person or program.
- Given: account, date, what to do with the money, payment details.
- Steps, in one unit:
  1. Notes the known numbers. Adds maturity interest as an interest posting.
  2. Reinvest: creates a new fixed deposit and takes the balance as O7, not as a transfer.
  3. To savings: O35. Then adds the last withdrawal and its fee to the known numbers and books (O1) with the numbers of step 1, not marked as a transfer.
  4. Pay out: O7, not as a transfer.
  5. Closes and stores. For 2 and 4 there is no booking after O7.
- The interest posting of step 1 is in the batch of O7 if it had no number when O7 noted the numbers. When storage gives it its number could not be settled from the code. The same holds for O90 to O93.
- Ends: closed; refused.

### O90 Close a matured recurring deposit

- Started by: a person or program.
- Steps, in one unit: notes the known numbers; posts maturity interest up to the date; reinvests, transfers to savings (O35) or pays out (O7); closes; stores; books (O1) with the numbers noted at the start. In the transfer case the last withdrawal is added to the known numbers first. In the other cases it is not, so a withdrawal booked by O7 is in the last batch too.
- Ends: closed; refused.

### O91 Close a fixed deposit early

- Started by: a person or program.
- Steps: in one unit: notes the known numbers; works out interest for early closing and adds an interest posting for the difference to what was posted before, which may be negative; then moves the balance to savings (O35), after which the last withdrawal and its fee are added to the known numbers, or pays it out (O7, not as a transfer), after which they are not; closes; stores; books (O1) with the numbers noted at the start, not marked as a transfer. A withdrawal booked by O7 is in the last batch too when it was paid out. An interest posting of zero or less is not booked (O2, O3).
- Ends: closed; refused with nothing stored.

### O92 Close a recurring deposit early

- Started by: a person or program.
- Steps: in one unit: notes the known numbers; works out interest for early closing and adds an interest posting for the difference to what was posted before, which may be negative; then moves the balance to savings (O35), after which the last withdrawal and its fee are added to the known numbers, or pays it out (O7, not as a transfer), after which they are not; closes; stores; books (O1) with the numbers noted at the start, not marked as a transfer. A withdrawal booked by O7 is in the last batch too when it was paid out. An interest posting of zero or less is not booked (O2, O3).
- Ends: closed; refused with nothing stored.

### O93 Handle maturity of a fixed deposit

- Started by: the timetable, or a person who starts the job.
- Steps:
  1. Reads the account without a lock and notes the known numbers. If it has matured, adds maturity interest and sets the state.
  2. If it is told to reinvest or to transfer: notes the numbers again, as a second set. It takes the money (O7, not as a transfer) or transfers it (O35). It stores and books (O1) with the second set, not marked as a transfer; in the transfer case the last withdrawal and its fee are added to the second set first.
  3. For a reinvestment charges activation fees on the new account and puts the money on it (O8).
  4. Stores the matured account and books (O1) with the first set.
- What was booked in step 2 and is not in the first set is in the batch of step 4 as well.
- All accounts run in the one unit of the job's step.
- Ends: stored; a failed account is logged and the job goes on without an error of its own (R15).

### O94 Handle maturity of a recurring deposit

- Started by: the same job as O93.
- Steps: reads the account without a lock and notes the known numbers; if it has matured, adds maturity interest and sets the state; stores; books (O1), not as a transfer.
- Ends: as O93.

### O95 Start a move of a deposit account

- Started by: proposing a client's move.
- Steps: as O58, on a fixed or recurring deposit.
- Ends: as O58.

### O96 Withdraw a move of a deposit account

- Started by: withdrawing the proposal.
- Steps: as O59, on a fixed or recurring deposit.
- Ends: as O59.

### O97 Accept a move of a deposit account

- Started by: accepting the proposal, or proposing and accepting at once.
- Steps: as O60, on a fixed or recurring deposit.
- Ends: as O60.

### O98 Reject a move of a deposit account

- Started by: rejecting the proposal.
- Steps: as O61, on a fixed or recurring deposit.
- Ends: as O61.

### O99 Add a charge to a deposit account

- Started by: a person or program.
- Steps: as O55, on a fixed or recurring deposit.
- Ends: as O55.

### O100 Change a charge of a deposit account

- Started by: a person or program.
- Steps: as O56, on a fixed or recurring deposit.
- Ends: as O56.

### O101 Delete a charge of a deposit account

- Started by: a person or program.
- Steps: as O57, on a fixed or recurring deposit.
- Ends: as O57.

### O102 Pay a charge of a deposit account

- Started by: a person or program.
- Steps: as O50, on a fixed or recurring deposit.
- Ends: as O50.

### O103 Waive a charge of a deposit account

- Started by: a person or program.
- Steps: as O53, on a fixed or recurring deposit. The setting for backdated transactions is not looked at, and nothing is locked.
- Ends: as O53.

### Accounting setup

### O104 Create a savings product

- Started by: a person or program. It gives terms, accounting choice, a ledger account for each name, optionally payment-type and charge lines.
- Steps: in one unit, checks the request; stores the product; for cash and periodic accrual stores a line for each name given, checking the type of the ledger account. A name left out gets no line.
- Ends: stored; refused.

### O105 Create a fixed deposit product

- Started by: a person or program. It gives terms, accounting choice, a ledger account for each name, optionally payment-type and charge lines.
- Steps: in one unit, checks the request; stores the product; for cash and periodic accrual stores a line for each name given, checking the type of the ledger account. A name left out gets no line. No overdraft portfolio control, income from interest or losses written off lines are stored.
- Ends: stored; refused.

### O106 Create a recurring deposit product

- Started by: a person or program. It gives terms, accounting choice, a ledger account for each name, optionally payment-type and charge lines.
- Steps: in one unit, checks the request; stores the product; for cash and periodic accrual stores a line for each name given, checking the type of the ledger account. A name left out gets no line. No overdraft portfolio control, income from interest or losses written off lines are stored.
- Ends: stored; refused.

### O107 Change a savings product

- Started by: a person or program.
- Steps: in one unit, changes the product. If the accounting choice changed, deletes all its account lines and creates new ones. Otherwise changes the lines named in the request, and for payment types and charges makes the list equal to the one given. A changed line applies to every later booking of every account of the product, reversals of older movements included. Entries already made stay.
- Ends: stored; refused, also where a name to be changed has no line (escheat liability is added instead).

### O108 Change a fixed deposit product

- Started by: a person or program.
- Steps: in one unit, changes the product. If the accounting choice changed, deletes all its account lines and creates new ones. Otherwise changes the lines named in the request, and for payment types and charges makes the list equal to the one given. A changed line applies to every later booking of every account of the product, reversals of older movements included. Entries already made stay.
- Ends: stored; refused, also where a name to be changed has no line (escheat liability is added instead).

### O109 Change a recurring deposit product

- Started by: a person or program.
- Steps: in one unit, changes the product. If the accounting choice changed, deletes all its account lines and creates new ones. Otherwise changes the lines named in the request, and for payment types and charges makes the list equal to the one given. A changed line applies to every later booking of every account of the product, reversals of older movements included. Entries already made stay.
- Ends: stored; refused, also where a name to be changed has no line (escheat liability is added instead).

### O110 Delete a savings product

- Started by: a person or program.
- Steps: in one unit, deletes the product. Its account lines are not deleted by this step.
- Ends: deleted; an error from storage where accounts use it.

### O111 Delete a fixed deposit product

- Started by: a person or program.
- Steps: in one unit, deletes the product. Its account lines are not deleted by this step.
- Ends: deleted; an error from storage where accounts use it.

### O112 Delete a recurring deposit product

- Started by: a person or program.
- Steps: in one unit, deletes the product. Its account lines are not deleted by this step.
- Ends: deleted; an error from storage where accounts use it.

### O113 Set an organization activity mapping

- Started by: a person or program.
- Steps: checks that the ledger account is of the type the activity needs; stores the line.
- Ends: stored; refused for the wrong type or a second line for the activity.

### O114 Change an organization activity mapping

- Started by: a person or program.
- Steps: changes ledger account or activity after the same check. Every later booking uses it, reversals of older movements included.
- Ends: stored; refused as O113.

### O115 Remove an organization activity mapping

- Started by: a person or program.
- Steps: deletes the line. Products and open accounts are not looked at.
- Ends: deleted; refused if not found.

### O116 Create a ledger account

- Started by: a person or program, a file import.
- Steps: in one unit, stores the account.
- Ends: stored; refused for a code already used.

### O117 Change or disable a ledger account

- Started by: a person or program.
- Steps: in one unit, stores the change. Disabling is refused while a product uses the account; use by an organization activity is not looked at. Turning it into a header account is refused while it has entries.
- Ends: stored; refused.

### O118 Delete a ledger account

- Started by: a person or program.
- Steps: in one unit, refuses while the account has entries or children; deletes it.
- Ends: deleted; refused.

### O119 Create an accounting closure

- Started by: a person or program.
- Steps: in one unit, refuses a future date and a date before the latest closure of the office; stores it. Movements not yet booked are not looked at.
- Ends: stored; refused.

### O120 Change an accounting closure

- Started by: a person or program.
- Steps: in one unit, changes the comment.
- Ends: stored; refused if not found.

### O121 Remove an accounting closure

- Started by: a person or program.
- Steps: in one unit, refuses while a later closure exists for the office; removes it.
- Ends: removed; refused.

### O122 Change payment types

- Started by: a person or program.
- Steps: stores a new, changed or removed payment type.
- Ends: stored; refused.

### O123 Change system settings

- Started by: a person or program.
- Steps: stores the setting. It applies to operations that read it afterwards.
- Ends: stored; refused.

### Other writers of the ledger

### O124 Manual ledger entry

- Started by: a person or program, a file import.
- Given: office, date, currency, debits and credits, payment details.
- Steps, in one unit: refuses if debits and credits differ, the date is in the future or in a closed period, or a ledger account is disabled or allows no manual entries; stores the entries marked manual, with a transaction text made from time, person and office. Any ledger account that allows manual entries can be used, the savings ones too. The entries name no savings movement.
- Ends: stored; refused.

### O125 Undo a manual ledger entry

- Started by: a person or program.
- Given: transaction text.
- Steps, in one unit: takes the entries with that text that are manual and not reversed; adds opposite entries; marks the old ones reversed and linked. Refuses if the date is in a closed period of the office. Entries of savings movements are not manual and are not taken.
- Ends: stored; refused as not found.

### O126 Opening balances

- Started by: a person or program.
- Steps, in one unit: refuses if any entry exists, in any office, whose transaction has no line on the opening balances account; undoes the office's earlier opening balances; stores the new entries, each with an opposite one on the opening balances account.
- Ends: stored; refused.

### O127 Entries of loans

- Started by: operations on loans, also the loan side of a transfer (O33 to O45).
- Steps: adds entries with accounts of its own area. None names a savings movement.
- Ends: as the operation that started it.

### O128 Entries of shares

- Started by: buying, approving, rejecting and redeeming shares.
- Steps: adds entries with accounts of its own area. None names a savings movement.
- Ends: as the operation that started it.

### O129 Entries of clients

- Started by: charges paid by a client directly, and undoing them.
- Steps: adds entries with accounts of its own area. None names a savings movement.
- Ends: as the operation that started it.

### O130 Entries of tellers

- Started by: giving cash to a cashier or taking it back.
- Steps: adds entries with accounts of its own area. None names a savings movement.
- Ends: as the operation that started it.

### O131 Entries of loan-loss provisions

- Started by: creating or re-creating provision entries.
- Steps: adds entries with accounts of its own area. None names a savings movement.
- Ends: as the operation that started it.

### O132 Entries of loan sales

- Started by: selling a loan to an outside owner or buying it back.
- Steps: adds entries with accounts of its own area. None names a savings movement.
- Ends: as the operation that started it.

### O133 Update running balances of the ledger

- Started by: the timetable, or a person for one office.
- Steps: works out running balances and overwrites them on the entries. Side, amount and account stay.
- Ends: stored.

### Ways around or on top of the above

### O134 Operator-written query on schedule

- Started by: the timetable, or a person who starts the job.
- Steps: runs each stored operator query as an insert into the table that the operator named. The name of the table is not limited in the job. It can therefore name savings movements, entries or account lines.
- Ends: rows added; an error from storage.

### O135 Request handling, approval and repetition

- Started by: every request of a person or program.
- Steps:
  1. Looks for an earlier request with the same action, object and key. If done, answers with its result. If in progress, refuses or waits and tries again.
  2. Records the request in a unit of its own.
  3. Runs the operation in one unit.
  4. If the action needs a second person, undoes the operation and keeps the request as awaiting approval. Approving runs it anew with the stored content.
  5. On a storage conflict the operation is run again, up to three times with growing pauses.
- Ends: done; awaiting approval; failed, with the operation undone.

### O136 Several requests in one

- Started by: a program.
- Steps: runs the requests in order, each in a unit of its own, or all in one unit if asked.
- Ends: each on its own, or all undone at the first failure.

### O137 Import from a file

- Started by: a person who uploads a sheet.
- Steps: makes one request for each row (O10, O11, O14, O73 to O77, O124 and others) and handles it as O135.
- Ends: each row on its own. The result is written back to the sheet.

### O138 Start-up

- Started by: starting the system.
- Steps: brings the database structure up to date, on servers set up to run jobs registers the timetable and clears the running mark of each job it registers. No savings movement is posted or booked, and nothing unfinished is taken up again.
- Ends: running; stopped by a failed database change.

## Identification

### I1 Savings account, by its number

- Used by all operations on an account. None or one. None is refused as not found. For deposits the kind of account is checked too.

### I2 Savings movement to undo, reverse or change

- By movement number and account number. None or one. None is refused.

### I3 Withdrawal fee that belongs to a withdrawal

- By the withdrawal's number plus one and the account. None or one. It is taken only if it is a withdrawal fee that is not reversed. A fee stored under another number is not found.

### I4 Movements to reverse together

- By reference text. One or more. All are taken. The account is not part of the lookup.

### I5 Movements to book

- Used by O1. By comparing the numbers on the account's list with those noted at the start of the operation. None, one or several. All that are new or newly reversed are taken.

### I6 Existing interest posting for a period

- By posting date, among interest postings and overdraft interest movements that are not reversed. None, one or several. The first in the list is taken.

### I7 Withheld tax for a posting

- By date among tax movements not reversed. None, one or several. The first is taken.

### I8 Transfer of a movement

- By movement number in the links, as payer or receiver. None, one or several. Any count above zero means it is a transfer, reversed links included. During O32 to O35 and O44 the link does not exist yet when the movement is booked, and the batch mark is used.

### I9 General ledger account line of a product

- By product number, type savings and account name, without payment type, charge or reason. None: unexpected error. One: taken. Several: an error, as one answer is expected.

### I10 Savings reference line for a payment type

- By product number, type savings, name and payment type. None: the general line is kept. One: taken. Several: an error. For a movement without payment type the lookup is made with an empty payment type. What storage answers then could not be settled from the code.

### I11 Charge line for fee income

- By product, name and charge. None: the general line. One: taken. Several: an error.

### I12 The two ledger accounts of the interest job

- By product number and account name only (2 and 3). None: the movements are posted without entries. One or several: the values of the first returned row of the account. Loan and share products have numbers of their own, which can be the same as that of a savings product, and use the same account name numbers.

### I13 Organization activity line

- By activity. None is refused. One is taken. Storage allows no second.

### I14 Latest accounting closure

- By office, the highest closing date. None: no limit. For O2 and O3 the office is that of the account, not that of the movement.

### I15 New movements of the interest job

- By the random reference text just given. One for each text. A movement not found again gets no entries.

### I16 Accounts for the interest job

- By state active and interest posted up to yesterday or earlier or not at all, in order of number. None or many. All are taken, page by page.

### I17 Hold of a payment-hub transfer

- By account, transfer code and type. None: refused. The first match is taken.

### I18 Transfers of a loan to undo

- By loan number or loan movement numbers, among links not reversed. None, one or many. All are taken.

### I19 Manual entries to undo

- By transaction text, manual and not reversed. Fewer than two are refused. All are taken.

### I20 Earlier request

- By action, object and key. None or one.

## Together

### T1 Two operations on different savings accounts

- Pairs: every pair of O10 to O103 on different accounts, and each with itself on another account.
- Both can be in progress at once. They share only setup, which they read, and the ledger, to which each adds its own entries.

### T2 Two operations on the same account, where both lock it

- Operations that lock: O10, O11, O12, O24, O25, O28, O62, O63, and only while the setting "backdated transactions only after the last interest posting" is on.
- Pairs: every pair among them, and each with itself.
- They cannot both be past the read. The later one waits at reading the account until the earlier one has finished, then goes on. Its reads after that follow the database's rules for what a running unit sees (R1, R2).

### T3 Two operations on the same account, where at least one does not lock it

- Operations that do not lock the account: O13 to O23, O27, O29 to O61, O64 to O103, and those of T2 while the setting is off. O53 locks the movements it reads while the setting is on, after it has read the account without a lock.
- Pairs: every pair of these on one account, each with itself, and each with one of T2.
- Both can be in progress at once: both may read the account, note the known movements, compute and store movements and entries.
- When the account record itself is stored, its change counter is compared. The one that stores later finds it changed and fails. All its movements and entries are undone. A request is then run again from the start, up to three times. A job is not run again by this.
- The comparison is made only where the account record is stored with a change.

### T4 The interest job and any other operation on the same account

- Pairs: O26 with each of O10 to O103.
- Both can be in progress at once. The job reads the account long before it writes, takes no lock when reading, and neither compares nor raises the change counter.
- If the other operation finishes between the job's read and write, the job overwrites the balance summary and the movements it had read with its own figures. It does not know of movements added in between. Its entries follow its own figures.
- If the job writes while the other operation is in progress, the other one's comparison of the change counter finds no change. Whether the database itself then refuses the later write depends on the database (R1, R2).

### T5 The interest job with a second run of itself

- The scheduler marks a job as running and does not start the same job again while the mark is set. If the mark cannot be read after three tries, the job is started.
- Within one run, an account belongs to one thread only. All rows of an account are kept in one part.
- Two servers that share the database share the mark. A server that starts clears the marks of the jobs it registers.

### T6 Other jobs with a second run of themselves

- Pairs: O36 to O38, O49, O51, O52, O70 to O72, O93 and O94, O133 and O134, each with itself.
- Kept apart as in T5.

### T7 Two different jobs

- Pairs: every two different ones of O26, O36 to O38, O49, O51, O52, O70 to O72, O93 and O94, O133, O134.
- Both can be in progress at once. On the same savings account T3 or T4 applies.

### T8 A transfer and an operation on its other account

- Pairs: O32, O35, O45, O89 to O94 with any operation on the payer or the receiver, and with each other, also in the opposite direction.
- Both can be in progress at once. T3 applies to each of the two accounts. If one account fails the comparison, both sides of the transfer are undone.
- Where two such units each wait for a record that the other has written, the database ends one of them.

### T9 Undoing the transfers of a loan and undoing one movement

- Pairs: O45 with O27, O28 and O29 on the same movement.
- O27, O28 and O29 refuse a movement with a link when a person asks. Before the link is stored the movement is not visible to others, as movement and link are stored in one unit.

### T10 Booking and a change of the product's accounts

- Pairs: O1 to O4, and so O10 to O103, with O104 to O112.
- Both can be in progress at once. Nothing keeps them apart.
- Each line of a booking asks for the mapping when it is written. Whether the storage library then answers from records it already holds could not be settled. Whether a change that finishes in between is seen depends on the database (R1, R2). The interest job uses the lines it read with the account page.

### T11 Booking and a change of an organization activity or ledger account

- Pairs: O1 to O4 with O113 to O115 and O116 to O118.
- As T10. O116 to O118 checks for entries and product lines when it runs and does not wait for a booking in progress. Deleting a ledger account that a booking has just used is refused by the database's own links where they exist.

### T12 Booking and an accounting closure

- Pairs: O1 to O3 with O119 to O121.
- Both can be in progress at once. The booking reads the closure once at the start of a batch. The closure does not look at bookings in progress. Both can finish.
- O26 with O119 to O121: the job does not read closures.

### T13 Setup changes with each other

- Pairs: every pair among O104 to O123, and each with itself.
- Both can be in progress at once. For the same activity in O113 to O115 the later one is refused by storage. For the same product, whether the later one fails or overwrites was not traced for every kind of change.

### T14 Booking and other ledger writers

- Pairs: O1 to O3 and O26 with O124 to O132, and those with each other and themselves.
- Both can be in progress at once. Each adds entries of its own. O125 changes manual entries only. Two runs of O125 on the same text can both read the entries before either marks them; nothing in the code keeps them apart.

### T15 Running balances and any ledger writer

- Pairs: O133 with O1 to O3, O26, O124 to O132.
- Both can be in progress at once. O133 changes only running balances. Entries added meanwhile are taken up by a later run.

### T16 Operator queries and everything else

- Pairs: O134 with every other operation.
- Both can be in progress at once. Nothing keeps them apart.

### T17 The same request sent twice

- Pairs: every requested operation with a second run under the same key.
- Kept apart by O135. The later one gets the first result, or is refused or tried again while the first is in progress. Without a key from the sender each request gets a key of its own, and T2 or T3 applies.

### T18 Payment hub, same transfer code

- Pairs: O46, O47 and O48 with each other and themselves on one code.
- Both can be in progress at once. The check for the code is made on what was read. T3 applies to the account.

### T19 Shared steps

- Pairs: O5 to O9 with anything.
- They act on an account that their caller has read, inside the caller's unit. The caller's answer applies.

### T20 Request handling, combined requests, import and start-up

- Pairs: O135 to O137 with each other and any other: the answer is that of the operations they run.
- O138 with any other: requests are served after the start has finished on that server. On a second server that is already running, operations can be in progress during the start of the first.

## Relied on

### R1 The database, units of work

- Source: `fineract-provider/src/main/resources/application.properties` (default isolation, `FINERACT_HIKARI_TRANSACTION_ISOLATION`); `fineract-core/.../commands/service/CommandSourceService.java` (`processCommand` is transactional); `@Transactional` on the savings, transfer and deposit services; `SavingsSchedularInterestPoster.java` (its own level). The documentation of the databases is not in the project and was not read.
- Configurations: MariaDB, MySQL and PostgreSQL. The default level is repeatable read, and it can be changed by an environment value. The interest job asks for read uncommitted. A scheduler's check asks for read committed.
- Promise used: all writes of a unit are kept or none. It is applied to O7, O8, O10 to O103 through the request or their own unit, and to each part of O26.
- Difference: what a unit sees of others' finished changes, and whether a write to a row changed in the meantime is refused, differs between these databases and levels. The project does not state it.
- Not covered: O13, O27 to O31, O54, O58 to O61 and O70 to O72 have no unit of their own and rely on the one of the request or job step. O26 is many units. Steps 1 and 2 of O135 are separate units.

### R2 The change counter of a savings account

- Source: the version field of `SavingsAccount.java`; retry settings `resilience4j.retry.instances.executeCommand.*` and `postInterest.*` in `application.properties`; `SynchronousCommandProcessingService.java`. The storage library is EclipseLink, whose documentation is not in the project.
- Configurations: the same for all databases. Number of tries and pauses can be set (default three tries, one second, doubling).
- Promise used: a store of an account that was changed since it was read is refused. It is applied to T3 and T8.
- Not covered: O26 and O134, which write to storage directly and do not touch the counter; changes that do not touch the account record; a rerun for jobs.

### R3 The lock on a savings account

- Source: `SavingsAccountRepository.java` (`findOneLocked`), `SavingsAccountTransactionRepository.java`, `SavingsAccountAssembler.java`.
- Configurations: only while the setting for backdated transactions is on. Off, no lock is taken.
- Promise used: a second locking read waits. It is applied to the operations named in T2.
- Not covered: all operations that read the account with the setting ignored (T3), and O26.

### R4 The scheduler's running mark

- Source: `SchedularWritePlatformServiceJpaRepositoryImpl.java` (`processJobDetailForExecution`), `SchedulerVetoer.java`.
- Promise used: one run of a job at a time. It is applied to O26, O36 to O38, O49, O51, O52, O70 to O72, O93 and O94, O133, O134.
- Not covered: two different jobs; the case where the mark cannot be read after its tries, in which the job is started; the time after a server has started, as registering the timetable clears the marks (`JobRegisterServiceImpl.java`, `scheduleJob`).

### R5 Unique request key

- Source: `CommandSourceService.java`, the unique key on the request table named there, `SynchronousCommandProcessingService.java`.
- Promise used: a request with the same action, object and key runs once. It is applied to requests of people and programs.
- Not covered: requests without a key from the sender, jobs.

### R6 Numbers given by storage

- Source: `0001_initial_schema.xml` (automatic numbers for movements, entries and mappings).
- Promise used: each movement has its own number. O1 uses it to know what is new and to name the entries. O27 and O29 also take it that a withdrawal fee has the number after its withdrawal.
- Not covered: that numbers of one operation follow each other without a gap or in order. No source was found that promises it.

### R7 Unique lines of account mappings

- Source: `ProductToGLAccountMapping.java` declares product, product type, account name and payment type unique together. In the changelogs under `db/changelog/tenant/parts` no such restriction was found; `0001_initial_schema.xml` creates the table without it and `0160` adds an index on product. For organization activities `0001_initial_schema.xml` makes the activity unique.
- Promise used: at most one line answers in O4.
- Not covered: lines for savings reference without payment type, for which the declaration holds an empty value; O134.

### R8 The product setup is complete

- Source: the checks in the request validation for products and `ProductToGLAccountMappingWritePlatformServiceImpl.java`, `SavingsProductToGLAccountMappingHelper.java`.
- Promise used: every name used by O2 and O3 has a line. It is applied to O4.
- Not covered: names left out of the request; the names that are never stored for fixed and recurring deposits; an accounting change without a new line. No name for interest receivable exists in `AccountingConstants`.

### R9 The organization has set its activities

- Source: `FinancialActivityAccountRepositoryWrapper.java` (refusal when missing), `FinancialActivityAccountWritePlatformServiceImpl.java`.
- Promise used: liability transfer and payable dividends are mapped. It is applied to O2 and O3 for transfers and dividends.
- Not covered: nothing sets them at the start. Without them the operation is refused.

### R10 Callers say whether it is a transfer

- Source: none that promises it. It is set in `AccountTransfersWritePlatformServiceImpl.java` and left unset in the savings, deposit, hub and dividend services.
- Promise used: O1 takes the batch mark for the whole batch.
- Not covered: movements re-created or corrected in the same batch; copies of transfer movements, which have no link; O26, which does not ask.

### R11 The overdrawn part on the movement

- Source: `SavingsAccount.java` (`recalculateDailyBalances`) and, for the job, `SavingsAccountInterestPostingServiceImpl.java`. These are two copies of the same logic.
- Promise used: O2 and O3 take the figure as it is. They do not compute it.
- Not covered: changes to the figure on accounts without interest after booking (O5, step 6); reversal records, which have none.

### R12 Dates and clocks

- Source: business date and tenant date helpers in `DateUtils`; the settings for business dates.
- Promise used: "today" decides which interest periods are posted and refuses future dates.
- Configurations: with business dates switched on, the date is the one the organization sets, otherwise that of the tenant's time zone.
- Not covered: a business date moved while an operation is in progress.

### R13 Random reference texts

- Source: the Java library's random identifiers, used in `SavingsAccountDomainServiceJpa.java` and `SavingsSchedularInterestPoster.java`. Its documentation is not in the project.
- Promise used: no two are the same. It is applied to I4 and I15.
- Not covered: storage does not check it; part `0016` of the changelogs removed that restriction. Copies made by O5 share the text of the original.

### R14 No other writer

- Source: none found.
- Promise used: movements, entries and mappings are written only by the operations above.
- Not covered: O134 and anyone with direct access to the database.

### R15 Batch processing library

- Source: the job configurations beside each job (each names one step and the common transaction manager), `ScheduledJobRunnerConfig.java`. The documentation of Spring Batch is not in the project.
- Promise used: the step of a job is one unit, and an error at its end undoes it. It is applied to O36 to O38, O49, O51, O52, O70 to O72, O93 and O94. The code catches failures of single accounts in O52 and O93 and O94 and lets the step go on. Whether the step can still be kept after such a failure is settled by the framework's rules for a unit inside a unit; the project does not state them.
- Not covered: O26, whose parts run in other threads with units of their own.
