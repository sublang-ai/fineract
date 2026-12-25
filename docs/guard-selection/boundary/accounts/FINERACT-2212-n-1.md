# Booking of savings movements to the ledger

This account describes what the code does today around the booking of interest postings, deposits, withdrawals and overdraft interest charges.

Words used throughout:

- A "movement" is one recorded transaction on a savings, fixed deposit or recurring deposit account.
- The "overdrawn part" is the amount a movement holds as its share below zero.
- "Limited loading" is the mode in which an account is loaded with only its recent movements and is locked for the whole unit of work [H14].
- A "booking list" is the set of movements an operation hands to accounting [H15].
- A "unit of work" is one database transaction.

## Held

### H1 Savings account

- Parts: id, account number, client or group, product, currency, deposit kind (savings, fixed deposit, recurring deposit, current), status, sub-status, activation date, blocks on debits, credits or both, whether overdraft is allowed and its limit, interest rates, minimum balance, totals of its movements with the account balance, date up to which interest is posted, amount held for guarantees, amount held by hold movements, a change counter.
- Status values that matter here: submitted, approved, active, transfer in progress, transfer on hold, matured, closed. Sub-status values: none, inactive, dormant, escheat, and the block values.
- The account's office is the office of its client, or of its group where it has no client.
- One account differs from another by its id. The change counter goes up when the account row is saved through the ordinary route.

### H2 Savings movement

- Parts: id, account, office, payment detail (may be empty), type, date, amount, reversed mark, reversal mark, id of the movement it reverses, balance after it, overdrawn part [H3], end date and number of days of its balance, submitted date, created and changed stamps, manual mark, reference number, reason, lien mark, links to charges paid, tax lines.
- Types: deposit, withdrawal, interest posting, withdrawal fee, annual fee, waived charge, charge payment, dividend payout, accrual, client transfer started, approved, withdrawn and rejected, written off, overdraft interest charge, withheld tax, escheat, amount hold, amount release.
- Credits are deposit, interest posting and dividend payout. Debits are withdrawal, withdrawal fee, annual fee, charge payment, overdraft interest charge and withheld tax.
- One movement differs from another by its id. The reference number is not unique in storage. Several movements may share one, and some carry none.
- A movement gets its id when it is saved. Until then its id is empty.
- No code was found that creates an accrual movement or a written off movement on a savings account.

### H3 Overdrawn part of a movement

- An amount kept on the movement. It may be empty.
- It is worked out from the balance before the movement and the balance after it [O1, O2].
- Accounting treats an empty or zero value as "no overdrawn part".

### H4 Reversed mark and reversal movement

- A movement is undone by setting its reversed mark. Its amount and overdrawn part stay as they were.
- A reversal movement is a separate movement with the reversal mark set, the reversed mark not set, the id of the original, and the original's type, date, amount, office, payment detail and reference number. It holds no overdrawn part and no tax lines.
- Reversal movements are made only by some operations [O3, O11, O12, O22], according to a setting or always.

### H5 Payment detail

- Parts: payment type, account number, check number, routing code, receipt number, bank number.
- It is kept on the movement. A movement without one has no payment type for accounting.

### H6 Savings product

- Parts used here: id, currency, accounting rule, deposit kind, whether overdraft is allowed, dormancy settings.
- Accounting rule values: none, cash, accrual (periodic). Accrual (upfront) exists as a value; it is not a choice for savings products in the mapping steps read.
- One product differs from another by its id. Savings, fixed deposit and recurring deposit products share one set of ids.
- A movement keeps no copy of the rule. The rule is read from the product when the booking list is made.

### H7 Product account mapping

- A record that says which ledger account a product uses for one purpose.
- Parts: product id, kind of product (loan, savings, shares and others), purpose number, ledger account, and optionally payment type, charge or charge-off reason.
- Purposes for savings under cash: savings reference (1), savings control (2), interest on savings (3), income from fees (4), income from penalties (5), transfers in suspense (10), overdraft portfolio control (11), income from interest (12), losses written off (13), escheat liability (14).
- Accrual has the same and adds fees receivable (15), penalties receivable (16) and interest payable (17).
- There is no purpose for interest receivable on savings.
- The purpose numbers of loan and share products overlap those of savings.
- One mapping differs from another by its id. The program's own declaration calls the combination of product, kind, purpose and payment type unique. No matching rule was found in the database schema files.
- A mapping without payment type, charge and charge-off reason is the product's core mapping for that purpose.

### H8 Organization activity mapping

- A record that says which ledger account the organization uses for one activity.
- Activities: asset transfer (100), cash at main vault (101), cash at teller (102), fund source (103), liability transfer (200), payable dividends (201), opening balances contra (300).
- One activity has at most one mapping.

### H9 Ledger account

- Parts: id, name, code, type (asset, liability, equity, income, expense), use (detail or header), disabled mark, whether manual entries are allowed, parent.
- One differs from another by its id. The code is also unique.

### H10 Journal entry

- Parts: id, office, ledger account, currency, side (debit or credit), amount with six decimals, entry date, transaction number, savings movement id, account id, kind of record it belongs to, manual mark, reversed mark, reversing entry, payment detail, description, submitted date, running balances and a mark that says they are computed.
- For a savings movement the transaction number is "S" followed by the movement id.
- One entry differs from another by its id. No rule in storage limits how many entries one movement may have.
- No code was found that deletes an entry, or that changes the amount, side or ledger account of an existing one.

### H11 Accounting closure

- Parts: office, closing date, comment.
- One office has at most one closure per date.

### H12 Account transfer record

- Parts: the paying account and movement, the receiving account and movement (savings or loan), date, amount, reversed mark, kind of transfer.
- A savings movement counts as part of an account transfer when a transfer record names its id on either side. The reversed mark of the transfer record is not looked at.

### H13 Charge on a savings account

- Parts: charge, amount, amount paid, waived and outstanding, due date, due rule (on activation, on withdrawal, yearly, monthly, weekly, specified date, no activity), penalty or fee, active mark.
- Each payment links the charge to the movement that paid it.

### H14 Settings

- "Allow backdated transaction before interest posting". Shipped as enabled. Limited loading is used when it is disabled.
- "Allow backdated transaction before interest posting date for days". Shipped as disabled with 0 days.
- "Post reversal transactions for reversed transactions". Shipped as disabled.
- "Interest posting at the end of the current period". Shipped as disabled.
- Beginning month of the financial year, business date, rounding mode.

### H15 Booking list (in memory only)

- Parts: account, product, office, currency, whether the product uses cash or accrual, one account transfer mark for the whole list, and the chosen movements.
- For each movement: id, office, type, reversed mark, date, amount, overdrawn part, payment type, charges paid, tax lines.
- The reversal mark and the id of the original are not in the list.
- It is lost if the operation stops.

### H16 Account as read by the scheduled interest run (in memory only)

- Parts: a copy of the account, its movements, its charges and tax lines, its office, and two ledger account ids: savings control and interest on savings. An id is 0 where no mapping was read.
- It does not hold ledger accounts for overdraft portfolio control, interest payable or income from interest.
- It is a separate copy per read. The change counter of the account is not used when it is written back.

### H17 Standing instruction

- Parts: paying and receiving account, amount or "loan dues", schedule, validity, priority, last run date, and one history line per run.

### H18 Request record and job record

- The request record holds who asked, what was asked, an idempotency key, a status and the answer. Action, kind of record and key together are unique.
- The job record holds the schedule, next run time and a "currently running" mark.

## Operations

### O1 Work out balances and overdrawn parts, account in working form

- Started by: interest calculation and posting, waiving a charge, inactivity charges, escheat and other steps that change movements.
- Given: the account with its loaded movements and an opening balance. The opening balance is zero, or under limited loading the balance described in I18.
- Steps, for each movement in order of date, creation time and id:
  1. A reversed movement or a reversal movement has its balance fields cleared and is passed over.
  2. For a credit, or an amount release, with a balance below zero, the overdrawn part is the smaller of the amount and the shortfall.
  3. For a debit, or an amount hold, with a balance below zero, the overdrawn part is the whole amount.
  4. The balance is moved by the amount and kept on the movement.
  5. If the overdrawn part is still zero, the new balance is below zero and the movement is not a hold, the overdrawn part becomes the amount by which the new balance is below zero.
  6. If the account has no interest to compute, or the movement has no id yet, the overdrawn part is written onto the movement in place.
  7. Otherwise, if the value differs from the recorded one, the movement is marked reversed and a copy with the new overdrawn part is added. Where reversal movements are asked for, one is added too. Links to paid charges are copied for charge movements. Tax lines are not copied.
- Types that are neither debit nor credit, such as client transfer, escheat and waiver movements, do not move the balance here. A hold and a release do.
- Ends: the account in memory holds the new values. The caller saves and books, or not.

### O2 Work out balances and overdrawn parts, scheduled form

- Started by: scheduled interest posting [O4].
- Given: the copy of the account [H16].
- Steps are those of O1 with these differences:
  1. Step 5 applies to holds as well.
  2. A movement without an id gets the new overdrawn part only when that is above zero.
  3. Any other movement, whether or not the account has interest to compute, is marked reversed and copied when the value differs from the recorded one.
  4. No reversal movements are made.
- Ends: the copy in memory holds the new values.

### O3 Post interest on an account, working form

- Started by: O11, O12, O18, O20, O21, O22, O26 and the operations on deposit accounts.
- Given: a date up to which to post, whether posting is at period end, an optional "as on" date, whether to make reversal movements.
- Steps:
  1. Balances and overdrawn parts are worked out [O1] and interest is computed per posting period.
  2. For each period whose posting date is not after the given date, the first unreversed interest posting or overdraft interest charge on that date is looked up.
  3. If there is none, a movement is added: an interest posting for interest of zero or more, an overdraft interest charge for the opposite amount when interest is below zero.
  4. If there is one with another amount, it is marked reversed, a reversal movement is added where asked, tax withheld on that date is undone, and a new movement is added.
  5. Withheld tax is added where the account and product call for it.
  6. If anything changed, balances and overdrawn parts are worked out again [O1].
  7. The totals of the account are updated.
- Ends: the account in memory holds the result. Fixed and recurring deposits stop at the maturity date.

### O4 Post interest on an account, scheduled form

- Started by: the scheduled run [O43].
- Given: the copy of the account [H16].
- Steps are those of O3, using O2 for the balances, with no reversal movements. Nothing is written to storage here. The step is tried again on a lock or concurrency failure.
- Ends: the copy holds changed and new movements, or an error is returned for this account.

### O5 Choose the movements to book

- Started by: every operation that books through accounting.
- Given: the account, two sets of ids noted earlier in the operation (all movements, and those already reversed), and the account transfer mark.
- Steps:
  1. The product's accounting rule, the currency and the office of the account are read.
  2. Each loaded movement is looked at. It is chosen if it is reversed and its id is not in the noted reversed set, or if its id is not in the noted set of all movements.
  3. Its values are copied as they are now.
- A movement that was unsaved when the ids were noted was noted with an empty id. If it has been saved since, it has an id that is not in the set.
- Reversal movements that belong to the account's own list are chosen like other new movements, with the reversed mark not set.
- Under limited loading only the loaded recent movements are looked at.
- Ends: a booking list, which may be empty.

### O6 Hand a booking list to accounting

- Started by: O5, inside the caller's unit of work.
- Steps:
  1. If the product's rule is neither cash nor accrual, nothing more happens.
  2. For each movement, if the account transfer mark is not set, transfer records are searched for the movement's id. A match sets the mark. The mark then stays set for the later movements of the same list.
  3. The cash route [O7] is taken for cash, the accrual route [O8] otherwise.
- Ends: entries are written, or an error undoes the caller's unit of work.

### O7 Book a list under cash

- Given: the booking list.
- Steps: the latest closure of the account's office is read once. Then for each movement, the movement is refused if the closing date is on or after its date, and otherwise the first line that fits is used:

| Movement | Debit | Credit | Amount |
| --- | --- | --- | --- |
| Withdrawal with overdrawn part | overdraft portfolio control | liability transfer if a transfer, else savings reference | overdrawn part |
| the same, rest above zero | savings control | as above | the rest |
| Deposit with overdrawn part | liability transfer if a transfer, else savings reference | overdraft portfolio control | overdrawn part |
| the same, rest above zero | as above | savings control | the rest |
| Deposit | liability transfer if a transfer, else savings reference | savings control | whole |
| Dividend payout | payable dividends | savings control | whole |
| Withdrawal | savings control | liability transfer if a transfer, else savings reference | whole |
| Escheat | savings control | escheat liability | whole |
| Interest posting with overdrawn part, amount above zero | interest on savings | overdraft portfolio control | overdrawn part |
| the same, rest above zero | interest on savings | savings control | the rest |
| Interest posting, amount above zero | interest on savings | savings control | whole |
| Withheld tax | savings control | account of each tax line, else savings reference | whole on the debit side, per line on the credit side |
| Fee or charge payment | overdraft portfolio control and savings control, split by the overdrawn part | income from penalties or fees, or the charge's own account | whole |
| Client transfer started | savings control | transfers in suspense | whole |
| Client transfer withdrawn or approved | transfers in suspense | savings control | whole |
| Overdraft interest charge | savings reference | income from interest | whole |
| Written off | losses written off | overdraft portfolio control | whole |

- The overdrawn part is not read for the overdraft interest charge, dividend payout, withheld tax, escheat and client transfers.
- If the movement is marked reversed, debit and credit change places.
- Holds, releases, waivers, rejected client transfers and accruals match no line and get no entry.
- A fee or charge payment is refused if it does not have exactly one paid charge.
- Ends: entries for every movement, or an error at one of them. Entries already written for earlier movements in the list belong to the same unit of work.

### O8 Book a list under accrual

- The steps and lines are those of O7 with these differences:
  1. An interest posting with an overdrawn part debits interest on savings for both parts.
  2. An interest posting without an overdrawn part debits interest payable and credits savings control.
  3. An accrual movement with an amount above zero debits interest on savings and credits interest payable.
- The overdraft interest charge debits savings reference and credits income from interest for the whole amount, as under cash.

### O9 Find the ledger account for one side

- Given: product id, a purpose or activity number, and the payment type.
- Steps:
  1. If the number is that of an organization activity, that activity's mapping is read. If there is none, the booking is refused as not found.
  2. Otherwise the product's core mapping for that purpose is read, for the savings kind of product.
  3. For savings reference, the mapping for the movement's payment type is read too and is used where found.
- Ends: a ledger account. If no core or payment type mapping exists, the step fails with an unexpected error. The disabled mark of the ledger account is not read here.

### O10 Write a debit and a credit

- Given: office, currency, two purposes, product, payment type, account id, movement id, date, amount, reversed mark.
- Steps: both ledger accounts are found [O9]; the debit entry is saved; the credit entry is saved. Each save is sent to the database at once. The entries name the movement and are marked as not manual. They hold no payment detail.
- The step does not look for entries already written for the movement.
- Ends: two entries, or an error that undoes the unit of work.

### O11 Record a deposit (shared step)

- Started by: O13 to O17, O21, account transfers, commitments from other institutions, dividend payout and deposit accounts.
- Given: the loaded account, date, amount, payment detail, account transfer mark, whether it is a regular request, whether limited loading is on.
- Steps:
  1. Refused if the account or its credits are blocked, or if a regular request is not allowed on this kind of account.
  2. The ids of all movements and of reversed movements are noted.
  3. The deposit is added. Refused if the account is not active, or the date is in the future, before activation, before a client transfer, or under limited loading before the allowed date.
  4. If the date is before the last posted interest period, interest is posted [O3]. Otherwise interest and balances are worked out [O1]. Reversal movements follow the setting [H14].
  5. The deposit is saved. Under limited loading the other loaded movements are saved too. The account is saved.
  6. The booking list is made and booked [O5, O6]. It holds the deposit and any movement added or newly reversed in step 4, all with the caller's account transfer mark.
  7. Listeners are told.
- Ends: everything in the unit of work, or an error that undoes it.

### O12 Record a withdrawal (shared step)

- Started by: O15, O21, O23, account transfers, commitments from other institutions and deposit accounts.
- Given: as O11, plus whether to take the withdrawal fee and whether the balance check may be skipped.
- Steps:
  1. Refused if the account or its debits are blocked, or a regular request is not allowed on this kind of account.
  2. The ids are noted.
  3. The withdrawal fee is added first where due, then the withdrawal. Refusals are those of O11 and the lock-in period.
  4. Interest is posted [O3] or worked out [O1] as in O11.
  5. The balance is checked against zero, the overdraft limit, the minimum balance and amounts on hold. Refused if it falls short.
  6. The withdrawal, the other movements and the account are saved.
  7. The booking list is made and booked [O5, O6] with the caller's account transfer mark. It holds the withdrawal, the fee and any movement changed in step 4.
  8. Listeners are told.
- Ends: as O11.

### O13 Deposit into a savings account

- Started by: a person or another program by request; an imported sheet.
- Steps: the account is loaded, with a lock under limited loading; the payment detail is saved; the date is checked; O11 runs with the account transfer mark not set; a group parent balance and a note are saved where given.
- Ends: as O11.

### O14 Deposit into a group of linked savings accounts

- Started by: a request for a parent account.
- Steps: O13 for each child account in one unit of work.
- Ends: all deposits recorded and booked, or none.

### O15 Withdraw from a savings account

- Started by: a request; an imported sheet.
- Steps: the payment detail is saved before the account is loaded; O12 runs with the withdrawal fee and the account transfer mark not set; parent balance and note are saved where given.
- Ends: as O12.

### O16 Activate a savings account

- Started by: a request.
- Steps:
  1. The whole account is loaded without a lock and the ids are noted.
  2. The status is set to active.
  3. If there is an opening balance, O11 records it and books it. The ids are then noted again.
  4. Activation charges are taken. The balance is checked. The account is saved.
  5. Movements not in the noted ids are booked.
- Ends: active account with its movements booked, or an error that undoes it.

### O17 Open and activate a savings account with a client

- Started by: creating or activating a client with a default savings product.
- Steps: a new account is built, approved and activated; an opening amount is recorded by O11; activation charges are taken; the account is saved; remaining new movements are booked.
- Ends: as O16.

### O18 Post interest on request

- Started by: a request, for today or as on a named date.
- Given: an "as on" date is refused if missing, before activation, before the last movement or in the future.
- Steps: the account is loaded, with a lock under limited loading; if neither the interest rate nor the overdraft interest rate is above zero, nothing changes; ids are noted; O3 runs without reversal movements; new movements and the account are saved; the list is booked with the account transfer mark not set.
- Ends: interest movements recorded and booked, or an error that undoes them.

### O19 Calculate interest on request

- Started by: a request.
- Steps: the account is loaded; O1 runs and interest totals are worked out; the account is saved. Movements that O1 marked reversed and copied are saved with it.
- Nothing is handed to accounting.
- Ends: saved account, or an error.

### O20 Undo a movement

- Started by: a request; undoing an account transfer [O47]; inactivating a charge [O29].
- Steps:
  1. The account is loaded without a lock. The ids are noted.
  2. Refused if the movement is not found, is part of an account transfer (unless the caller allows it), is of a type that cannot be changed, is already reversed, is before the allowed date or a client transfer, or if the account is not active.
  3. The movement is marked reversed. The payment or waiver of its charge is taken back.
  4. If the movement with the next id is an unreversed withdrawal fee on the same account, it is undone too.
  5. Interest is posted [O3] or worked out [O1], without reversal movements.
  6. The balance is checked. The account is saved.
  7. The list is booked with the account transfer mark not set. Transfer records are searched by movement id in O6.
- Ends: the movement is marked reversed and booked with sides changed, or an error undoes all.

### O21 Change the amount or date of a deposit or withdrawal

- Started by: a request.
- Steps: the movement is read first; refused if it is of any other type, reversed or part of an account transfer; the whole account is then loaded without a lock and the ids are noted; refused if the account is not active; a new payment detail is saved; the old movement is marked reversed, with its withdrawal fee as in O20; a new deposit or withdrawal is added and saved; interest is posted or worked out; the balance is checked; the account is saved; the list is booked.
- Ends: old movement reversed and new one recorded, both booked, or an error.

### O22 Reverse a movement with a reversal movement

- Started by: a request, for one movement or for all movements that share its reference number.
- Steps:
  1. The account is loaded and the movement is looked up. Refused as in O20.
  2. For a bulk request, all movements with the same reference number are read. The search is not limited to the account.
  3. The ids are noted.
  4. For each movement, a reversal movement is built from it, then it is marked reversed.
  5. Interest is posted or worked out, always with reversal movements. The balance is checked.
  6. The account, the reversal movements from step 4 and the loaded movements are saved.
  7. The list is booked from the account's own movements, with the account transfer mark not set.
- The reversal movements of step 4 are saved on their own and are not in the account's own list at step 7. Those made in step 5 are in it.
- Ends: as O20, with extra reversal movements.

### O23 Close a savings account

- Started by: a request.
- Steps: refused if the account is linked to an active loan, or if asked to check that interest is posted and it is not; if asked to withdraw the balance, O12 records it with a payment detail; the account is closed; refused if the balance is not zero or later movements exist; standing instructions of the account are disabled.
- Ends: closed account, with the withdrawal booked by O12.

### O24 Close a group of linked savings accounts

- Started by: a request for the parent. O23 runs for each child in one unit of work.

### O25 Take the annual fee

- Started by: a request; the scheduled fee run, once per due charge.
- Steps: while the charge's due date is before today, O26 records a payment for that date.
- Ends: one payment movement per due date. In the scheduled run an error for one charge is logged and the run goes on.

### O26 Pay a charge

- Started by: a request; O25; O27.
- Steps: the account is reached through the charge; by request, holidays and non-working days are refused according to settings; the ids are noted; a payment movement is added and linked to the charge; interest is posted or worked out; the balance is checked; the account is saved; the list is booked.
- Ends: payment recorded and booked, or an error.

### O27 Pay due charges by schedule

- Started by: the scheduled charge run, once per due charge.
- Steps: O26 repeats while the charge is due. Errors are collected. The run ends as failed if there were any.

### O28 Waive a charge

- Started by: a request.
- Steps: the charge is read and the account is reached through it; the movements are loaded; ids are noted; a waiver movement is added; interest is posted or worked out; the balance is checked; the account is saved; the list is booked. The waiver itself matches no line in O7 or O8.
- Ends: waiver saved, with any re-recorded movements booked.

### O29 Inactivate a charge

- Started by: a request.
- Steps: refused for a charge that does not repeat, or one that is due. While the charge is paid beyond its next due date, its last payment is undone through O20. The charge is then marked inactive.

### O30 Add, change or remove a charge on an account

- Started by: a request. Only the charge is changed. No movement is made and nothing is booked.

### O31 Hold an amount

- Started by: a request.
- Steps: the account is loaded, with a lock under limited loading; the hold is refused if it is not allowed or the balance is too low without the lien option; a hold movement is saved with its balance; the held total is raised.
- Nothing is booked. O1 and O2 count a hold as taking the balance down.

### O32 Release a held amount

- Started by: a request.
- Steps: the hold movement is read, then the account is loaded, with a lock under limited loading; a release movement is saved; the hold is linked to it; the held total is lowered. Nothing is booked.

### O33 Block or unblock an account, its credits or its debits

- Started by: a request. Only the sub-status is changed.

### O34 Start a client transfer to another office

- Started by: proposing the transfer of a client, once per active savings account of the client.
- Steps: ids are noted; a "transfer started" movement for the balance is added; the status becomes "transfer in progress"; balances are worked out [O1]; the account is saved; the list is booked.

### O35 Withdraw a client transfer

- Started by: withdrawing the proposal. The steps are those of O34 with a "transfer withdrawn" movement, and the status becomes active.

### O36 Accept a client transfer

- Started by: accepting the proposal, or a proposal with acceptance in one request.
- The steps are those of O34 with a "transfer approved" movement, and the status becomes active. The client's office is changed after its accounts are done.

### O37 Reject a client transfer

- Started by: rejecting the proposal. Only the status changes, to "transfer on hold". Nothing is booked.

### O38 Mark an account inactive

- Started by: the scheduled dormancy run.
- Steps: the account is loaded without a lock; ids are noted; each active "no activity" charge is paid; balances are worked out; the account is saved; the list is booked.
- The run has no separate handling per account. An error stops the run.

### O39 Mark an account dormant

- Started by: the same run. Only the sub-status changes.

### O40 Escheat an account

- Started by: the same run.
- Steps: ids are noted; the status becomes closed; an escheat movement for the whole balance is added if that is above zero; balances are worked out; the account is saved; the list is booked.

### O41 Change whether tax is withheld

- Started by: a request. Only the account's setting changes.

### O42 Read a page of accounts for the scheduled interest run

- Started by: the interest job, before the first page and while pages are being worked on.
- Given: page size, the highest account id read so far.
- Steps: active accounts of any deposit kind with a higher id are read together with their movements, charges, tax lines and two ledger account ids. Accounts with interest posted up to a date after yesterday are left out. Under limited loading only movements from the last posted date on are read.
- The two ledger account ids come from mappings found by product id and purpose numbers 2 and 3. The kind of product is not part of that search. For each account the first row read is used.
- The office of an account is taken from its first movement.
- Ends: copies in memory [H16]. A later change to an account is not seen in a copy already read.

### O43 Post interest for a batch by schedule

- Started by: the interest job. It splits a page over several workers. No account is split between two workers.
- Steps, per worker, in one unit of work of its own:
  1. O4 runs for each account. An error is kept and the next account is tried.
  2. If any account had an error, nothing is written for the whole batch.
  3. Each new movement gets a random reference number.
  4. If there is at least one new movement in the batch: account totals are overwritten by account id; new movements are inserted with their overdrawn part and without payment detail, tax lines or charge links; every other movement in the copies has its reversed mark, amount, overdrawn part and balances overwritten by id.
  5. The new movements are read back by reference number to learn their ids.
  6. For each new movement, whatever its type, one credit to savings control and one debit to interest on savings are inserted for the whole amount. This is done when both ledger account ids are above 0.
- Step 6 does not use the overdrawn part, the accounting rule, the payment type or the closures. It does not test for a zero amount. Overdraft interest charges, withheld tax and re-recorded movements are among the new movements it covers.
- For a movement newly marked reversed in step 4, no entry is written.
- In these entries the field for the kind of record holds the number of the side (credit or debit).
- Ends: all changes of the batch, or none. An error in a worker is logged. The job itself ends as finished.

### O44 Transfer between two savings accounts on request

- Started by: a request.
- Steps, in one unit of work:
  1. The paying account is loaded. O12 records and books the withdrawal, with the account transfer mark set.
  2. The receiving account is loaded. O11 records and books the deposit, with the mark set.
  3. Refused if the two currencies differ.
  4. The transfer record is saved with both movement ids.
- Movements that O11 and O12 add or reverse beside the main one, such as fees, interest postings and re-recorded movements, are booked with the same mark. The transfer record names only the withdrawal and the deposit.
- Ends: all of it, or none.

### O45 Transfer from savings to a loan on request

- As O44: O12 with the mark set, then a loan repayment, then the transfer record.

### O46 Transfer from a loan to savings on request

- As O44: a refund on the loan, then O11 with the mark set, then the transfer record.

### O47 Undo account transfers

- Started by: undoing or changing loan transactions, or undoing a disbursement. Three entry points select the transfer records: by loan, by loan transaction, or all of a loan.
- Steps: for each record, each savings side is undone through O20 with permission to undo a transfer; the record is marked reversed.
- Movements re-recorded since by O1 have ids that the transfer record does not hold.

### O48 Transfer between savings accounts for another operation

- Started by: O53, O54, O63, O64, O71 to O75.
- Steps: as O44 without the currency check. For an interest transfer date rule, the date may be taken as the day after. Accounts already loaded by the caller are used as they are.

### O49 Transfer from savings to a loan for another operation

- Started by: O53, O55, O56, O57.
- Steps: O12 with the mark set, then a charge payment, down payment or repayment on the loan, then the transfer record.

### O50 Transfer from a loan to savings for another operation

- Started by: O57.
- Steps: a disbursement or refund on the loan, then O11 with the mark set, then the transfer record. A group parent balance is updated where there is one.

### O51 Refund a loan by transfer to savings

- Started by: a request.
- Steps: a refund on the loan, then O11 with the mark set, then the transfer record.

### O52 Transfer between two loans

- Started by: loan top-up. No savings movement is made.

### O53 Run standing instructions

- Started by: a schedule.
- Steps: active instructions are read; for each one due with an amount above zero, O48, O49 or O50 runs on the business date; an error is caught; a history line with success or failure is written; the last run date is updated on success.
- Ends: failed if any instruction had an error.

### O54 Transfer deposit interest to savings

- Started by: a schedule.
- Steps: for each deposit with interest to be moved, O48 runs. Validation and balance errors are collected; other errors stop the run. Ends as failed if there were any.

### O55 Pay loan charges from savings

- Started by: a schedule.
- Steps: for each due loan charge set to be paid from savings, O49 runs. Errors are collected. Ends as failed if there were any.

### O56 Recover a loan from guarantors

- Started by: a request on a loan. For each active guarantee, O49 moves the remaining amount from the guarantor's savings account.

### O57 Loan events that move money to or from savings

- Started by: disbursing a loan to savings, paying charges at disbursement, a down payment, paying a loan charge from savings.
- Steps: O49 or O50 within the loan's unit of work.

### O58 Prepare a payment for another institution

- Started by: another institution's program.
- Steps: for the paying side, refused if the balance is too low or an amount is already held for the transfer; a hold movement is added and saved. For the receiving side only checks are made. Nothing is booked.

### O59 Commit an outgoing payment to another institution

- Started by: another institution's program.
- Steps: refused if a movement for this transfer exists already, if no hold is found, or if the amounts differ; the hold is released where not yet done; O12 records the withdrawal with the account transfer mark not set.

### O60 Commit an incoming payment from another institution

- Started by: another institution's program.
- Steps: refused if a movement for this transfer exists already; O11 records the deposit with the account transfer mark not set.

### O61 Release a prepared payment

- Started by: another institution's program. The hold is looked up and a release movement is saved. Nothing is booked.

### O62 Pay a share dividend into savings

- Started by: a schedule, once per dividend.
- Steps: the account is loaded; O11 runs with the dividend payout type and the account transfer mark not set; the dividend is marked paid.
- Its overdrawn part is recorded. The booking lines for a dividend payout use the whole amount.
- Errors are collected. The run ends as failed if there were any.

### O63 Activate a fixed deposit

- Started by: a request.
- Steps:
  1. The account is loaded without a lock and the ids are noted. The status becomes active.
  2. The opening amount plus activation charges is deposited by O11 with the mark not set, or moved from a linked savings account by O48.
  3. Activation charges are paid. Interest is posted or worked out.
  4. The ids are noted again. Movements from step 3 that are not saved yet are noted with an empty id.
  5. Maturity amounts are worked out; the balance is checked; the account is saved.
  6. The list is booked. Movements from step 3 now have ids.
- Ends: active deposit with its movements booked, or an error.

### O64 Activate a recurring deposit

- Started by: a request.
- Steps: as O63, but the ids are noted again right after the deposit or transfer, the installment schedule is made, and then interest is posted or worked out.

### O65 Deposit into a recurring deposit

- Started by: a request; a collection sheet; an imported sheet.
- Steps: O11 records and books the deposit; if activation charges are due, the ids are noted, the charges are taken, the account is saved and the new movements are booked; the installments and maturity amounts are updated.

### O66 Withdraw from a fixed or recurring deposit

- Started by: a request. O12 runs with the withdrawal fee and with the account transfer mark not set. O12 refuses kinds that do not allow a regular withdrawal.

### O67 Post interest on a fixed or recurring deposit on request

- Steps: loaded without a lock; ids noted; O3 with its stop at maturity; saved; booked.

### O68 Calculate interest on a fixed or recurring deposit on request

- Steps: loaded; interest and balances worked out; saved. Nothing is booked.

### O69 Undo a movement of a recurring deposit

- Started by: a request; O47 reaches savings accounts through O20 instead.
- Steps: as O20 without the search for a following withdrawal fee.

### O70 Change the amount or date of a movement of a recurring deposit

- Steps: as O21 for a deposit or withdrawal of a recurring deposit.

### O71 Close a matured fixed deposit

- Started by: a request.
- Steps:
  1. The ids are noted. Maturity interest is added as an interest posting; one with another amount is marked reversed and replaced.
  2. For reinvestment, a new deposit account is saved and O12 records a withdrawal of the balance. O12 notes ids of its own at its start and books all movements that are not among them.
  3. For a transfer to savings, O48 moves the balance. The withdrawal and fee movements at the end of the account's list are then added to the noted ids, and the list is booked with the ids from step 1.
  4. For a plain withdrawal, O12 records it, as in step 2.
  5. The account is closed and saved.
- The interest posting of step 1 is not saved when O12 notes its ids. It is saved before O12 makes its booking list. In a transfer it is also not among the ids used for the list in step 3.
- Ends: closed deposit, or an error.

### O72 Apply maturity instructions to a fixed deposit

- Started by: O76.
- Steps: as O71, with reinvestment of the principal alone or of principal and interest. In every branch a booking list is made at the end with the ids noted at the start. In the transfer branch the last withdrawal and fee movements have been added to those ids. In the other branches they have not.

### O73 Close a matured recurring deposit

- Started by: a request.
- Steps: as O72. For reinvestment, the new recurring deposit is also given a schedule and activated.

### O74 Close a fixed deposit before maturity

- Started by: a request.
- Steps: the ids are noted; the interest due under the early closure rate less the interest already posted is added as one interest posting when it is not zero; its sign is not tested; then a transfer [O48] or a withdrawal [O12]; the account is closed and saved; a booking list is made with the ids noted at the start, as in O72.

### O75 Close a recurring deposit before maturity

- Steps: as O74. Refused if there is no maturity date.

### O76 Update deposits that reach maturity

- Started by: a schedule, once per deposit.
- Steps:
  1. The account is loaded without a lock and the ids are noted.
  2. If the maturity date is not in the future, the status becomes matured and maturity interest is added.
  3. For a fixed deposit with maturity instructions, O72 runs. For a reinvested deposit, activation charges are taken on the new account and O11 records its opening amount.
  4. The account is saved. A booking list is made with the ids noted in step 1.
- An error for one deposit is logged and the run goes on.

### O77 Pay a charge on a fixed or recurring deposit

- Started by: a request; O78. Steps as O26, without a lock.

### O78 Pay due charges of a fixed or recurring deposit

- Steps: O77 repeats while the charge is due.

### O79 Waive a charge on a fixed or recurring deposit

- Steps: as O28.

### O80 Client transfer of a fixed or recurring deposit

- Started by: the client transfer steps. Start, withdraw, reject and accept exist for deposit accounts with the steps of O34 to O37.

### O81 Deposit from a collection sheet

- Started by: a saved collection sheet, once per savings line.
- Steps: a recurring deposit goes through O65. A savings or current account goes through O11; the ids are then noted and a second, empty booking list is handed over.
- An error for one line is caught and nothing is reported for it.

### O82 Requests on fixed deposits that are always refused

- A separate deposit, an undo and a change of a movement are refused for fixed deposits.

### O83 Import movements from a sheet

- Started by: an uploaded sheet of savings or deposit movements. Each row is sent as an ordinary deposit or withdrawal request [O13, O15, O65, O66].

### O84 Create a savings, fixed deposit or recurring deposit product

- Started by: a request. There is one operation for each of the three kinds.
- Steps: the product is saved. For cash and accrual a core mapping is saved for each purpose given, then those for payment types and charges. Overdraft portfolio control, income from interest and losses written off are not made for fixed and recurring deposits. Escheat liability is made only where dormancy tracking is on. Each ledger account must exist and have the expected type. For payment types any ledger account type is taken.
- Ends: product with mappings, or a refusal.

### O85 Change a product and its mappings

- Started by: a request. There is one operation for each of the three kinds.
- Steps:
  1. The product is changed.
  2. If the accounting rule changed, all mappings of the product are deleted and new ones made from the request.
  3. Otherwise each given purpose has its ledger account replaced in place. A purpose with no mapping is refused as not found. Mappings for payment types and charges are added, changed and removed to match the request.
  4. The product is saved.
- Movements and entries already recorded are not changed.

### O86 Delete a product

- Started by: a request. The product row is deleted. The code read does not touch its mappings.

### O87 Create an organization activity mapping

- Started by: a request. The ledger account must have the type the activity asks for. A second mapping for an activity is refused.

### O88 Change an organization activity mapping

- Started by: a request. The ledger account, the activity or both are replaced. The type is checked again.

### O89 Delete an organization activity mapping

- Started by: a request. No check is made of whether it is in use.

### O90 Create or change a ledger account

- Started by: a request. Disabling is refused while a product mapping names the account. Activity mappings are not looked at. The type can be changed. A change to header is refused when entries exist.

### O91 Delete a ledger account

- Started by: a request. Refused if it has children or entries. The database refuses it where an activity mapping names it. Product mappings are not looked at.

### O92 Close the books of an office

- Started by: a request. Refused for a future date, a date not after the latest closure, or a second closure on the same date.

### O93 Change the comment of a closure

- Started by: a request. The date is not changed.

### O94 Delete a closure

- Started by: a request. Refused if the office has a later closure.

### O95 Delete a payment type

- Started by: a request. Refused by the database when a mapping names it.

### O96 Change a setting

- Started by: a request. The kept copy of the setting's value is dropped and the new value is saved. Operations read settings by name through that kept copy.

### O97 Write a manual journal entry

- Started by: a request. Debits must equal credits, the date must not be in the future or closed, the ledger accounts must be enabled and allow manual entries. Entries are marked manual and name no savings movement. Any detail ledger account that allows it can be used, savings control included.

### O98 Reverse a manual journal entry

- Started by: a request with a transaction number. Unreversed manual entries with that number are read, opposite entries are written under a new number, and the originals are marked reversed. Entries booked from savings movements are not manual and are not matched.

### O99 Set opening balances

- Started by: a request for an office and currency. Refused if other entries exist. Earlier opening entries are reversed and new ones written against the contra account.

### O100 Entries written for other kinds of records

- Loans, provisioning, shares, client charges, loan asset transfers and teller cash all write entries of their own. They name no savings movement. They use the same ledger accounts and activity mappings where configured so. The other side of an account transfer to or from a loan is among them.

### O101 Update running balances of entries

- Started by: a schedule; a request.
- Steps: the earliest entry whose balances are not computed is found; earlier balances are read; entries from that date on have their running balances and their computed mark overwritten in groups of up to 1000. A request for one office does not set the computed mark.
- Amount, side and ledger account are not changed.

### O102 Take in a request

- Started by: every request named above.
- Steps: the idempotency key is looked up; a known key is answered from the record or refused; the request record is saved in a unit of work of its own; the operation runs in one unit of work; the outcome is saved.
- Where approval by a second person is required, the operation runs and is undone, and runs again on approval.
- On a lock or concurrency failure the whole operation is tried again, three times in all by default.

### O103 Start a scheduled job

- Started by: the clock; a person.
- Steps: the job record is read with a lock; the run is refused if the job is marked as running, or, when started by the clock, if its next run time is still ahead or the scheduler is suspended; otherwise it is marked as running. The mark is cleared at the end and at start-up.

### O104 Activate a group of linked savings accounts

- Started by: a request for a parent account.
- Steps: O16 runs for each child account in one unit of work; the parent is marked active once all children are done.
- Ends: all activated, or none.

## Identification

### I1 Account of a request

- By its id, for deposit accounts also by deposit kind. None: refused as not found. One: taken.

### I2 Movement of a request

- By its id and account. None: refused as not found. One: taken.

### I3 Withdrawal fee to undo with a withdrawal

- By the id that follows the withdrawal's id, on the same account, where it is an unreversed withdrawal fee. None: nothing more is undone. One: taken.

### I4 Movements of a bulk reversal

- By reference number alone. None, one or several, on any account. All are taken.

### I5 New movements of the scheduled run

- By the random reference numbers just written. Several may be asked for at once. Each is matched to the in-memory movement with the same reference number. If two shared one, the last read would be used. A movement with no match gets no entries.

### I6 Existing movements in the scheduled run

- By id, as read earlier. If the row still exists it is overwritten.

### I7 Existing interest posting for a date

- By date and type among the loaded movements, unreversed only. None: a new movement is added. Several: the first is taken. Both an interest posting and an overdraft interest charge match.

### I8 Movements to book

- By comparing ids with those noted earlier [O5]. None, one or several. All are taken.

### I9 Whether a movement is part of an account transfer

- By counting transfer records with the movement id on either savings side. Any number above zero means yes.

### I10 Transfer records to undo

- By loan, or by loan transaction ids, unreversed. None, one or several. All are taken.

### I11 Core mapping of a product

- By product id, savings kind and purpose number, with no payment type, charge or charge-off reason. None: the booking fails with an unexpected error. One: taken. Several: the query expects a single result and raises an error.

### I12 Mapping for a payment type

- By product id, savings kind, purpose 1 and payment type id. None, or no payment type on the movement: the core mapping is kept. One: it replaces the core mapping.

### I13 Ledger accounts in the scheduled run

- By product id and purpose number, 2 or 3, without the kind of product and without a filter on payment type or charge. None: 0. Several: the rows are multiplied and the first row read for the account is used. The order among those rows is not stated.

### I14 Account for an organization activity

- By activity number. None: refused as not found. One: taken. Storage allows no second.

### I15 Latest closure

- By office of the account, the highest closing date. None: no check. Parent offices are not searched.

### I16 Office of the entries

- By the office id on the movement. In the scheduled run, the office of the account's first movement read.

### I17 Account for a charge movement

- The charge's own income account, else the product's mapping for that charge, else the core mapping. Exactly one paid charge must be linked to the movement.

### I18 Opening balance under limited loading

- Ordinary operations: by the last unreversed movement before the first loaded date. This is read only when the "for days" setting is enabled. Where it is not read, or none is found, the opening balance keeps its starting value of zero.
- Scheduled run: the first unreversed interest posting or overdraft interest charge read gives the opening balance. It and the movements before it are left out of the copy.

### I19 Held amount of an outside transfer

- By transfer code among the account's hold movements. None: refused. A commit also searches earlier movements by the same code and is refused if one is found.

### I20 Accounts for the scheduled run

- By status active and id above the last one read, up to the page size. The selection inside a page has no stated order. The rows returned are ordered by account id.

### I21 Entries for reversal

- Manual entries by transaction number. Savings entries are never looked up by number when a movement is undone. The opposite entries are worked out from the movement as it is now.

### I22 Request sent again

- A request is known by action, kind of record and idempotency key. One at most.

## Together

### T1 Two requests on the same savings account, full loading

- Operations: O13 to O16, O18 to O41, O44 to O51, O58 to O62, O104, and O63 to O81 on the same deposit account.
- They can run at once. The account is read without a lock.
- When both save the account, the change counter lets one through. The later one fails, its unit of work is undone with its movements and entries, and the request is tried again from the start.
- Between reading the account and saving it, another operation's change may be saved. The failure comes at the save.

### T2 Two requests on the same savings account, limited loading

- Operations: O13, O14, O15, O18, O19, O22, O31, O32.
- The account row is locked when read, and so are the recent movements. The later one waits, then reads the new values.
- The lock is held until the unit of work ends, booking included.

### T3 Limited loading beside an operation that takes no lock

- Operations that load without the lock whatever the setting: O16, O17, O20, O21, O23 to O27, O29, O30, O33 to O41, O44 to O51, O58 to O62 and all on deposit accounts.
- O28 reads the charge and the account without the lock and then reads the recent movements with it.
- O32 reads the hold movement before it takes the lock.
- They can read while the lock is held where the database allows plain reads. At the save the change counter applies as in T1.

### T4 Scheduled interest beside a request on the same account

- Operations: O42 and O43 with any operation of T1 or T2.
- The copies are read before the worker's unit of work starts and no lock is taken on read.
- The write goes by account and movement id. It neither checks nor raises the change counter.
- A request saved between the read and the write is not in the copy. The totals and movement values in the copy are written over it.
- A request that read the account before the write and saves after it finds the change counter as it was.
- If both write the same row at the same moment, the database makes the later one wait.

### T5 Two workers of one interest run

- Rows of one account stay together in one part of a page. Pages follow account ids. Workers write different accounts and share no unit of work.
- Reading the next page goes on while the workers write.

### T6 A second run of the same job

- The running mark in the job record keeps a second run out [O103]. The second is skipped, not queued.
- A run started after the first one has ended reads the accounts again. Accounts with interest posted up to a date after yesterday are left out.

### T7 Two different jobs

- Operations: O43, O25, O27, O38 to O40, O53 to O55, O62, O76.
- The running mark is per job. Two jobs may work on the same account at once. Between ordinary operations T1 applies; with O43, T4 applies.

### T8 Several items in one job

- O53, O54, O55, O25, O27 and O76 call one operation per item and catch errors. The code opens no separate unit of work per item beyond the one the job step gives. What a caught error does to the items around it is decided by the framework [R1].

### T9 The same request sent twice

- With the same idempotency key, the second is refused or answered from the record.
- With different keys, both run. Two deposits are two movements. A second undo of the same movement is refused once the first is saved.

### T10 Two bookings inside one operation

- O11 or O12 books its own list, and the outer operation may book another list later: O16, O17, O63 to O65, O71 to O76, O81.
- Nothing in storage keeps the two lists apart. The ids noted by the outer operation decide what is in the second.
- O16, O17, O64, O65 and O81 note the ids again after the inner step. O63 notes them after charges and interest. O72 to O76 use ids noted before the inner step; in the transfer branches of O71 to O75 the last withdrawals and fees are added to them.

### T11 Undoing the same movement twice

- O20, O22, O47 and O69 read the reversed mark after loading the account and refuse where it is set. O21 reads it before loading the account. Two at once are kept apart as in T1 or T2.
- O43 can mark a movement reversed while O20 is working; T4 applies.

### T12 Booking beside a change of the product or its mappings

- Operations: O6 to O10 with O85, O86, O95.
- No lock is shared. The rule is read once per list and the mappings are read for every pair. A change saved in between may or may not be seen, depending on the isolation of the database.
- O85 deletes and remakes mappings in one unit of work, so other operations see the old set or the new one.
- In the scheduled run the ledger account ids are those read with the page [O42].

### T13 Booking beside a change of an activity mapping

- Operations: O6 to O10 for transfers and dividends, with O87 to O89. No lock is shared. In O44 the withdrawal and the deposit each read the mapping.

### T14 Booking beside a change of a ledger account

- Operations: O10 and O43 with O90, O91. No lock is shared. The database keeps an entry from naming a deleted account.

### T15 Booking beside closing the books

- Operations: O6 to O10 with O92, O94. The closure is read once per list. No lock is shared, so a closure saved after that read is not seen.
- O43 does not read closures.

### T16 Undoing a transfer beside the transfer

- The transfer record is saved at the end of the transfer, in the same unit of work as the movements. Others see all of it or none.
- Within the transfer, bookings happen before the record exists. The mark given by the caller is used there.

### T17 Both sides of a transfer

- O44 to O51 save the paying account and then the receiving one in one unit of work. If the second fails, the first is undone.
- Two transfers in opposite directions between the same accounts may each wait for the other. The database ends one of them with an error.

### T18 Running balances beside booking

- O101 reads and overwrites entries while O10 and O43 add new ones. Entries added after its read keep their "not computed" mark. It does not touch amounts and sides.

### T19 Movements re-recorded by an unbooked operation

- O19 and O68 save movements that O1 marked reversed and copied, without booking. A later operation on the account notes these ids as already present at its start.

### T20 A change of settings during an operation

- Settings are read at different steps of one operation, from a kept copy per name. No lock is shared with O96.

## Relied on

### R1 Units of work

- Source: the transaction marks on the services, for example `@Transactional` on `JournalEntryWritePlatformServiceJpaRepositoryImpl.createJournalEntriesForSavings`, `SavingsAccountDomainServiceJpa.handleDeposit` and `CommandSourceService.processCommand`; `ScheduledJobRunnerConfig` for jobs. The framework's own documentation is not in the project.
- Promise used: the changes of one unit of work are kept together or not at all. An inner operation joins the unit of work of its caller. A runtime error undoes it.
- Applied to: every operation that saves a movement and its entries, O11 to O81 and O104.
- Configurations: one transaction manager for the program and the jobs, checking that inner settings fit the outer ones.
- Not covered:
  - The undo, reverse and dormancy operations carry no mark on the method in places. They run in the unit of work of the request or the job step.
  - Request records are saved in a unit of work of their own.
  - O43 runs on worker threads, in units of work apart from the job step.
  - The rules for an error caught inside a job step are the framework's. The project does not state them.

### R2 Change counter on the account

- Source: `@Version` on `SavingsAccount.version`.
- Promise used: a save fails if the row was changed since it was read.
- Applied to: every ordinary save of an account [T1, T3].
- Not covered: the direct updates in `SavingsSchedularInterestPoster`, which update `m_savings_account` and `m_savings_account_transaction` by id; saves of a movement alone that leave the account row unchanged; mappings, activity mappings and entries, for which no counter was found.

### R3 Row locks under limited loading

- Source: the `PESSIMISTIC_WRITE` queries in `SavingsAccountRepository` and `SavingsAccountTransactionRepository`; the setting `allow-backdated-transaction-before-interest-posting`, seeded in `0002_initial_data.xml`.
- Promise used: a second locked read of the same row waits until the first unit of work ends.
- Applied to: O13, O14, O15, O18, O19, O22, O31, O32; in O28 to the movements only.
- Configurations: used only when the setting is disabled. It is shipped as enabled, and then these operations take no row lock.
- Not covered: the operations listed in T3, all deposit accounts and O43.

### R4 Isolation of the database

- Source: `application.properties`, `spring.datasource.hikari.transactionIsolation`, default repeatable read; `SavingsSchedularInterestPoster` asks for read uncommitted; `CommandSourceService` asks for repeatable read for the request record.
- Promise used: reads within a unit of work do not see half-finished work of others.
- Configurations: MySQL, MariaDB and PostgreSQL are supported. The value can be set by environment. The project does not describe how each database keeps the promise. PostgreSQL treats read uncommitted as read committed, by its own documentation, which is not in the project.
- Not covered: O43 where read uncommitted applies; values read in one unit of work and written in another, as in O42 and O43.

### R5 Unique keys in the database

- Source: `0001_initial_schema.xml` for the activity number, and for office and closing date; `0061_add_idempotency_key_to_command_source.xml` for the request key.
- Promise used: no second row with the same key.
- Applied to: I14, I15, I22.
- Not covered: product mappings. `ProductToGLAccountMapping` declares a unique combination named `financial_action`, but no such constraint was found in the schema files. Also not covered: entries per movement, and reference numbers, whose unique key is dropped in part `0016`.

### R6 Foreign keys in the database

- Source: `0001_initial_schema.xml`.
- Promise used: an entry or an activity mapping cannot name a missing ledger account, an entry for a movement cannot name a missing movement, and a payment type in use cannot be deleted.
- Applied to: O10, O43, O91, O95, T14.
- Not covered: the links from a product mapping to its ledger account and to its product. No key was found for either.

### R7 Ids given by the database

- Source: `AbstractPersistableCustom`, identity generation.
- Promise used: each saved movement gets an id of its own, and it has it once it has been sent to the database.
- Applied to: O5, O10, I3, I8.
- Not covered: a promise that a withdrawal fee gets the id right after its withdrawal, which I3 uses; no source for it was found.

### R8 Random reference numbers

- Source: `java.util.UUID.randomUUID` as called in `SavingsSchedularInterestPoster` and `SavingsAccountDomainServiceJpa`.
- Promise used: no two are equal in practice.
- Applied to: I5.
- Not covered: storage does not check it.

### R9 Order of movements

- Source: the order declared on the list in `SavingsAccount` and `SavingsAccountTransactionComparator`: date, creation time, id.
- Promise used: balances and overdrawn parts are worked out in one repeatable order.
- Applied to: O1, O2.
- Not covered: movements added in memory without a creation time are placed last for their date. Two without an id compare as equal.

### R10 The accounting rule and mappings given by the user

- Source: `ProductToGLAccountMappingWritePlatformServiceImpl` and its helpers; `SavingsProductToGLAccountMappingHelper`; the validation of product requests.
- Promise used: a product under cash or accrual has a core mapping for every purpose booked.
- Applied to: O9.
- Configurations: for fixed and recurring deposits overdraft portfolio control, income from interest and losses written off are not made. Interest payable is made only for accrual. Interest receivable does not exist for savings.
- Not covered: mappings deleted outside the program; products whose purposes were added in a later version.

### R11 The activity mappings given by the user

- Source: `FinancialActivityAccountWritePlatformServiceImpl`, `AccountingConstants.FinancialActivity`.
- Promise used: liability transfer and payable dividends are mapped, to a liability account.
- Applied to: O9 for transfers and dividends.
- Not covered: deletion at any time [O89]; a later change of the ledger account's type [O90].

### R12 The caller's account transfer mark

- Source: the callers in `AccountTransfersWritePlatformServiceImpl` set it; all others pass "not set".
- Promise used: the mark says whether the movements of the list belong to a transfer.
- Applied to: O7, O8.
- Not covered: movements in the list other than the transfer's own. The mark is per list.

### R13 The transfer record

- Source: `AccountTransfersReadPlatformServiceImpl.isAccountTransfer`.
- Promise used: a movement of a transfer can be recognized later by its id.
- Applied to: O6, O20, O21, O22, O69, O70.
- Not covered: movements re-recorded with a new id by O1 or O2; movements booked before the record is saved.

### R14 Retry

- Source: `application.properties`, the retry entries `executeCommand`, `postInterest`, `recalculateInterest` and `processJobDetailForExecution`.
- Promise used: a request that fails because of another's change is run again as a whole.
- Applied to: O102, O4, O103.
- Configurations: number of tries and waiting time can be set. The default for requests is 3.
- Not covered: failures of the scheduled write [O43]; items in jobs.

### R15 Single run of a job

- Source: `SchedularWritePlatformServiceJpaRepositoryImpl.processJobDetailForExecution`, `SchedulerVetoer`, `SchedulerJobListener`, `JobRegisterServiceImpl`.
- Promise used: one run of a job at a time.
- Applied to: O43 and the other jobs.
- Not covered: if reading the job record keeps failing, the fallback lets the run go on. Start-up clears the running mark. Different jobs are not kept apart.

### R16 Amounts

- Source: `Money`, the currency's decimal places and rounding mode; six decimals in the entry and movement columns.
- Promise used: amounts are rounded to the currency's places before they are compared and split.
- Applied to: O1, O2, O7, O8.
- Not covered: whether every amount written by O43 is rounded the same way was not followed.

### R17 Office of client or group

- Source: `SavingsAccount.officeId`; `SavingsAccountReadPlatformServiceImpl` for the scheduled run.
- Promise used: the closure of the account's office is the one to check, and the movement's office is the one to book.
- Applied to: O7, O8, O43.
- Not covered: a client moved to another office later; movements keep the office they were made with.

### R18 No other writer

- Source: none found.
- What the code relies on: nothing else writes movements, entries or mappings in the database. Direct writers found inside the project are `SavingsSchedularInterestPoster` and `JournalEntryRunningBalanceUpdateServiceImpl`.
- Not covered: reports, custom modules and scripts outside the project.

## Where read

Short names: PROV is `fineract-provider/src/main/java/org/apache/fineract`, SAV is `fineract-savings/src/main/java/org/apache/fineract/portfolio/savings`, CORE is `fineract-core/src/main/java/org/apache/fineract`, ACC is `fineract-accounting/src/main/java/org/apache/fineract/accounting`, DB is `fineract-provider/src/main/resources/db/changelog/tenant/parts`. SAWS is `PROV/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImpl.java`, DAWS is `PROV/portfolio/savings/service/DepositAccountWritePlatformServiceJpaRepositoryImpl.java`, DADS is `PROV/portfolio/savings/domain/DepositAccountDomainServiceJpa.java`, SADS is `PROV/portfolio/savings/domain/SavingsAccountDomainServiceJpa.java`, ATW is `PROV/portfolio/account/service/AccountTransfersWritePlatformServiceImpl.java`, JEW is `PROV/accounting/journalentry/service/JournalEntryWritePlatformServiceJpaRepositoryImpl.java`, APH is `PROV/accounting/journalentry/service/AccountingProcessorHelper.java`, SIP is `SAV/service/SavingsSchedularInterestPoster.java`, READ is `PROV/portfolio/savings/service/SavingsAccountReadPlatformServiceImpl.java`.

Held

- H1: `SAV/domain/SavingsAccount.java` 141-325, 1974-2000
- H2, H3, H4: `SAV/domain/SavingsAccountTransaction.java` 65-139, 318-346, 593-643; `CORE/portfolio/savings/SavingsAccountTransactionType.java` 32-203; `DB/0016` for the reference number
- H5: `SavingsAccountTransaction.java` 593-643; `CORE` payment detail as used in SAWS 276-406
- H6: `SavingsAccount.java` 1974-2000; `PROV/portfolio/savings/service/SavingsProductWritePlatformServiceJpaRepositoryImpl.java` 97-201
- H7: `ACC/producttoaccountmapping/domain/ProductToGLAccountMapping.java` 30-90; `CORE/accounting/common/AccountingConstants.java` 241-480; `DB/0001_initial_schema.xml` 178-188, `DB/0153`, `DB/0160`
- H8: `ACC/financialactivityaccount/domain/FinancialActivityAccount.java` 30-60; `DB/0001_initial_schema.xml` 106-107
- H9: `GLAccountWritePlatformServiceJpaRepositoryImpl.java` 68-202
- H10: `ACC/journalentry/domain/JournalEntry.java` 30-130; `DB/0001_initial_schema.xml` 112-176, 5643 on; APH 947-962, 1014-1028
- H11: `ACC/closure/domain/GLClosure.java` 40-75; `DB/0001_initial_schema.xml` 5284-5285
- H12: `PROV/portfolio/account/service/AccountTransfersReadPlatformServiceImpl.java` 266-278; ATW 211-275
- H13: `SavingsAccount.java` 2916-3203
- H14: `PROV/infrastructure/configuration/domain/ConfigurationDomainServiceJpa.java` 163, 350-372, 432-436; `DB/0002_initial_data.xml` 134-139, 366-382; `DB/0026` 28-33
- H15: `SavingsAccount.java` 1860-1938; APH 185-253; `SavingsTransactionDTO`
- H16: READ 268-446, 609-637; `CORE/portfolio/savings/data/SavingsAccountTransactionData.java` 248-309
- H17: `PROV/portfolio/account/jobs/executestandinginstructions/ExecuteStandingInstructionsTasklet.java` 62-172
- H18: `CORE/commands/service/CommandSourceService.java` 55-130; `DB/0061` 39; `PROV/infrastructure/jobs/service/SchedularWritePlatformServiceJpaRepositoryImpl.java` 135-160

Operations

- O1: `SavingsAccount.java` 989-1077
- O2: `PROV/portfolio/savings/service/SavingsAccountInterestPostingServiceImpl.java` 390-457
- O3: `SavingsAccount.java` 508-643, 814-940; `PROV/portfolio/savings/domain/FixedDepositAccount.java` 634-650; `RecurringDepositAccount.java` 754-770
- O4: SAWS 565-605, 1373-1378; `SavingsAccountInterestPostingServiceImpl.java` 58-179
- O5: `SavingsAccount.java` 1860-1938; SAWS 1452-1459; SADS 259-265
- O6: JEW 476-490; APH 185-253; `AccountingProcessorForSavingsFactory` 25-51
- O7: `PROV/accounting/journalentry/service/CashBasedAccountingProcessorForSavings.java` 40-255; APH 517-529, 569-724, 832-900
- O8: `PROV/accounting/journalentry/service/AccrualBasedAccountingProcessorForSavings.java` 40-272
- O9: APH 1254-1279, 1323-1325
- O10: APH 425-438, 540-547, 947-962, 1014-1028, 1397-1404
- O11: SADS 149-216; `SavingsAccount.java` 1095-1175
- O12: SADS 81-147; `SavingsAccount.java` 1228-1417, 1441-1604
- O13, O14, O15: SAWS 263-406
- O16: SAWS 192-261
- O17: `PROV/portfolio/savings/service/SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java` 650-680
- O18: SAWS 466-563
- O19: SAWS 432-464
- O20: SAWS 657-736; `SavingsAccount.java` 2343-2424
- O21: SAWS 738-840
- O22: SAWS 607-655; SADS 276-332
- O23, O24: SAWS 868-975; `SavingsAccount.java` 2738-2803
- O25: SAWS 408-430; `ApplyAnnualFeeForSavingsTasklet.java` 38-85
- O26: SAWS 1300-1355, 1380-1432
- O27: SAWS 1357-1370; `PayDueSavingsChargesTasklet.java` 38-75
- O28: SAWS 1208-1275; `SavingsAccount.java` 2938-2989
- O29: SAWS 1461-1522
- O30: SAWS 1084-1206, 1277-1298
- O31, O32: SAWS 1728-1815
- O33: SAWS 1687-1726, 1817-1893
- O34 to O37: SAWS 977-1082; `PROV/portfolio/transfer/service/TransferWritePlatformServiceJpaRepositoryImpl.java` 396-418
- O38 to O40: SAWS 1627-1654; `UpdateSavingsDormantAccountsTasklet.java` 35-70; `SavingsAccount.java` 3452-3486
- O41: SAWS 1603-1625
- O42: READ 268-446, 609-637; `PostInterestForSavingTasklet.java` 64-215
- O43: SIP 60-250; `SavingsSchedularInterestPosterTask.java` 30-60; READ 255-265; `PostInterestForSavingTasklet.java` 99-215
- O44 to O46: ATW 92-209
- O47: ATW 211-275
- O48 to O50: ATW 277-465
- O51: ATW 518-570
- O52: ATW 467-503
- O53: `ExecuteStandingInstructionsTasklet.java` 62-172
- O54: `TransferInterestToSavingsTasklet.java` 35-70
- O55: `TransferFeeChargeForLoansTasklet.java` 45-125
- O56: `PROV/portfolio/loanaccount/guarantor/service/GuarantorDomainServiceImpl.java` 238-285
- O57: call sites only, `LoanWritePlatformServiceJpaRepositoryImpl.java` 471, 509, 843, 921, 1441, 2000; `LoanChargeWritePlatformServiceImpl.java` 710
- O58 to O61: `InteropServiceImpl.java` 370-505
- O62: `ShareAccountSchedularServiceImpl.java` 38-50; `PostDividentsForSharesTasklet.java`; SADS 226-236
- O63: DAWS 143-226
- O64: DAWS 247-346
- O65: DAWS 386-416; DADS 126-157
- O66: DAWS 423-456; DADS 100-113
- O67: DAWS 488-524
- O68: DAWS 458-486
- O69: DAWS 533-610
- O70: DAWS 619-717
- O71: DADS 187-250, 568-579; `FixedDepositAccount.java` 514-567
- O72: DADS 254-328
- O73: DADS 332-408; `RecurringDepositAccount.java` 633-686
- O74: DADS 445-496; `FixedDepositAccount.java` 569-601
- O75: DADS 500-550; `RecurringDepositAccount.java` 688-712
- O76: DAWS 1300-1345; `UpdateDepositsAccountMaturityDetailsTasklet.java` 40-70; `FixedDepositAccount.java` 240-258; `RecurringDepositAccount.java` 275-294
- O77, O78: DAWS 1193-1298
- O79: DAWS 1113-1168
- O80: DAWS 886-994
- O81: `CollectionSheetWritePlatformServiceJpaRepositoryImpl.java` 134-150; DAWS 1362-1389; DADS 159-173
- O82: DAWS 348-354, 526-531, 612-617
- O83: `PROV/infrastructure/bulkimport/importhandler/savings/SavingsTransactionImportHandler.java` 59-147, by search only
- O84 to O86: `SavingsProductWritePlatformServiceJpaRepositoryImpl.java` 97-201; `FixedDepositProductWritePlatformServiceJpaRepositoryImpl.java` 79, 95-161; `RecurringDepositProductWritePlatformServiceJpaRepositoryImpl.java` 79, 133, 161; `ProductToGLAccountMappingWritePlatformServiceImpl.java` 217-311, 391-420; `ProductToGLAccountMappingHelper.java` 71-564; `SavingsProductToGLAccountMappingHelper.java` 206-314
- O87 to O89: `FinancialActivityAccountWritePlatformServiceImpl.java` 53-140
- O90, O91: `GLAccountWritePlatformServiceJpaRepositoryImpl.java` 68-202
- O92 to O94: `GLClosureWritePlatformServiceJpaRepositoryImpl.java` 57-132
- O95: `PaymentTypeWriteServiceImpl.java` 93
- O96: settings as read in `ConfigurationDomainServiceJpa.java` 350-436; `GlobalConfigurationWritePlatformServiceJpaRepositoryImpl.java` 51-75; `GlobalConfigurationRepositoryWrapper.java` 44-72
- O97: JEW 108-193
- O98: JEW 286-350
- O99: JEW 621-733
- O100: JEW 352-474, 492-547, 735-739; `InvestorAccountingHelper.java` 97-111; `TellerWritePlatformServiceJpaImpl.java` 380-440
- O101: `PROV/accounting/journalentry/service/JournalEntryRunningBalanceUpdateServiceImpl.java` 70-240
- O102: `CORE/commands/service/SynchronousCommandProcessingService.java` 83-199; `CommandSourceService.java` 55-130
- O104: SAWS 169-190
- O103: `SchedularWritePlatformServiceJpaRepositoryImpl.java` 135-160; `SchedulerVetoer.java` 36-62; `SchedulerJobListener.java` 103; `JobRegisterServiceImpl.java` 256, 271

Identification

- I1: `PROV/portfolio/savings/domain/SavingsAccountAssembler.java` 342-421; `DepositAccountAssembler.java` 366-370
- I2: `SAV/domain/SavingsAccountTransactionRepository.java` 35
- I3: SAWS 657-736, 738-840
- I4: SAWS 607-655; `SavingsAccountTransactionRepository.java`, search by reference number
- I5: SIP 98-145, 210-226; READ 255-265
- I6: SIP 184-213, 245-249
- I7: `SavingsAccount.java` 508-643
- I8: `SavingsAccount.java` 1860-1938
- I9: `AccountTransfersReadPlatformServiceImpl.java` 266-278
- I10: ATW 211-275
- I11, I12: APH 1254-1279; the mapping repository in `ACC/producttoaccountmapping/domain`
- I13: READ 385-386, 437-438
- I14: APH 1257-1260; `FinancialActivityAccountRepositoryWrapper`
- I15: APH 517-529; `GLClosureRepository`
- I16: APH 914-916; READ 635-637; SIP 117-135
- I17: APH 1223-1252
- I18: `SavingsAccountAssembler.java` 342-421
- I19: `InteropServiceImpl.java` 370-505
- I20: READ 268-288
- I21: JEW 286-350; APH 425-438
- I22: `SynchronousCommandProcessingService.java` 83-199; `DB/0061` 39

Together

- T1: `SavingsAccount.java` 141; `fineract-provider/src/main/resources/application.properties` 432-436
- T2, T3: `SavingsAccountAssembler.java` 342-421; `SavingsAccountRepository.java` 38-40; `SavingsAccountTransactionRepository.java` 38-48; `DepositAccountAssembler.java` 366-370; the loading calls in SAWS, DAWS, ATW and `InteropServiceImpl.java`
- T4: SIP 65-96, 161-249; READ 268-288
- T5: `PostInterestForSavingTasklet.java` 99-185
- T6, T7: `SchedularWritePlatformServiceJpaRepositoryImpl.java` 135-160; READ 278
- T8: the job files named under O25, O27, O53 to O55, O62, O76
- T9: `SynchronousCommandProcessingService.java` 83-199
- T10: SAWS 233-261; DADS 128-173, 187-579; DAWS 160-216, 1300-1345
- T11: SAWS 607-840; `SavingsAccount.java` 2343-2424
- T12, T13: APH 1254-1279; `ProductToGLAccountMappingWritePlatformServiceImpl.java` 391-420; READ 380-386
- T14: `GLAccountWritePlatformServiceJpaRepositoryImpl.java` 107-202
- T15: `CashBasedAccountingProcessorForSavings.java` 42, 57; SIP 98-145
- T16, T17: ATW 92-209, 277-465
- T18: `JournalEntryRunningBalanceUpdateServiceImpl.java` 70-218
- T19: SAWS 432-464; DAWS 458-486
- T20: SADS 81-216

Relied on

- R1: the files named there; `PROV/infrastructure/jobs/ScheduledJobRunnerConfig.java` 42-97
- R2: `SavingsAccount.java` 141-142; SIP 238-249
- R3: `SavingsAccountRepository.java` 38-40; `SavingsAccountTransactionRepository.java` 35-48; `DB/0002_initial_data.xml` 366-372
- R4: `application.properties` 377; SIP 65; `CommandSourceService.java` 55-130
- R5: `DB/0001_initial_schema.xml` 106-107, 5284-5285; `DB/0061` 39; `ProductToGLAccountMapping.java` 30-90; `DB/0016`
- R6: `DB/0001_initial_schema.xml` 7611-7679, 8486, by search
- R7: `AbstractPersistableCustom.java` 55-56
- R8: SIP 187-188; SADS 110, 188
- R9: `SavingsAccount.java` 308-310; `SavingsAccountTransactionComparator` 25-45
- R10: the files named under O84 to O86
- R11: `FinancialActivityAccountWritePlatformServiceImpl.java` 53-140; `AccountingConstants.java` 241-480
- R12: ATW 92-465, 518-570; SAWS 1452-1459; DAWS 1353-1360; DADS 558-566
- R13: `AccountTransfersReadPlatformServiceImpl.java` 266-278
- R14: `application.properties` 432-453
- R15: the files named under O103
- R16: `CORE/organisation/monetary/domain/Money.java`; `JournalEntry.java` 30-130
- R17: `SavingsAccount.java` 1974-2000; READ 635-637
- R18: a search of all Java sources for statements that insert, update or delete these records; `custom/`, by search

Not followed or not searched

- The loan side of transfers and the loan operations that call them. Only the call sites were read, so when O57 runs and what unit of work it shares is taken from those lines.
- The self-service savings pages, and whether any teller page starts a savings movement. The pages were listed but not read.
- The import handlers beyond the line that sends the request.
- How long a kept copy of a setting's value lives, and whether several running copies of the program share it.
- The validation of product requests, which decides which purposes must be given.
- How the frameworks treat an error that is caught inside a job step, and what each supported database does under each isolation level. The project holds no text on either.
- The documentation of the database and frameworks. Only what is in the project was read.
- Foreign keys were searched for by name and not read one by one.
- Reports, stretchy queries and data tables that read these records, beyond noting that they only read.
- The reader of loan and share entries, except where it uses the shared ledger account steps.
- Deposit account interest computation in detail for recurring deposits, including the early closure rate.
- Whether an accrual movement on savings can come from outside the project. No creator was found inside it.
