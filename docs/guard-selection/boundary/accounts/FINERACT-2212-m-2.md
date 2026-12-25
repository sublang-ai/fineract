# What the system does around the ledger booking of savings movements

Words used throughout:

- "Movement": one line on a savings account's own statement (H2).
- "Ledger entry": one debit or credit line in the general ledger (H4).
- "Booking": writing ledger entries for movements.
- "Default setting" and "locked setting": the two ways an account is loaded, decided by the organisation's setting on backdated movements (H13).
- "The usual end" of an operation: everything it changed is stored together, or, if any step refuses or fails, nothing it changed is stored. Entries say so where an operation ends differently.

## Held

### H1 Savings account
One account of a client or a group.

- Kind: ordinary savings, fixed deposit, recurring deposit (and a "current" kind that appears as a value only). The kind never changes.
- Status: submitted, approved, active, transfer in progress, transfer on hold, matured, closed, prematurely closed, rejected, withdrawn by applicant.
- Sub-status: none, inactive, dormant, escheat, blocked, credits blocked, debits blocked.
- Product (H5), currency, client or group and through it the branch (office), optional parent of a group-of-individuals arrangement with its own total.
- Interest rate and calculation terms, overdraft allowed or not, overdraft limit, overdraft interest rate, minimum balance terms, withdrawal-fee-on-transfer choice, tax group.
- Summary: balance, totals by kind of movement, "interest posted until" date, last interest calculation date, money on hold.
- A change counter, raised each time the account is saved through the ordinary route.
- Distinct by a generated number; the account number is also unique; an external reference may be present.

### H2 Savings movement
One line of an account's statement. It belongs to one account and records the branch.

- Type: deposit, withdrawal, interest posting, withdrawal fee, annual fee, waived charge, charge payment, dividend payout, accrual, office transfer proposed, office transfer approved, office transfer withdrawn, office transfer rejected, written off, overdraft interest charge, withheld tax, escheat, hold, release.
- Date, amount, payment details (H11) or none, submitted-on date, manual-interest-posting mark, a reference text, tax details, links to charges paid (H12).
- Reversed mark: yes or no. A "reversal record" mark: yes or no, with the number of the movement it reverses.
- Running balance and related daily-balance figures.
- Overdrawn part (H3).
- Distinct by a generated number. The reference text need not be unique. Nothing in storage keeps two movements of the same type, date and amount on an account apart except the number.
- No operation found creates an accrual movement, a written-off movement or an overdraft fee movement on a savings account; the ledger code has branches for them.

### H3 Overdrawn part of a movement
An amount kept on the movement itself, or empty. It is worked out by O1 (or by the nightly equivalent in O16) from the balance before the movement:

- Money in, balance before below zero: the smaller of the amount and the size of the overdraft.
- Money out or hold, balance before below zero: the whole amount.
- Money out (not a hold), balance before zero or more, balance after below zero: the amount by which the balance after is below zero.
- Otherwise nothing.

Reversed movements and reversal records do not take part. A reversal record carries no overdrawn part.

### H4 Ledger entry
One debit or credit line.

- Account it is booked to (H8), branch, currency, side (debit or credit), amount, booking date, submitted-on date, description, reference number.
- Transaction identifier: for a savings movement, "S" followed by the movement's number. The movement's number is also kept as its own link, with the kind of record (savings) and the account's number.
- Manual or produced by the system; reversed mark; link to the entry that reversed it; optional payment details; running balances for the branch and the organisation.
- Distinct by a generated number. Nothing in storage limits how many entries exist for one movement.
- Entries for savings movements are never updated by the savings operations; a reversal is booked as further entries on the opposite sides.

### H5 Savings product and its accounting choice
The product of an account, for each of the three kinds of account. Accounting choice: none, cash, periodic accrual or upfront accrual as values; the savings booking acts on cash and on periodic accrual. Other parts: currency, rates, overdraft terms, charges, dormancy tracking with its three periods. Distinct by a generated number; name and short name unique.

### H6 The product's account map
For one product, which ledger account plays each role. Each line holds: product number, kind of product, role, ledger account, and optionally a payment type or a charge (a charge-off reason exists for loans).

- Roles with cash accounting: savings reference, savings control, interest on savings, income from fees, income from penalties, transfers in suspense, overdraft portfolio control, income from interest, losses written off, escheat liability.
- Additional roles with accrual accounting: fees receivable, penalties receivable, interest payable.
- There is no role named interest receivable for savings products; one exists for loans.
- Overdraft portfolio control, income from interest and losses written off are set up for ordinary savings products and not for fixed or recurring deposit products. Escheat liability is set up only with dormancy tracking.
- A line with a payment type is an override of the savings reference for that payment type. A line with a charge names the income account of that charge.
- Distinct by a generated number. The program's own description of the record names a uniqueness rule over product, kind, role and payment type; the scripts that build the storage contain no such rule.

### H7 The organisation-wide account map
One ledger account per organisation-wide activity: asset transfer, liability transfer, main-vault cash, teller cash, asset fund source, dividends payable, opening balances. One line per activity, kept unique by storage.

### H8 Ledger account
Name, code (unique), type (asset, liability, equity, income, expense), usage (detail or header), enabled or disabled, manual entries allowed or not, parent. Distinct by a generated number.

### H9 Accounting closure
A branch, a closing date, a deleted mark and comments. One per branch and date, kept unique by storage. The latest one for the branch decides which dates may still be booked.

### H10 Account transfer record
A header (from-account and to-account, each savings or loan, with branches and clients, transfer type) and one line per transfer: date, amount, currency, the numbers of the savings movements on each side, the numbers of the loan movements on each side, reversed mark. One savings movement number is not kept unique across lines.

### H11 Payment type and payment details
A payment type has a name, description, cash mark and position. Payment details belong to one movement or loan movement: payment type, account number, cheque number, routing code, receipt number, bank number.

### H12 Charge on a savings account
A charge definition applied to one account: amount, amount paid, waived, outstanding, due date, time it applies (activation, withdrawal, annual, monthly, weekly, on a due date, no activity), penalty or fee, active mark, paid and waived marks. Links from movements to charges carry the amount each movement paid.

### H13 Organisation settings
- "Allow backdated transaction before interest posting". Shipped switched on. On is the default setting: accounts are loaded without a lock and with all movements. Off is the locked setting: some operations load the account row under a lock with only the movements after the interest-posted-until date (H1), also locked. If no interest was ever posted, all movements are loaded and locked.
- "…for a number of days". Shipped switched off. When on, the start of the loaded movements moves back by that many days.
- Reversal records on or off. Shipped off.
- Interest posting at the end of the current period; start month of the financial year; next-day transfer of fixed deposit interest; maker-checker per action; business date.

### H14 Request record
One record per request that changes something: action, entity, request key, state (being processed, processed, failed, awaiting approval, rejected), the request's content and its stored answer. Storage keeps action, entity and key unique together.

### H15 Scheduled job record
Name, timetable, next run time, currently-running mark, mismatch mark, active mark, and run history.

### H16 Standing arrangements that move money
Standing instructions (from-account, to-account, amount or "all dues", timetable, last run date, status, run history); the linked savings account of a fixed or recurring deposit or of a loan; the maturity instruction of a deposit (withdraw, transfer to savings, reinvest, reinvest principal only) and its transfer target; the choice to transfer interest to the linked account; the instalment plan of a recurring deposit.

### H17 The batch of movements handed to booking
Held only while an operation runs. It carries the account's number, product number, branch, currency, whether the product has cash or accrual accounting, whether the operation says "account transfer", and one line per movement: number, branch, type, date, amount, reversed mark, overdrawn part, payment type, charges paid, taxes. It carries nothing that says whether a movement is a reversal record.

### H18 Snapshot of already-known movements
Held only while an operation runs: the numbers of the movements on the account when the operation began, and the numbers of those already reversed then. A movement that has no number yet leaves an empty value in the snapshot, not a number. O3 uses it to decide what is booked.

### H19 Temporary records of the nightly interest job
Held only while the job runs: for each account a copy of its summary and of its movements, the ledger account mapped as savings control and the one mapped as interest on savings, and further pages of accounts read ahead.

## Operations

Entries O1 to O9 are the steps many operations share. Later entries name them.

### O1 Work out balances and overdrawn parts
Started inside most operations on an account, and always before interest is worked out.

1. Order the movements by date, then time of creation, then number. With all movements loaded it starts from zero; in the locked setting it starts from the balance at the interest-posted-until date.
2. For each movement that is neither reversed nor a reversal record, add or subtract it and work out the overdrawn part (H3).
3. For reversed movements and reversal records, set the balance figures to zero.
4. If the movement has not been stored yet, or if no interest terms apply to the account (no rate, and no overdraft rate with overdraft allowed), write the overdrawn part on the movement in place.
5. Otherwise compare with the stored overdrawn part. If equal, keep the movement. If different, mark the stored movement reversed and add a copy with the new overdrawn part (set only when above zero). If reversal records are asked for, add a reversal record too.

It cannot refuse. What it changed is held in memory until the calling operation stores it.

### O2 Work out interest and, where asked, post it
Started inside other operations. Two forms.

*Calculate only*: runs O1, computes interest per posting period, updates the summary. Adds no interest movement, though step 5 of O1 may reverse and copy movements.

*Post*, for each posting period whose posting date is not after the date asked for:

1. Find an unreversed interest posting or overdraft interest charge dated on the posting date.
2. If none, add one: interest zero or more gives an interest posting (an amount of zero included); interest below zero gives an overdraft interest charge with the amount turned positive. Withheld tax may be added.
3. If one is found and its amount equals the new figure, leave it.
4. If one is found and differs, mark it reversed (with a reversal record if asked for), reverse its withheld tax and add a new one.
5. Run O1 again when something was added; update the summary and the interest-posted-until date.

### O3 Collect the movements to book
Started after an operation has stored the account. Given the snapshot H18 and the operation's "account transfer" statement. Walks through the account's movements (only the loaded ones in the locked setting).

- A movement now reversed whose number is not among the previously reversed ones is included as reversed.
- Otherwise, a movement whose number is not in the snapshot is included as not reversed. Reversal records are included this way, without an overdrawn part.
- All others are left out.

Hands H17 to O4 or O5. It does not look at existing ledger entries.

### O4 Book movements of a product with cash accounting
Started by O3's caller, in the same unit of work. Does nothing when the product has neither accounting choice. If the batch says cash, this entry applies.

First, for each line of the batch, the transfer mark is settled: it starts from the operation's statement; while it is "no", the transfer records (H10) are searched for one naming the movement; once "yes", it stays "yes" for all later lines of the batch.

Then for each line in turn:

1. Read the branch's latest closing date (H9). If it is on or after the movement's date, refuse the whole operation.
2. Pick the accounts by movement type. "Part" is the overdrawn part, used when it is above zero; "rest" is amount minus part, booked only when above zero.

| Movement | Debit | Credit |
| --- | --- | --- |
| Deposit marked as account transfer | liability transfer | overdraft control (part), savings control (rest) |
| Other deposit | savings reference | overdraft control (part), savings control (rest) |
| Withdrawal marked as account transfer | overdraft control (part), savings control (rest) | liability transfer |
| Other withdrawal | overdraft control (part), savings control (rest) | savings reference |
| Dividend payout | dividends payable (organisation-wide) | savings control, whole amount |
| Interest posting above zero | interest on savings | overdraft control (part), savings control (rest) |
| Interest posting of zero | nothing | nothing |
| Overdraft interest charge | savings reference, whole amount | income from interest, whole amount |
| Withheld tax | savings control, whole amount | each tax component's account, or savings reference where a component has none |
| Fee or charge deduction | overdraft control (part), savings control (rest) | the charge's own income account, else income from fees or from penalties |
| Office transfer proposed | savings control | transfers in suspense |
| Office transfer approved or withdrawn | transfers in suspense | savings control |
| Written off | losses written off | overdraft control |
| Overdraft fee | savings reference | income from fees |
| Escheat | savings control | escheat liability |
| Hold, release, waived charge, office transfer rejected | nothing | nothing |

3. For each pair, look up the two ledger accounts (I10 to I12), store the debit entry, then store the credit entry. With both a part and a rest there are two pairs, four entries. For a line marked reversed, debit and credit change places.

Without an overdrawn part, deposits and withdrawals book their whole amount to savings control without a test for zero.

Ends: all entries stored with the operation; or refused (closed period, no organisation-wide account for the activity, a charge deduction linked to other than exactly one charge); or stopped by an error when a role has no account and no payment-type override. On refusal or error the calling operation's changes are not stored.

### O5 Book movements of a product with accrual accounting
As O4, used when the batch says accrual and not cash. The transfer mark, the closed-period step, the pairs, the swap for reversed lines and the ends are as in O4. Differences in accounts:

- Interest posting above zero with an overdrawn part: debit interest on savings for both the part and the rest; credit overdraft control (part) and savings control (rest).
- Interest posting above zero without an overdrawn part: debit interest payable; credit savings control.
- Accrual movement above zero: debit interest on savings; credit interest payable.
- Overdraft interest charge: debit savings reference and credit income from interest for the whole amount, as with cash. No receivable is looked up and the overdrawn part is not read.

### O6 Put money into an account
Started by the operations below. Given the account, date, amount, payment details, "account transfer" yes or no, "regular" yes or no.

1. Refuse if the account is blocked or credits are blocked. Refuse a regular deposit where the kind of account does not allow it (fixed deposits do not).
2. Take the snapshot H18.
3. Add the deposit; refuse if the account is not in a state for it, the date is in the future, before activation, or otherwise outside the allowed dates.
4. If the date falls before the last interest posting, post interest again up to today (O2 post); else calculate only.
5. Store the deposit so that it gets its number. In the locked setting store the other loaded movements. Store the account.
6. O3 and then O4 or O5.
7. Announce the deposit to listeners.

Ends: the usual end.

### O7 Take money out of an account
Started by the operations below. Given as O6, plus whether a withdrawal fee applies and whether the balance check may be skipped.

1. Refuse if the account or its debits are blocked, or for a regular withdrawal the kind of account does not allow it.
2. Take the snapshot.
3. Add the withdrawal and, if asked, a withdrawal fee movement; refuse on state, date or lock-in.
4. Post or calculate interest as in O6 step 4.
5. Check that the balance does not fall below what is allowed (overdraft limit, minimum balance, money on hold) unless told to skip.
6. Store the withdrawal, the other movements where the locked setting applies, and the account.
7. O3 and then O4 or O5, with the operation's "account transfer" statement applying to all lines collected, including fees and interest movements.
8. Announce the withdrawal.

Ends: the usual end.

### O8 Store and book after a change of interest
Not an operation a person starts. Operations that post interest without a deposit or withdrawal take the snapshot, post (O2), store, then run O3 and O4 or O5 with "account transfer" stated as no.

### O9 Look up a ledger account for a role
Read by O4 and O5 for each entry pair, afresh each time; nothing is kept between pairs.

1. For organisation-wide activities read H7; refuse if absent.
2. Otherwise read the product's line for the role without payment type or charge.
3. For the savings reference, when the movement has a payment type, read the product's line for the role and that payment type; if found it replaces the first.
4. For charge income, read the product's line for that charge; if found it replaces the line for the role.

Changes nothing.

### O10 Activate a savings account
Started by a person or program; also by O11. Given an activation date.

1. Read the account without a lock; refuse if client or group is not active. Snapshot. Mark active; refuse on wrong state or date.
2. If a minimum opening balance is set, O6 with the opening amount, stated as not an account transfer and not regular. This stores and books it. Take the snapshot again.
3. Pay charges due on activation and recompute interest; refuse if the balance is not allowed.
4. Store the account; book what is new.

Ends: the usual end.

### O11 Activate all accounts of a group arrangement
Started by a person. Runs O10 for each member account in turn inside one unit of work, then marks the parent active. Ends: the usual end for all accounts together.

### O12 Open an active account when a client is activated
Started by client activation or creation with a default savings product. Creates the account, approves it and activates it, runs steps 2 and 3 of O10, stores it and books what is new. Ends together with the client's activation.

### O13 Deposit into a savings account
Started by a person, a program, the self-service channel where offered, a batch request or an import file. Given date, amount, payment type and details.

1. Read the setting H13. Read the account: without a lock in the default setting, locked in the locked setting.
2. Refuse if the client or group is not active or, in the locked setting, the date is before the interest-posted-until date.
3. Store payment details.
4. O6, stated as not an account transfer, regular.
5. If the account belongs to a group arrangement, add the amount to the parent's total.

Ends: the usual end.

### O14 Deposit into several accounts of a group arrangement
Started by a person. Runs O13 for each listed member account in one unit of work. Ends: the usual end for all together.

### O15 Withdraw from a savings account
Started as O13. Reads, checks and payment details as O13; then O7, stated as not an account transfer, regular, with a withdrawal fee where one is set; then the parent's total is reduced. Ends: the usual end.

### O16 Nightly interest posting for all savings accounts
Started by the scheduler or by a person running the job. Given a number of parallel workers and a batch size.

1. Read a page: up to the page size of active accounts of every kind whose generated number is higher than the highest one seen so far, keep those whose interest-posted-until date is empty or not after yesterday, with their movements, summary, and the ledger accounts mapped as savings control and as interest on savings for the product number. No lock. In the locked setting only movements from the interest-posted-until date on are read. The choice of which accounts fill a page names no order; the rows returned are ordered by account number, then movement date and time of creation. An empty page ends the reading. A missing role is held as zero; a missing overdrawn part as zero. Further pages are read ahead, by a parallel worker and by the main one, before earlier pages have been processed.
2. Split a page over the parallel workers. Each worker handles its share as one unit of work of its own.
3. For each account, in memory, do the equivalent of O2 "post" and O1. A changed overdrawn part always marks the old movement reversed and adds a copy. No reversal records are made. Interest below zero gives an overdraft interest charge. An account whose calculation fails with an error marks the share as failed.
4. If the share contains a failed account, or no account in it has a new movement, nothing of that share is stored.
5. Otherwise, for all accounts of the share: overwrite the stored summary by account number, without comparing or raising the change counter; insert the new movements with a random reference text, the overdrawn part included, payment and tax details not; overwrite reversed mark, amount, overdrawn part and balances of existing movements.
6. Read the new movements' numbers back by their reference text.
7. For each new movement of any type, where both mapped accounts are present, insert two ledger entries for its whole amount: credit savings control, debit interest on savings. No entry is made for movements newly marked reversed. The overdrawn part, the product's accounting choice, the branch's closing date and the movement type are not read. The field that says what kind of record the entry belongs to receives the value for the entry's side.

Ends: each share stored whole or not at all. A failing worker is logged; other shares proceed; the job is recorded as finished. Accounts in a share that was not stored stay due for the next run.

### O17 Recalculate interest on one account
Started by a person. Reads the account per the setting; O2 calculate only; stores the account and any movements reversed and copied. No booking is called. Ends: the usual end.

### O18 Post interest on one account now
Started by a person or program. Reads the account per the setting. Acts only when an interest rate is set, or overdraft is allowed with an overdraft rate; otherwise it answers with nothing changed. Snapshot, O2 post up to today, store new movements and account, book (O8). Ends: the usual end.

### O19 Post interest on one account as on a chosen date
Started by a person. Refuses a missing or future date, a date before activation, and a date with later movements on the account. Then as O18 up to the chosen date, the new movement marked as manually posted. Ends: the usual end.

### O20 Reverse one movement
Started by a person or program.

1. Read the account per the setting; read the movement by number and account; refuse if absent, already reversed, part of an account transfer (unless allowed by the caller) or an office transfer movement, if the account's kind disallows it, or if account, client or group is not active.
2. Snapshot. Build a reversal record; mark the movement reversed.
3. Post or calculate interest again, with reversal records asked for.
4. Check the date against the locked setting and the balance.
5. Store the account, the reversal record and the loaded movements. The reversal record itself is not added to the account's list that O3 walks; reversal records made in step 3 are.
6. Book, stated as not an account transfer.

Ends: the usual end.

### O21 Reverse all movements sharing a reference text
As O20, started with "bulk". The movements are all those with the same reference text, looked up across all accounts, and each is marked reversed; interest and booking are done for the named account. Ends: the usual end.

### O22 Undo a movement
Started by a person, by O57 and by O34. Reads the account without a lock whatever the setting. Refuses an absent movement, a date the locked setting does not allow, a movement that is part of an account transfer (unless the caller allows it), an office transfer movement, a kind of account that disallows it, and an account, client or group that is not active. Whether the movement is already reversed is not asked.

1. Snapshot. Mark the movement reversed, and undo what it paid or waived of a charge.
2. If it is a withdrawal, read the movement whose number is one higher on the same account; if it is an unreversed withdrawal fee, mark it reversed.
3. Post or calculate interest again; check the balance; store; book, stated as not an account transfer (O4's own search of transfer records still applies).

Ends: the usual end.

### O23 Change a deposit or withdrawal
Started by a person. Given a new date, amount and payment details. Refuses anything but an unreversed deposit or withdrawal, one that is part of an account transfer, or an account not active.

1. Snapshot. Mark the old movement reversed, and the next-numbered movement on the account if it is an unreversed withdrawal fee.
2. Add a new deposit, or a new withdrawal with a fee where one applies, and store it.
3. Post or calculate interest again; check the balance; store; book.

Ends: the usual end.

### O24 Close a savings account
Started by a person. Reads the account without a lock. Refuses if linked to an active loan or other active account, or, when asked to check, if no unreversed interest posting is dated on the closing date.

1. If "withdraw balance" is chosen and the balance is above zero: O7 for the whole balance, no fee, not an account transfer, with the balance check skipped.
2. Mark closed; refuse if the balance is not zero, the date is not allowed or money is on hold.
3. Store; switch off standing instructions that use the account.

Without step 1 no movement is made. Ends: the usual end.

### O25 Close all accounts of a group arrangement
Started by a person. Runs O24 for each member account in one unit of work. Ends: the usual end for all together.

### O26 Pay a charge on a savings account
Started by a person. Reads the charge with its account. Snapshot; adds a charge payment or fee movement; marks the charge paid by that amount; recomputes interest; checks the balance; stores; books. Ends: the usual end.

### O27 Apply an annual fee on request
Started by a person. While the annual fee's due date is before today: O26's steps for the fee dated on its due date, then move the due date on a year. Ends: the usual end for all years together.

### O28 Annual fee job
Started by the scheduler or a person. Reads all annual fees due, then runs O27 for each. An error for one account is logged and the next is tried; the job is recorded as finished. See R5 for what joins the job's own unit of work.

### O29 Pay due charges job
Started by the scheduler or a person. Reads all charges due. For each, while unpaid and due before today, pays it as O26, dated today. Errors are collected; the job ends as failed if there were any. See R5.

### O30 Waive a charge
Started by a person. Reads the charge and through it the account, whose own row is not locked; in the locked setting its recent movements are read under a lock. Adds a waived-charge movement where one is due; recomputes interest; checks the balance; stores; collects and books what is new. The waived-charge movement itself gives no ledger entries; interest movements and copies made by the recomputation do. Ends: the usual end.

### O31 Add a charge to an account
Started by a person. Adds the charge and stores the account. No movement, no booking.

### O32 Change a charge on an account
Started by a person. Changes amount or dates of a charge not yet active or paid. No movement, no booking.

### O33 Remove a charge from an account
Started by a person. Only before activation. No movement, no booking.

### O34 Inactivate a charge
Started by a person. Reads the charge and through it the account, without a lock. Refuses a charge that does not recur, or one that is due by its next due date. If more has been paid than is due by then, runs O22 on the latest unreversed payment of the charge, and repeats while it is still overpaid; each run stores and books. Then marks the charge inactive. Ends: the usual end for all of it together.

### O35 Hold an amount
Started by a person. Reads the account per the setting; adds a hold movement and raises the money on hold; recalculates daily balances; stores. No booking is called. Ends: the usual end.

### O36 Release a held amount
Started by a person. Reads the hold movement and account per the setting; refuses if already released; adds a release movement linked to the hold; stores. No booking is called.

### O37 Block an account
Started by a person. Reads the account without a lock and sets the sub-status blocked. No movement, no booking.

### O38 Unblock an account
As O37, sets the sub-status back.

### O39 Block credits
As O37 for incoming money.

### O40 Unblock credits
As O39, undone.

### O41 Block debits
As O37 for outgoing money.

### O42 Unblock debits
As O41, undone.

### O43 Mark idle accounts inactive (job step 1)
Started by the scheduler or a person as part of the dormancy job. Reads the numbers of accounts idle long enough. For each: read without a lock, snapshot, set inactive, pay any no-activity charge, recompute, store, book. The first error stops the job.

### O44 Mark inactive accounts dormant (job step 2)
Same job. For each qualifying account sets the sub-status dormant and stores. No movement, no booking.

### O45 Hand dormant balances over (escheat, job step 3)
Same job. For each qualifying account: snapshot, add an escheat movement for the balance, close the account with sub-status escheat, store, book. The first error stops the job.

### O46 Propose an office transfer
Started as part of proposing a client's transfer to another branch, for each activated, not closed savings account. Refuses if the account has movements after the transfer date. Adds an "office transfer proposed" movement for the balance; sets the status to transfer in progress; recalculates; stores; books.

### O47 Withdraw an office transfer
Started as O46. Adds an "office transfer withdrawn" movement for the balance, returns the status to active, stores, books.

### O48 Reject an office transfer
Started as O46. Sets the status to transfer on hold. No movement, no booking.

### O49 Accept an office transfer
Started as O46, also after a direct propose-and-accept. Adds an "office transfer approved" movement recorded at the receiving branch, returns the status to active, may set a new officer, stores, books. All accounts of the client and the client change together.

### O50 Transfer from savings to savings on request
Started by a person, the self-service channel, a batch request.

1. Read the paying account without a lock. O7, stated as an account transfer, regular, with a fee where set for transfers. Its ledger entries are stored here.
2. Read the receiving account without a lock. O6, stated as an account transfer. Its ledger entries are stored here.
3. Refuse if the currencies differ.
4. Store the transfer record naming both movements.

Ends: the usual end for both accounts, the ledger and the record together.

### O51 Transfer from savings to a loan on request
Started as O50. O7 stated as an account transfer; then a loan repayment with its own ledger entries; then the transfer record naming the withdrawal and the loan movement. Ends: the usual end.

### O52 Transfer from a loan to savings on request
Started as O50. A loan refund with its own ledger entries; then O6 stated as an account transfer; then the transfer record. Ends: the usual end.

### O53 Refund an advance loan payment to savings
Started by a person. Refuses an amount above what was paid in advance. Loan refund, O6 stated as an account transfer, transfer record. Ends: the usual end.

### O54 Internal transfer, savings to savings
Not started directly; used by O60, O62, O72, O73, O80, O81, O82, O83 and O84. O7 on the paying account, O6 on the receiving one, both stated as an account transfer, then the transfer record. The caller may hand over accounts it already holds in memory. For interest transfers a setting may move the date on by one day. The currency comparison of O50 is not made here. Ends with its caller.

### O55 Internal transfer, savings to loan
Not started directly; used by O60, O61, O64 to O68. O7 stated as an account transfer; then a repayment, down payment or charge payment on the loan; then the transfer record. Ends with its caller.

### O56 Internal transfer, loan to savings
Not started directly; used by O63. A disbursement or refund on the loan; O6 stated as an account transfer; the transfer record; the group arrangement parent's total where there is one. Ends with its caller. A loan-to-loan request is refused.

### O57 Undo one transfer
Not started directly; used by O58 and O59. For an unreversed transfer record: reverse the loan movement if there is one; run O22 on the paying movement and on the receiving movement, with changing transfers allowed; mark the transfer record reversed. O4 and O5 find the transfer by the record, which is searched regardless of its reversed mark.

### O58 Undo a loan disbursement: undo all its transfers
Started by a person undoing a disbursement. Reads all transfer records of the loan and runs O57 for each, in the unit of work of the undo.

### O59 Reverse a loan refund: undo its transfers
Started by loan operations that reverse refund movements. Reads the transfer records naming those loan movements and runs O57 for each.

### O60 Standing instructions job
Started by the scheduler or a person. Reads due instructions. For each: works out the amount, runs O54 or O55 with the balance check on, writes a history line, and on success sets the last run date. An error for one is collected and recorded in its history; the job ends as failed if there were any. See R5.

### O61 Transfer loan charges from linked savings (job)
Started by the scheduler or a person. Reads loan charges due that are paid by transfer; for each runs O55 as a charge payment. Errors are collected; the job ends as failed if there were any. See R5.

### O62 Transfer deposit interest to linked savings (job)
Started by the scheduler or a person. Reads unreversed interest postings dated after the last withdrawal of active deposits with the transfer-interest choice and a linked account; for each runs O54. Invalid data and insufficient balance are collected and the job then ends as failed; any other error stops it at once.

### O63 Disburse a loan to linked savings
Started by a person or program. O56 with a disbursement, in the unit of work of the loan disbursement.

### O64 Take loan charges due at disbursement from savings
Started with a disbursement, single. For each such charge O55 as a charge payment.

### O65 Take loan charges at a bulk disbursement
Started with a disbursement of several loans. As O64 for each loan.

### O66 Take a loan down payment from savings
Started with a disbursement of a loan with automatic down payment and linked savings. O55 as a down payment.

### O67 Pay a loan charge from linked savings
Started by a person. O55 as a charge payment.

### O68 Recover a loan from guarantors' savings
Started by a person or by loan operations. For each active guarantor funding, O55 from the guarantor's account for its share, with money on hold released by the guarantor process.

### O69 Pay share dividends into savings (job)
Started by the scheduler or a person. For each dividend due: read the savings account without a lock, add a dividend payout through O6's steps, mark the dividend paid. Each dividend asks for its own unit of work; errors are collected and the job then ends as failed. See R5.

### O70 External payment switch: prepare, commit, release
Three separate requests from the switch, each its own unit of work. The account is found by external reference, without a lock.

- *Prepare*, paying side: if no hold exists for the transfer code, add a hold movement for amount plus fees and store. No booking.
- *Commit*: refuse if a withdrawal (or deposit) with the transfer code already exists. Paying side: the hold must exist with the exact total; release it; O7 with the withdrawal fee, stated as **not** an account transfer. Receiving side: O6, stated as not an account transfer. Payment details carry the switch's payment type.
- *Release*: add a release movement for an unreleased hold; refuse if none. No booking.

### O71 Collect savings on a collection sheet
Started by a person entering a meeting's collections. For each savings line with an amount: ordinary savings accounts receive a deposit as O6 (booked), followed by a second collection of new movements which finds none; recurring deposits receive O74's steps. Not stated as an account transfer. Ends together with the rest of the sheet.

### O72 Activate a fixed deposit
Started by a person or an import file.

1. Read without a lock; snapshot; mark active.
2. For the deposit amount plus activation charges: with no linked savings account, O6 stated as not an account transfer; with one, O54 from the linked account.
3. Pay activation charges; post or calculate interest. Take the snapshot again: stored movements are now known; movements without a number yet are not.
4. Work out maturity; check the balance; store; book what is new, stated as not an account transfer.

Ends: the usual end.

### O73 Activate a recurring deposit
As O72 for the opening amount, with the instalment plan and overdue payments worked out. Without a linked account the deposit goes through O74's steps.

### O74 Deposit into a recurring deposit
Started by a person, O71, O73 or an import file. O6 (booked). If activation charges are due they are then paid, stored and booked. The deposit is allotted to instalments; maturity and overdue figures are updated. Ends: the usual end.

### O75 Deposit into an active fixed deposit
Started by a person. Always refused; nothing changes.

### O76 Withdraw from a fixed or recurring deposit
Started by a person. O7, stated as not an account transfer, regular. For a fixed deposit it is always refused; for a recurring deposit it is refused unless its terms allow withdrawals. Payment details stored. Ends: the usual end.

### O77 Recalculate or post interest on a fixed or recurring deposit
Started by a person. *Recalculate*: O2 calculate only, stored, no booking. *Post*: snapshot, O2 post up to today, store, book. Ends: the usual end.

### O78 Undo a movement of a recurring deposit
Started by a person. O57 runs O22, not this, also when the account is a recurring deposit. Refuses if absent or part of a transfer (unless allowed). Mark reversed, repost or recalculate interest, check the balance, redo the instalment allotment, store, book. The same request for a fixed deposit is always refused.

### O79 Change a deposit or withdrawal of a recurring deposit
Started by a person. As O23, with instalments allotted again. The same request for a fixed deposit is always refused.

### O80 Close a matured fixed deposit
Started by a person. Given closing date and what to do with the money.

1. Read without a lock; snapshot; add maturity interest (not stored yet).
2. *Reinvest*: create a new, not yet active deposit application for the balance, with no movement in it; O7 for the whole balance of the old one. *Withdraw*: O7 for the whole balance. *Transfer to savings*: O54 to the chosen account; then the trailing withdrawals are added to the snapshot and what is new since step 1, the maturity interest included, is booked, stated as not an account transfer.
3. Mark closed and store.

In step 2, O7 takes its own snapshot, in which the interest movement has no number yet; O3 inside O7 therefore collects the interest movement together with the withdrawal, and in the transfer branch books it with the mark "account transfer" (the interest rows of the tables do not use that mark). In the reinvest and withdraw branches there is no further booking. Ends: the usual end.

### O81 Apply a fixed deposit's maturity instruction
Started by O85. Steps as O80 with these differences: the reinvested amount may be the principal only; the reinvested deposit is approved and activated at once; the account's status becomes closed for "reinvest all" and "transfer"; and after all branches the account is stored and what is new since the first snapshot is booked. In the transfer branch the trailing withdrawals were added to that snapshot; in the reinvest and withdraw branches the snapshot is as taken at the start, so the collected movements are the interest and the withdrawal. O7 has collected and booked them earlier in the same unit of work.

### O82 Close a matured recurring deposit
Started by a person. Snapshot; maturity interest up to the closing date.

- *Reinvest*: create a new active recurring deposit with an opening deposit movement inside it, build its plan, store it; then O7 for the old balance. No booking call for the new account's opening deposit was found in this operation.
- *Transfer to savings*: O54, then trailing withdrawals join the snapshot.
- *Withdraw*: O7.

Then mark closed, store, and book everything on the old account that is new since the first snapshot, as in O81. Ends: the usual end.

### O83 Close a fixed deposit before maturity
Started by a person. Snapshot; interest to the closing date at the pre-closure terms, which may replace earlier interest postings; then transfer to savings (O54, snapshot extended with trailing withdrawals) or withdraw (O7); mark prematurely closed; store; book everything new since the first snapshot. Ends: the usual end.

### O84 Close a recurring deposit before maturity
As O83. Refused when the deposit has no maturity date.

### O85 Update maturity of fixed and recurring deposits (job)
Started by the scheduler or a person. Reads deposits due. For each, asking for its own unit of work:

1. Read without a lock; snapshot. Set matured and add maturity interest where the date is reached.
2. Fixed deposit now matured with an instruction to reinvest or transfer: O81. For a reinvestment, also pay the new deposit's activation charge and put the money in through O6, stated as not an account transfer (booked).
3. Store; book everything on the account that is new since the snapshot of step 1.

Step 3's snapshot is older than the bookings made inside step 2. An error for one deposit is logged and the next is tried; the job is recorded as finished. See R5.

### O86 Pay, waive or apply charges on a fixed or recurring deposit
Three requests by a person, or the due-charge step. As O26, O30 and O29 for one account: add the movement, recompute, check the balance, store, book. Always read without a lock.

### O87 Office transfer of a fixed or recurring deposit
Propose, withdraw, reject, accept. As O46 to O49 on a deposit account.

### O88 Create a manual journal entry
Started by a person. Given branch, date, currency, debits and credits by ledger account, optionally an accounting rule and payment details. Refuses a future date, a closed period, unequal sums, a disabled account, or one that disallows manual entries. Stores each debit, then each credit, marked manual, with no savings movement number. Any ledger account may be named, the savings control and overdraft accounts included if they allow manual entries.

### O89 Reverse a manual journal entry
Started by a person. Reads unreversed manual entries of one transaction identifier; refuses fewer than two or a closed period; stores opposite entries and marks the originals reversed. System entries for savings movements are not found by it.

### O90 Set opening balances
Started by a person. Reads the opening-balances account (H7); refuses if absent, not equity, or if other entries exist; reverses earlier opening entries and stores new ones.

### O91 Update running balances in the ledger
Started by the scheduler or a person, for all branches or one. Reads entries in order of date and number from the last calculated point and writes only running balances and the calculated mark on them. No unit of work spanning the whole update was found in the code.

### O92 Book loan, share, client charge, provisioning, loan sale and cashier events
Started by operations outside savings. Each writes ledger entries through the same store with identifiers of its own kind. For the loan side of O51 to O53, O55 and O56 the account used opposite the loan is an organisation-wide transfer account. None carries a savings movement number.

### O93 Create a savings, fixed or recurring deposit product
Started by a person. Stores the product, and with an accounting choice other than none the lines of H6: one per role supplied, then payment-type overrides for the savings reference, then charge income lines. Refuses a ledger account that is missing or not of the type the role asks for. Payment-type overrides are not checked for type. Roles left empty get no line. Ends: the usual end.

### O94 Change a product and its account map
Started by a person, for products with accounts too. If the accounting choice changes: delete all lines of the product and create new ones. Otherwise replace the ledger account on lines supplied; refuse where the line for a role does not exist (escheat liability is created instead); bring payment-type and charge lines to match the lists given, an empty list deleting all. Existing ledger entries are not touched. Ends: the usual end.

### O95 Delete a product
Started by a person. Removes the product; storage refuses while accounts refer to it. The lines of H6 are not deleted here.

### O96 Create an organisation-wide account mapping
Started by a person. Refuses a ledger account of the wrong type for the activity; a second line for the same activity is refused by storage.

### O97 Change an organisation-wide account mapping
As O96 on an existing line. Later bookings use the new account; existing entries stay.

### O98 Delete an organisation-wide account mapping
Started by a person. No check on use. Later bookings needing the activity are refused.

### O99 Create, change or delete a ledger account
Started by a person. *Change*: disabling is refused while a product line uses the account; turning detail into header is refused where entries exist; name, code, type and parent may change. *Delete*: refused with children or entries. The savings booking reads neither disabled nor header nor type.

### O100 Create, change or delete an accounting closure
Started by a person. *Create*: refuses a future date, one before the latest closure, or a repeat. *Change*: comments only. *Delete*: only the latest of a branch. The next booking step 1 of O4 reads the result.

### O101 Create, change or delete a payment type
Started by a person. Deletion is refused by storage while payment details or map lines refer to it. The map lines go by the type's number, not its name.

### O102 Change an organisation setting
Started by a person. Takes effect on operations that read the setting afterwards; see H13. No account is touched. Movements loaded in the locked setting are a part of the account only.

### O103 Send several requests in one batch
Started by a program. Runs each contained request as its own request, or all in one enclosing unit of work when asked; then one failure undoes all.

### O104 Import accounts or movements from a file
Started by a person. A background run turns each row into the ordinary request (activate, deposit, withdraw, close and so on) and records an outcome per row. Rows already done stay done.

### O105 Approve a request awaiting a second person
Started by a person. Where the action needs approval, the first submission does the work, undoes it and is kept as awaiting approval. Approval runs the operation anew against what is held then.

### O106 Repeat of a request
Started by the system after a collision (up to three tries in all, with growing waits), or by a caller sending the same request key. A repeated try runs the operation anew from the start. A same-key request finds the request record: processed gives the stored answer; failed gives the stored failure; still being processed is tried again later and then refused.

### O107 Reports, listings and trial balance
Started by people, programs and a job. Read movements, ledger entries and summaries; the trial-balance job stores daily totals in its own record. They change none of H1 to H12.

### O108 Change or remove an account application
Started by a person: submit, change, approve, undo approval, reject, withdraw, delete. Works on accounts not yet active; no movement and no booking. Changing the product decides which map applies later. An active account's settings with regard to overdraft were not found to be changeable through this route.

### O109 Start-up and storage upgrades
On start-up the upgrade scripts run per tenant and jobs are scheduled. Past scripts altered the storage of movements and entries. No start-up step was found that books or repairs entries for savings movements. A job left with its running mark on by a stop is treated as in R8.

### O110 Change an active account's officer, withheld-tax choice or recommended deposit amount
Started by a person, as separate requests: assign or remove the field officer; switch withheld tax on interest on or off; set the recommended instalment of a recurring deposit from a date. Each reads the account without a lock and stores the change. No movement, no booking. The tax choice is read by later runs of O2. Ends: the usual end.

## Identification

### I1 Savings account by number
Found by its generated number, for deposits also by kind. None or one. None: the operation is refused. Used by O10, O13, O15 to O90 where an account is named.

### I2 Savings account by external reference
Used by O70. The lookup expects none or one; none is refused.

### I3 Member accounts of a group arrangement
Found by the arrangement's number: none, one or several; all are taken (O11, O25).

### I4 Movement by number and account
Used by O20 to O23, O78, O79. None or one. None is refused.

### I5 Withdrawal fee belonging to a withdrawal
Found as the movement whose number is exactly one higher on the same account. None or one; taken only if it is an unreversed withdrawal fee. O23 looks for it for deposits too.

### I6 Movements by reference text
O21: none, one or several, on any account; all are taken. O16 reads its own new movements back by the random texts it has just given.

### I7 Existing interest movement for a posting date
O2 and O16: unreversed interest posting or overdraft interest charge dated on the posting date, none, one or several. The first in the account's order is taken.

### I8 Movements to book
O3: by whether the movement's number is absent from the snapshot. None, one or several; all are taken. A reversed movement is taken by absence from the snapshot of reversed ones.

### I9 Whether a movement is an account transfer
By the operation's statement, else by counting transfer records with the movement's number on either side, reversed records and those with a loan on the other side included. Any count above zero is "yes". When the paying or receiving movement is being booked for the first time, its transfer record is not stored yet and the operation's statement alone answers. After the first "yes" in a batch, later movements are not looked up.

### I10 Product line for a role
By product number, kind "savings", role, and no payment type, charge or charge-off reason. The lookup is declared to give one. None: the lookup gives nothing, and unless a payment-type or charge line replaces it the booking stops with an error. Several: the lookup is declared for a single result; the code does not say which it would take. All three kinds of deposit products use the kind "savings".

### I11 Product line for a payment type
By product, kind, role and payment type; only for the savings reference and only when the movement has a payment type. None: the plain line is used. One: it is used. Several: as I10.

### I12 Organisation-wide account
By activity. None is refused, otherwise one.

### I13 Mapped accounts in the nightly job
By product number and role only; the kind of product is not part of the match, so lines of a loan or share product with the same number and role number match too. None gives zero. Several give several rows for the account; the first row met is used.

### I14 Latest closure
By branch, the latest closing date that is not deleted. None: any date may be booked. One is taken.

### I15 Charge behind a fee movement
By the movement's links to charges. Exactly one is required; otherwise the booking is refused.

### I16 Transfer records of a loan or loan movement
O58: records with the loan on either side. O59: records whose paying-side loan movement is one of those given. Only unreversed records are matched; none, one or several; all are undone.

### I17 Due work read by jobs
O16 (accounts due for interest), O28, O29, O43 to O45, O60 to O62, O69, O85: by condition; none, one or several; all are taken. The list is read once at the start (O16: page by page) and each item is read again when its turn comes, except in O16, which works on what the page held.

### I18 Manual entries by transaction identifier
O89: unreversed manual entries only; none, one or several; at least two are required and all are taken.

### I19 Linked savings account
By the deposit or loan it is linked to. None or one. None: the money is treated as coming from outside (O72, O73) or the transfer step is refused.

### I20 Request by key
By action, entity and key: none or one.

### I21 Hold and payment of an external switch transfer
Among the account's movements by transfer code in the payment details and by type; the first match is taken. None: O70 refuses, or in prepare creates one.

## Together

### T1 Ordinary operations on the same account, default setting
Pairs and second runs among O10 to O15, O17 to O27, O30, O34 to O36, O46 to O59, O62 to O74, O76 to O87 where both reach the same account.

Both can be in progress at once; no lock is taken. Each reads the account and works from what it read. When the later one stores the account, the change counter no longer matches, that store fails and everything the later one did, its movements and ledger entries included, is undone. If it came as a request, it is run again from the start, up to three tries. In a job, it is one of the errors of that job's entry. The change counter is compared only if the later one really changes the account's own row; O6 and O7 change its balance and totals.

### T2 The same operations in the locked setting
Among O13, O15, O17 to O21, O35 and O36, the row lock keeps two on the same account apart: the later one waits at its first read of the account until the first has ended, then reads the new state. How long it waits before giving up is set by the database.

O10, O22 to O27, O34, O46 to O59, O62 to O74 and O76 to O87 read without a lock also in this setting. Beside a locking operation, or beside each other, the change counter works as in T1; their store waits while the other holds the row and then fails on the counter. O30 locks recent movements but not the account row.

### T3 Operations that change only sub-status, charges, officer or tax choice
O37 to O42, O44, O48, O110 against each other and against T1's operations: both can be in progress; the change counter lets the first store stand and fails the later one. O31 to O33 change charge records; the counter covers them as far as the account's own row is stored with them; which charge-only changes raise the counter was not established from the code.

### T4 Nightly interest job and any operation on the same account
O16 with O10 to O15, O17 to O27, O30, O34, O35 to O42, O46 to O59, O62 to O74, O76 to O87. Both can be in progress at once. The job takes no lock when it reads and may have read the account's page well before it writes. It neither compares nor raises the change counter.

- If the other operation stores between the job's read and its write, the job then overwrites the summary, the balances, amounts, overdrawn parts and reversed marks of the movements it had read with its own figures. The other's new movements stay.
- If the job stores between the other's read and write, the counter is unchanged and the other operation's store succeeds, writing the values it changed.
- If both write at the same moment, the row held by the first makes the second wait; it then goes on.
- If both find no interest movement for the same posting date, each adds one.

### T5 Nightly interest job with itself
Two runs of the job in one scheduler are kept apart by the running mark (R8): the later start is refused. Within one run the shares of one page do not overlap and the rows of one account stay in one share. Pages start above the highest account number seen; they are read by two threads into one shared queue, and nothing was found that keeps those two from reading the same page.

### T6 Other jobs with a second run of themselves
O28, O29, O43 to O45, O60 to O62, O69, O85, O91: as T5, the later start is refused while the running mark is set.

### T7 Different jobs, or a job and a request, on the same account
O28, O29, O43, O45, O60 to O62, O69, O85 with each other and with T1's operations: both can be in progress; the running mark is per job. The change counter decides as in T1. The job keeps its changes unfinished until its unit of work ends (R5), so a request on an account the job has already changed waits when storing, and then fails on the counter and is tried again.

### T8 Two transfers in opposite directions
O50 or O54 twice between the same two accounts. Both can be in progress. Each stores its paying account first and the receiving one second. The database ends one of two that wait for each other; that one is undone. Whether that failure leads to a new try depends on how it is reported (R7).

### T9 Reversing or changing the same movement twice
O20, O21, O22, O23, O78, O79 on one movement, in any pair, and with O57: both can be in progress in the default setting. The counter fails the later store. A later run that starts after the first ended finds the movement reversed: O20, O21, O23 and O79 refuse. O22 and O78 do not ask: they mark it reversed once more and recompute; as its number is among the previously reversed ones, O3 does not collect it again.

O21 also marks movements of other accounts reversed. Those accounts' counters are not part of that operation's check on the named account.

### T10 Booking and a change of the product's account map
O4, O5 with O94, O95. Both can be in progress; no lock. The booking reads each line as it needs it. Where the database shows each read the latest finished state, pairs of one batch before and after the change's end can use different accounts; where it shows one state for the whole unit of work, all use the state at its first read (R2). While O94 has not ended, its deleted and new lines are not visible to the booking.

### T11 Booking and a change of the organisation-wide map
O4, O5 with O96 to O98: as T10.

### T12 Booking and a closure
O4, O5, O88 with O100. Both can be in progress; the booking reads the latest closing date once per movement and holds nothing afterwards. A closure stored after that read and before the booking ends does not stop it. The closure does not look for bookings in progress.

### T13 Booking and a change of ledger account
O4, O5, O16, O88 with O99. Both can be in progress. Disabling or retyping has no effect on O4, O5 and O16. Deletion while entries are being stored: storage keeps an entry from pointing to an account that is gone; whichever comes later fails.

### T14 Booking and a change of the product's accounting choice, or a setting
O3 with O94, and all with O102. The accounting choice is read with the account's product when the account is read; settings when the operation reads them. An operation in progress goes on with what it read. The nightly job reads neither accounting choice nor change of it after its page was read.

### T15 Bookings of different accounts of one product
O4, O5 with themselves for different accounts: at once, each adding its own entries. They share no row they change.

### T16 Running balances and bookings
O91 with every operation that adds entries: at once. O91 writes only running balances of entries it sees; entries added meanwhile are left for a later run. Two runs started by job are kept apart (T6); a run by request beside a job is not kept apart by anything found.

### T17 Transfer record and booking of its movements
O50 to O56 with O20, O22, O23 on one of the movements: the movements and the transfer record become visible together when the transfer ends, so another operation sees neither or both. Within the transfer the bookings come before the record.

### T18 Same external switch transfer sent twice
O70 commit or prepare with itself: both can be in progress; each looks for the code among the movements it read. The change counter fails the later store; the later run then finds the code.

### T19 Same request key twice
O106 with any request: storage admits one record per action, entity and key; the later is answered as in O106. Two requests with different keys, or none, are two operations (T1). Without a key given by the caller the system makes one, different each time.

### T20 Batch with an enclosing unit of work
O103 in that form with any: as the contained operations, but what it holds and has changed stays unfinished until the whole batch ends.

### T21 Set-up changes with themselves
O93 to O101 in pairs on the same record: at once, no lock found; the later write stands. Unique names, codes, activities, and closure dates are kept by storage, which fails the later one. For lines of H6 storage keeps no uniqueness: two changes at once that each add a line for the same role or payment type leave both.

### T22 Manual entries, opening balances and other ledger events
O88 to O90 and O92 with O4, O5 and O16: at once; each adds its own entries. O89 twice on one manual entry: both can read it as unreversed; nothing found keeps the two apart beyond the database's row waiting.

### T23 Readers
O107, O9 and O3's searches with everything: at once; they see finished changes, except the nightly job's own reads during its writing step, which ask to see unfinished changes too.

### T24 Account applications and active operations
O108 with O10 to O12 on one account: at once; the change counter fails the later store. With operations needing an active account there is no overlap, since those refuse an account that is not active.

### T25 Import, approval and repeat
O104, O105 and O106 run ordinary operations; the entries above apply to what they run. Rows of one import file run one after another.

## Relied on

### R1 All-or-nothing storage of one operation
- Source: the transaction annotations on the services, `SynchronousCommandProcessingService.java` and `CommandSourceService.java` (fineract-core, `commands/service`), `JPAConfig.java`. The promise itself is that of the MariaDB, MySQL and PostgreSQL documentation, not in the project.
- Configurations: MariaDB 11.4 and PostgreSQL 16.1 in `config/docker/compose/mariadb.yml` and `postgresql.yml`; the README names MariaDB, MySQL and PostgreSQL. The same promise for each. For MariaDB and MySQL it depends on the InnoDB storage engine.
- Promise and use: what is written in one transaction is stored whole or not at all. Applied to O10 to O90, with the movement, the account, the transfer record and the ledger entries in the same transaction.
- Not covered: the answer kept on the request record, stored after the work's own transaction has ended; O16 as a whole (one transaction per share); O91; files of O104 (one per row). The services behind O43 to O45 carry no transaction of their own and have only the job step's.

### R2 What a transaction sees of others
- Source: none found in the project for tenant databases. `application.properties` line 377 sets repeatable read, but for the connection pool of the tenant directory; `DataSourcePerTenantServiceFactory.java` creates each tenant's pool without setting a level, so the database's default applies. The defaults are stated in the MariaDB, MySQL (repeatable read) and PostgreSQL (read committed) manuals, not in the project.
- Configurations: they differ. Repeatable read on MariaDB and MySQL: ordinary reads show one state from the first read on, locking reads and writes act on the latest. Read committed on PostgreSQL: each statement sees the latest finished state.
- Use: O4 step 1, O9, and every unlocked read. `SavingsSchedularInterestPoster.java` asks for read uncommitted for its writing step (PostgreSQL treats that as read committed). The request record is stored under repeatable read.
- Not covered: neither level stops two transactions that each read the absence of a row from each adding one (I7, I10, I21), nor two that write from earlier reads without a counter (T4).

### R3 The account's change counter
- Source: the version field in `SavingsAccount.java`; the promise is that of the Jakarta Persistence specification and EclipseLink, not in the project.
- Configurations: the same for every database.
- Promise and use: storing an account whose row changed since it was read fails. Applied to every store of the account through the ordinary route, T1 to T3, T7, T9, T18.
- Not covered: O16, which updates the row by direct statements without the counter; movements of other accounts changed in O21; map lines, closures, transfer records and ledger entries, which carry no counter; an operation that leaves the account row unchanged.

### R4 Row locks in the locked setting
- Source: the pessimistic write lock on the queries in `SavingsAccountRepository.java` and `SavingsAccountTransactionRepository.java`; the setting read in `ConfigurationDomainServiceJpa.java` and shipped value in changelog part 0002.
- Configurations: only with the backdated-movements setting switched off. The databases differ in what a locking read by range covers: with MariaDB and MySQL under repeatable read, also the gaps between rows; with PostgreSQL, the rows found only. Waiting time limits are database settings; none is set in the project files read.
- Use: O13, O15, O17 to O21, O35, O36, and movements only in O30.
- Not covered: the shipped setting; all operations named in T2 as reading without a lock; O16.

### R5 The job step's own transaction and those that join it
- Source: the job configurations build each step with the shared transaction manager; `ScheduledJobRunnerConfig.java` and `ExtendedJpaTransactionManager.java`. Joining behaviour is stated in the Spring Framework and Spring Batch documentation, not in the project.
- Configurations: the same for every database.
- Promise and use: a service that asks for a transaction joins one already open. O28, O29, O43 to O45, O60 to O62, O69 and O85 call services per account inside the step's transaction. By the framework's documentation, an error leaving a joined service marks the shared transaction as one that can only be undone, although the job code catches the error and goes on.
- Not covered: which accounts' changes are then kept in practice was not established by running it. O16's workers run on threads of their own, outside the step's transaction.

### R6 One physical unit across the services an operation calls
- Source: default transaction attributes on the services; no separate requirement of a new transaction was found on the savings, transfer or ledger services.
- Promise and use: O6, O7, O50 to O59 and the booking join their caller's transaction.
- Not covered: the storing of the request record, which is a transaction of its own by design.

### R7 New tries after a collision
- Source: `application.properties` lines 432 to 453 and the retry annotations on request processing and on nightly interest per account.
- Configurations: three tries, one second, doubling; each value can be changed by an environment variable.
- Promise and use: a request that ends with a concurrency failure, a change-counter failure or "still being processed" is run again. Applied to operations that arrive as requests. The interest calculation of one account in O16 is tried again on the first two.
- Not covered: other failures; jobs other than O16; the reading of the page in O16, which is not repeated; requests after the third try, which end as failed.

### R8 One run of a job at a time
- Source: `JobRegisterServiceImpl.java` (job set as not concurrent), `SchedulerVetoer.java` and `SchedularWritePlatformServiceJpaRepositoryImpl.java` (running mark under a lock); `application.properties` 438 to 441 for its tries. The non-concurrent promise is Quartz's, in its documentation.
- Configurations: the running mark is in the database and so is common to several servers; the non-concurrent flag holds within one scheduler. A server may be configured not to run jobs.
- Promise and use: a job marked as running is not started again. Applied to all jobs.
- Not covered: different jobs; the fall-back after three failed attempts to read the mark, which lets the job start; a mark left by a stopped server.

### R9 One record per request key
- Source: changelog part 0061 (unique over action, entity and key) and `SynchronousCommandProcessingService.java`.
- Configurations: the same for every database.
- Promise and use: a second request with the same key does not run the work again once the first is recorded as processed. Applied to everything started by request.
- Not covered: requests without a caller's key, which get a random one; jobs and internal calls; the time between the end of the work's transaction and the storing of the answer.

### R10 Generated numbers
- Source: identity columns in changelog 0001; the promise is the database's.
- Promise and use: each movement and entry gets a number no other has. O3, I4 and the ledger identifier "S" plus number rest on it.
- Not covered: that numbers follow without gaps. I5 takes the fee to be the number after the withdrawal; numbers handed out to other transactions at the same time can fall between, and MariaDB clusters may step by more than one. The project states nothing on this.

### R11 Random reference texts
- Source: Java's random identifiers, documented by Java.
- Promise and use: practically never repeated. O16 finds its new movements by them; O21 finds related movements by them.
- Not covered: storage does not keep them unique. Some movements are created without one.

### R12 Uniqueness and references kept by storage
- Source: changelog 0001 for activities (line 106), closures (line 5285), names and codes, and references from entries to ledger account, branch and movement.
- Configurations: the same for every database.
- Promise and use: O95, O96, O99, O100, O101 and T21.
- Not covered: map lines per role. `ProductToGLAccountMapping.java` names a constraint "financial_action"; no changelog creates it. Map lines refer to the ledger account and product by number, with references found only to charge and payment type. Entries per movement and transfer records per movement are not limited.

### R13 Accounts of the right type behind each role
- Source: `SavingsProductToGLAccountMappingHelper.java`, `ProductToGLAccountMappingHelper.java`, and the organisation-wide mapping service: each checks the ledger account's type when the map is set.
- Promise and use: at the time of O93, O94, O96, O97 the account has the type of the role. O4, O5 and O16 use what the map names.
- Not covered: payment-type overrides; a later change of a ledger account's type (O99); overlap of roles, since two roles may name the same ledger account; roles left unmapped.

### R14 The caller's statement that a movement is an account transfer
- Source: none beyond the code. `AccountTransfersWritePlatformServiceImpl.java` always states it; every other caller states "no".
- Promise and use: O4 and O5 take it for all lines of a batch, before the transfer record exists.
- Not covered: movements booked again later by another operation, which go by the transfer record (I9); lines of the batch that are not themselves the transfer, which share the mark.

### R15 The snapshot taken by the caller
- Source: none beyond the code of the services that call the booking.
- Promise and use: O3 books what the snapshot does not name, and nothing else decides whether a movement was booked before.
- Not covered: the booking itself has no memory of entries already made for a movement. Movements stored without a booking call (O17, O77 recalculate, the opening deposit in O82) are in the next operation's snapshot. O80 to O85 use snapshots taken before other bookings in the same operation.

### R16 The product number standing for one kind of product in the nightly read
- Source: none found.
- Use: I13, in O16.
- Not covered: product numbers are generated separately for savings, loan and share products.

### R17 The business date and clock
- Source: the business-date setting and its jobs; the tenant's time zone.
- Promise and use: "today" in O2, O16 to O29, O85; the closed-period comparison uses the movement's own date.
- Not covered: a change of the business date while an operation runs. An operation asks for the date as it goes.

### R18 No other writer of the records
- Source: none found.
- Use: the application takes the database to be changed by its own operations. Writers found inside it that reach ledger entries without the shared booking of O4 and O5: O16 (direct statements), O88 to O90, O91 (running balances), O92.
- Not covered: direct changes to the database by administrators, reports or extensions.

### R19 Amounts and rounding
- Source: storage columns with 19 digits, 6 of them after the point (changelog 0001), and the currency's decimal places in the money handling of the program.
- Promise and use: part plus rest equals the movement's amount, as the rest is worked out by subtraction in O4 and O5.
- Not covered: nothing found compares the sum of the entries with the movement after storing them.
