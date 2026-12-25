# component: Savings movements and their booking to the general ledger

## Intent

This package describes how movements on savings accounts come into being and change, how their overdrawn part is worked out, and how they are booked to general ledger (GL) accounts.
It covers what is held, every operation that reads or changes it, how each operation finds the records it uses, and what happens when two operations run together.

- A **movement** is one transaction on a savings account; a **credit** raises the balance and a **debit** lowers it.
- The **overdrawn part** of a movement is the share of its amount held as belonging to the overdraft.
- An **entry** is one debit or credit line in the general ledger.
- The **backdating limit** is an organization setting that makes ordinary account work read an account's history only from the date interest was last posted, less a set number of days.
- **Account work** is any operation of this package that adds or changes movements of one savings account, except the scheduled interest posting.

## External Behavior

### Held

#### component-1

The system shall hold each savings account, distinguished from every other by its own number, with these parts:

| Part | Values |
| --- | --- |
| Product | exactly one savings product |
| Owner | a client, a group or both; the owner's office is the account's office |
| Kind | ordinary savings, fixed deposit or recurring deposit |
| Status | applied for, approved, active, transfer in progress, transfer on hold, matured, closed and the refused forms; within active: none, inactive, dormant, escheated, blocked for all, for credits or for debits |
| Currency | one currency with its decimal places |
| Overdraft | allowed or not, a limit, an interest rate and a least overdraft for interest |
| Interest terms | yearly rate, compounding and posting periods, day-count basis, withholding tax or none |
| Totals | balance, and totals of deposits, withdrawals, fees, penalties, interest earned, interest posted, overdraft interest and tax withheld |
| Interest dates | date of last calculation, date up to which interest is posted |
| Edition | a number that account work raises by one whenever it saves a change to the account |

- No amount of overdraft interest accrued but not yet charged is held for a savings account.

#### component-2

The system shall hold each movement of a savings account, distinguished from every other by a number given when it is first saved, with these parts:

| Part | Values |
| --- | --- |
| Account and office | the account, and the office that was the account's when the movement was made |
| Type | deposit, withdrawal, interest posting, overdraft interest charge, withholding tax, withdrawal fee, annual fee, charge payment, charge waiver, dividend payout, accrual, client transfer start, approval, withdrawal or rejection, write-off, escheat, hold or release |
| Date | the day the movement counts from; the day it was entered is held apart |
| Amount | zero or more, in the account's currency |
| Overdrawn part | empty, or an amount from zero to the movement's amount |
| Reversed | yes or no; once yes it stays yes in account work |
| Reversal record | yes or no; yes marks a record written only to show that another movement was reversed, and names that movement |
| Balances | balance after the movement, and the days and total for which that balance stood |
| Payment detail | none, or one payment type with receipt details |
| Reference | none, or a text; several movements may carry the same text |
| Charges and taxes | the account charges it pays with amounts, and the tax components it withholds with amounts |

- Movements are ordered by date, then by time of creation, then by number.

#### component-3

The system shall hold each savings product, distinguished by its number, with an accounting rule that is one of none, cash or accrual, which every account of the product follows.

#### component-4

The system shall hold for each product any number of account mappings, each naming one GL account for one accounting name:

| Part | Values |
| --- | --- |
| Product and kind of product | a product number together with savings, loan or share; the same product number may exist in each kind |
| Accounting name | for savings: savings reference, savings control, interest on savings, income from fees, income from penalties, transfers in suspense, overdraft portfolio control, income from interest, losses written off, escheat liability, fees receivable, penalties receivable, interest payable |
| Payment type | empty for the product's general mapping, or one payment type |
| Charge | empty, or one charge |
| GL account | one GL account, or none |

- Each accounting name is held as a code, and the same code stands for different names in different kinds of product.
- Nothing held refuses a second mapping with the same product, kind, name and payment type.
- Savings products have no accounting name for a receivable of overdraft interest.

#### component-5

The system shall hold for the organization at most one GL account for each organization activity, among them the liability transfer activity and the payable dividends activity.

#### component-6

The system shall hold each GL account, distinguished by its number and by its code, with a name, a type of asset, liability, equity, income or expense, a use as header or detail, and whether it is disabled and whether entries by hand are allowed.

#### component-7

The system shall hold each entry of the general ledger, distinguished by its number alone, with these parts:

| Part | Values |
| --- | --- |
| GL account, office and currency | one of each |
| Side | debit or credit |
| Amount | an amount |
| Date | the entry's day; the day of the underlying transaction and the day of entry are held apart |
| Origin | for savings: the savings account, the movement's number, and a transaction text made of the letter S and the movement's number |
| Made by hand | yes or no; no for savings |
| Reversed | yes or no; no for every savings entry |
| Running balances | the GL account's balance after the entry for the office and for the organization, and whether they are worked out |

- Any number of entries may be held for one movement, and nothing held refuses a repeated one.

#### component-8

The system shall hold each account transfer, distinguished by its number, with the movement on the paying savings account or paying loan, the movement on the receiving savings account or receiving loan, a date, an amount, a description and whether it is reversed.

#### component-9

The system shall hold for each office any number of accounting closures, each with a closing date, with at most one closure for one office and date.

#### component-10

The system shall hold each payment type, distinguished by its number, with a name and whether it is cash.

#### component-11

The system shall hold organization settings that decide how movements are made:

| Setting | Effect |
| --- | --- |
| Backdating limit, with a number of days | how much history account work reads, and whether it claims the account while it works |
| Reversal records | whether a deposit or withdrawal that causes other movements to be replaced also writes a reversal record for each |
| Interest at the end of the current period | whether interest is posted on the last day of a period or the day after |
| Financial year start | the month from which posting periods are counted |
| Next-day interest transfer | whether interest moved to another savings account is dated the next day |
| Business day | whether the current day is a separately held business day or the calendar day of the organization's time zone |
| Second-person approval | which requests wait for approval |

### Steps that operations share

#### component-12

When a request changes what is held, the system shall carry it out as follows:

1. Record the request with its key, in a step kept whatever follows; where the same action, subject and key was recorded before, return the earlier result if it finished, or refuse if it failed or is still in progress after the tries of step 4.
2. Carry out the whole operation as one unit: every change it makes, entries included, is kept together at the end or not at all.
3. Where the request needs a second person's approval, undo the unit and hold the request until it is approved, which then carries it out afresh.
4. Where the unit is refused because another operation changed the same record first, wait and carry it out again from its first read, up to three times in all by default; after that report a failure.
5. Record the result.

- Requests sent together as one enclosing request share one unit when the sender asks for that.
- Work that stops partway, by refusal, failure or shutdown, leaves nothing of the unit held.

#### component-13

When account work recalculates an account, the system shall work out each movement's balances and overdrawn part in order of date, creation time and number, starting from zero, or from the balance standing before the history it reads under the backdating limit [[component-11](#component-11)]:

| Movement | Overdrawn part worked out |
| --- | --- |
| Reversed movement or reversal record | not worked out; its balances are cleared and the running balance is unchanged |
| Credit or release, balance below zero before it | the smaller of its amount and the overdraft before it |
| Credit or release, balance zero or more before it | zero |
| Debit or hold, balance below zero before it | its whole amount |
| Debit, balance zero or more before it and below zero after it | the amount by which the balance after it is below zero |
| Any other | zero |

- A credit or release raises the running balance by its amount, and a debit or hold lowers it.
- Where the movement is not yet saved, or the account bears neither interest nor overdraft interest, the part is set on the movement itself and the movement stays the same record.
- Where the movement is already saved on an account that bears interest or overdraft interest and the part differs from the one held, the movement is marked reversed with its old part kept, and a new movement with the same type, date, amount, payment detail and reference and the new part is added.
- Where the operation writes reversal records, a reversal record of the same type, date and amount, with no overdrawn part, is added for each movement so replaced.
- A part changed on a saved movement of an account without interest is not booked again.

#### component-14

When account work posts interest on an account, the system shall do the following for each posting period from the start of the interest calculation to the day in question:

1. Work out the period's interest from the balances, at the ordinary rate while the balance is above zero and at the overdraft rate while it is below zero.
2. Look for an interest movement already held for the posting day [[component-56](#component-56)].
3. Where there is none, add an interest posting when the result is zero or more, or an overdraft interest charge of the positive amount when it is below zero.
4. Where there is one with another amount, mark it reversed and add a new one in the same way.
5. Where tax is withheld, add, or reverse and add, the period's withholding tax movement.
6. After a change, recalculate the account [[component-13](#component-13)].

- An interest posting of zero is added and held.
- Interest is worked out to the account currency's decimal places by the organization's rounding rule.

#### component-15

When account work has saved its changes to an account of a product with cash or accrual accounting, the system shall hand the account's new movements to booking within the same unit:

1. Take each movement that is reversed and was not among the reversed movements noted by the operation, and each movement not among the movements noted by the operation [[component-57](#component-57)].
2. Take the account's product, its accounting rule, currency and office, and whether the operation says it is an account transfer.
3. For each movement taken, where neither the operation nor an earlier movement in the same handing-over was found to be a transfer, look for a transfer that names it [[component-54](#component-54)]; once one is a transfer, every later movement in the same handing-over is treated as one.
4. Book each movement [[component-16](#component-16)].

- A product with no accounting hands nothing over.
- Where both the cash and the accrual rule could be read from the product, cash is used.
- A reversal record is handed over as an ordinary unreversed movement of its type.
- Entries already held for a movement are not looked at.

#### component-16

When a movement is handed to booking, the system shall book it as follows:

1. Read the office's latest accounting closure [[component-55](#component-55)], once for all movements handed over together.
2. Refuse the movement, and with it the whole operation, where that closing date is on or after the movement's date.
3. Choose the accounts and amounts by the movement's type [[component-17](#component-17)], [[component-18](#component-18)].
4. For each amount, find the GL account of the debit side and that of the credit side [[component-51](#component-51)], [[component-52](#component-52)], [[component-53](#component-53)].
5. Add one debit entry and one credit entry of that amount, in the account's currency, at the movement's office, dated on the movement's date, naming the account and the movement.

- For a reversed movement the debit and credit sides are exchanged, with the accounts as mapped at the time of the reversal and the overdrawn part held on the movement.
- A movement split in two amounts therefore has two entries on its opposite side.
- Nothing is checked about the GL account's type, use or disabled state.
- Any refusal or failure undoes the whole operation, movements included.

#### component-17

When a deposit, withdrawal, interest posting or overdraft interest charge that is not reversed is booked by account work, the system shall choose these accounts, where "split" means overdraft portfolio control for the overdrawn part and savings control for the rest, with no entry for a rest of zero:

| Movement | Debit | Credit |
| --- | --- | --- |
| Deposit treated as an account transfer | liability transfer | split |
| Other deposit | savings reference | split |
| Withdrawal treated as an account transfer | split | liability transfer |
| Other withdrawal | split | savings reference |
| Interest posting above zero, cash | interest on savings | split |
| Interest posting above zero, accrual, with an overdrawn part above zero | interest on savings | split |
| Interest posting above zero, accrual, without an overdrawn part above zero | interest payable | savings control, whole amount |
| Interest posting of zero | none | none |
| Overdraft interest charge, cash or accrual | savings reference, whole amount | income from interest, whole amount |

- Where the overdrawn part is empty or zero, the whole amount is booked to savings control in one pair of entries.
- An overdraft interest charge is booked without regard to its overdrawn part and to any earlier recognition.

#### component-18

When a movement of any other type that is not reversed is booked by account work, the system shall choose these accounts:

| Movement | Debit | Credit |
| --- | --- | --- |
| Dividend payout | payable dividends activity | savings control |
| Escheat | savings control | escheat liability |
| Withholding tax | savings control | for each tax component its own GL account, or savings reference where it has none |
| Withdrawal fee, annual fee or charge payment, on a movement that is a fee or penalty | overdraft portfolio control for the overdrawn part and savings control for the rest | income from fees or income from penalties, the charge's own account first |
| Accrual above zero, accrual accounting | interest on savings | interest payable |
| Write-off | losses written off | overdraft portfolio control |
| Client transfer started | savings control | transfers in suspense |
| Client transfer approved or withdrawn | transfers in suspense | savings control |
| Hold, release, charge waiver, client transfer rejected | none | none |

- No operation that makes an accrual or write-off movement on a savings account was found in the application.

### Operations on one savings account

#### component-19

When a person, another program, a file of transactions, a group deposit, a collection sheet or account opening asks for a deposit with an account, a date, an amount and perhaps a payment type, the system shall record it as follows:

1. Read the backdating limit and the account with its movements, claiming the account where the limit is on and the request is an ordinary deposit [[component-49](#component-49)].
2. Refuse where the account, its owner or credits to it are not active, the date is in the future, before activation or before the backdating limit, or the amount is not above zero.
3. Note the movements held.
4. Add the deposit, and post interest again where its date falls in a period already posted [[component-14](#component-14)], or else recalculate the account [[component-13](#component-13)].
5. Save the deposit, the other movements changed, and the account with its totals.
6. Hand the new movements to booking [[component-15](#component-15)].

- It ends with the deposit, its effects and their entries all held, or with nothing held.
- A group deposit repeats these steps for each member account in one unit.
- A file of transactions sends one request for each row; each row ends on its own.

#### component-20

When a person, another program, a file of transactions or another operation asks for a withdrawal with an account, a date, an amount and perhaps a payment type, the system shall record it as for a deposit [[component-19](#component-19)] with these differences:

- It refuses where debits are blocked, or the account is still in its lock-in period.
- It adds a withdrawal, and a withdrawal fee movement where one applies.
- Before saving, it reads the funds held on the account and refuses where the balance on any day falls below what the overdraft limit, the least balance and the funds on hold allow.

#### component-21

When a person asks for interest to be posted on one account, up to today or as on a given date, the system shall post it as follows:

1. Read the backdating limit and the account with its movements, claiming the account where the limit is on [[component-49](#component-49)].
2. Refuse where the owner is not active, or where a given date is missing, before activation, before the latest movement or in the future.
3. Where neither the interest rate nor the overdraft interest rate is above zero, end with nothing changed.
4. Note the movements held and post interest [[component-14](#component-14)].
5. Save the movements and the account, and hand the new movements to booking [[component-15](#component-15)].

#### component-22

When the schedule or a person starts the interest posting for all savings accounts, the system shall read the accounts and work on them in these steps:

1. Read the backdating limit once for the run.
2. Read a page of active ordinary accounts whose interest is not posted up to yesterday, with their movements, totals, office and two GL accounts, savings control and interest on savings [[component-58](#component-58)], [[component-59](#component-59)].
3. Divide the page into slices that never share an account and work on the slices at the same time [[component-23](#component-23)].
4. Meanwhile read further pages ahead, from two readers that each continue after the highest account number they know of.
5. Repeat until no page is left.

- Pages are read before the slices that will use them are worked on, and are not read again.
- The two readers can both read the same next page, and each page read is then worked on.
- A slice that fails is noted in the log only: the run goes on and ends as finished.
- A run that is stopped leaves the finished slices held; a later run reads the accounts that still qualify.

#### component-23

When the interest posting for all savings accounts works on a slice, the system shall carry it out as one unit in this order:

1. For each account whose interest or overdraft interest rate is above zero, post interest on the movements as read [[component-14](#component-14)] and recalculate the account [[component-24](#component-24)].
2. Where any account fails, change nothing for the whole slice.
3. Where no account has a new movement, change nothing.
4. Write each account's totals, balance and interest dates over what is held, without reading them again and without raising the account's edition.
5. Add the new movements, each with a fresh reference.
6. Write over each movement that was read its reversed mark, amount, overdrawn part, balances and reversal-record mark.
7. Find the new movements by their references [[component-60](#component-60)].
8. For each new movement of an account for which both GL accounts were found, add one credit entry to savings control and one debit entry to interest on savings, each of the movement's whole amount, in the account's currency, at the account's office, dated on the movement's date and naming the account and the movement.

- Step 8 is the same for every type of new movement, whether interest posting, overdraft interest charge, withholding tax or a movement that replaces another, for either accounting rule, for an amount of zero, and for a movement with an overdrawn part.
- It adds no entries for a movement it marks as reversed, and none for an account with either GL account missing.
- It does not read the product's accounting rule or the office's accounting closures.
- A refusal or failure at any step leaves nothing of the slice held.

#### component-24

When the interest posting for all savings accounts recalculates an account, the system shall work out balances and overdrawn parts as account work does [[component-13](#component-13)] with these differences:

- Whether a movement read is a reversal record is not read, so a held reversal record counts as an ordinary movement and is written back as not being one.
- A hold after which the balance is below zero has an overdrawn part.
- A saved movement whose part differs is always replaced, whatever the account's interest terms.
- A new movement carries a part only where it is above zero.
- No reversal records are written.

#### component-25

When a person asks for a movement to be undone, the system shall do so as follows:

1. Read the account with all its movements and note them, then read the movement [[component-50](#component-50)].
2. Refuse where there is no such movement on the account, it belongs to an account transfer and the caller is not undoing that transfer, its date is before the backdating limit, or the account does not allow changes or is not active.
3. Mark the movement reversed and, for a withdrawal, also the movement with the next number where it is an unreversed withdrawal fee of the same account.
4. Post interest again or recalculate, by date as for a deposit [[component-14](#component-14)], [[component-13](#component-13)].
5. Refuse where the balance would no longer be allowed.
6. Save the account and hand the newly reversed and the new movements to booking [[component-15](#component-15)].

#### component-26

When a person asks for a movement to be reversed with a record of the reversal, alone or together with every movement of the same reference, the system shall do so as follows:

1. Read the backdating limit and the account with its movements, claiming the account where the limit is on [[component-49](#component-49)].
2. Read the movement, and where asked every movement with its reference [[component-50](#component-50)], refusing for the reasons that apply to undoing [[component-25](#component-25)].
3. Note the movements held, add a reversal record for each movement to be reversed and mark the movement reversed.
4. Post interest again or recalculate, writing reversal records for replaced movements.
5. Save the account and the movements and hand them to booking as not being a transfer [[component-15](#component-15)].

- The reversal records added in step 3 are saved apart from the account's movements and are not handed over; those added in step 4 are.

#### component-27

When a person asks for a deposit or withdrawal to be corrected to another date, amount or payment type, the system shall do so as follows:

1. Read the movement, and refuse where it is missing, reversed, of another type or part of an account transfer.
2. Read the account with all its movements and note them.
3. Mark the movement reversed, and also the movement with the next number where it is an unreversed withdrawal fee of the same account.
4. Add and save a new deposit or withdrawal with the given values.
5. Post interest again or recalculate, refuse where the balance would no longer be allowed, save the account and hand the movements to booking [[component-15](#component-15)].

#### component-28

When a person pays or waives an account charge, or the schedule applies annual fees or charges due, the system shall do so as follows:

1. Read the charge, its account and the account's movements, and note them.
2. Add a fee, penalty or waiver movement.
3. Post interest again or recalculate, and refuse where the balance would no longer be allowed.
4. Save the movement and the account and hand the new movements to booking [[component-15](#component-15)].

- Under the backdating limit a waiver reads the movements since the limit and claims them, not the account.
- The scheduled runs go through every charge due, one after another; they carry out the whole run as one unit.

#### component-29

When a person activates an account, or a client is activated with a savings product to open, the system shall do so as follows:

1. Read the account and note its movements.
2. Set it active.
3. Where an opening balance is due, record it as a deposit that is not a transfer [[component-19](#component-19)] and note the movements again.
4. Add movements for activation charges, save the account and hand the movements added since the last noting to booking [[component-15](#component-15)].

#### component-30

When a person closes an ordinary account, the system shall do so as follows:

1. Read the account, and refuse where it is linked to an active loan, or interest posted on the closing day is demanded and none is held for that day.
2. Where asked, and the balance is above zero, record a withdrawal of the balance that is not a transfer and bears no fee [[component-20](#component-20)].
3. Refuse where the balance is not zero, else set the account closed and end its standing instructions.

#### component-31

When a person or a file of transactions acts on a fixed or recurring deposit before it matures, the system shall do as for an ordinary account, reading the account without claiming it whatever the backdating limit:

- Activation records the opening amount as a deposit, or as a transfer from the linked savings account [[component-35](#component-35)], then pays activation charges, posts interest or recalculates, notes the movements that are saved, saves, and hands the rest to booking.
- A deposit into a recurring deposit, also from a collection sheet, records a deposit and settles scheduled instalments.
- A withdrawal, an interest posting, an undoing, a correction and a charge follow the steps of the same operation on an ordinary account.

#### component-32

When a person closes a fixed or recurring deposit at or before maturity, the system shall do so as follows:

1. Read the account and note its movements.
2. Add the interest due up to maturity, or up to the closing day at the reduced rate, reversing interest that no longer holds.
3. By the choice given, record a withdrawal of the balance, or of the balance to be deposited anew, that is not a transfer [[component-20](#component-20)], or transfer the balance to a savings account [[component-35](#component-35)]; this hands to booking every movement saved since the step's own noting, the interest of step 2 included.
4. Set the account closed and save it.
5. Hand to booking once more, as not being a transfer, the movements not noted in step 1; after a transfer, the withdrawals and fees at the end of the account's movements count as noted.

- Closing a fixed deposit at maturity by withdrawal or by depositing anew does not have step 5.
- Each handing-over books the movements it is given in full, so a movement handed over twice has its entries twice.

#### component-33

When the schedule updates matured deposits, the system shall do so for each matured fixed or recurring deposit:

1. Read the account and note its movements.
2. Add the maturity interest and set the account matured.
3. For a fixed deposit whose owner chose transfer or renewal at maturity, carry out the closing steps [[component-32](#component-32)], step 5 included, and for a renewal record the opening deposit of the new account.
4. Save the account and hand to booking the movements not noted in step 1.

- After step 3 the movements of the closing are handed over again in step 4.
- The run goes through all accounts as one unit; an account refused before any change is noted in the log and the run goes on.

#### component-34

When a scheduled run acts on accounts for other reasons, the system shall do so as follows:

| Run | Work on each account |
| --- | --- |
| Post share dividends | reads the dividend and its savings account, adds a dividend payout of the amount as a deposit does, marks the dividend posted |
| Dormant accounts | sets accounts inactive, dormant or escheated by days without activity; charges for inactivity are added and booked; escheat adds an escheat movement of the balance where that is above zero, closes the account and is booked |

### Operations on more than one account

#### component-35

When a person or another operation transfers money between two savings accounts, the system shall do so as one unit in this order:

1. Read the paying account without claiming it, record a withdrawal that is a transfer [[component-20](#component-20)], and book it.
2. Read the receiving account without claiming it, record a deposit that is a transfer [[component-19](#component-19)], and book it.
3. Where a person asked for the transfer, refuse it if the two accounts have different currencies.
4. Save the transfer with both movements.

- Every other movement added in steps 1 and 2, such as a fee, interest or a replaced movement, is handed over as belonging to a transfer too.
- A refusal at any step leaves neither account changed.

#### component-36

When a person or another operation transfers money between a savings account and a loan, the system shall record the paying side first, then the receiving side, and then save the transfer, all as one unit.

- The savings side is a withdrawal or deposit that is a transfer and is booked as one [[component-20](#component-20)], [[component-19](#component-19)].

#### component-37

When the application itself starts a transfer, the system shall carry it out as an account transfer [[component-35](#component-35)], [[component-36](#component-36)]:

| Started by | Transfer |
| --- | --- |
| Standing instructions run | each active instruction due today, between savings accounts or between savings and loan |
| Interest transfer run | interest posted on a deposit account to the owner's chosen savings account |
| Loan charge run or a charge paid from savings | from savings to loan |
| Loan paid out to savings, down payment, refund of an overpaid loan | between loan and savings |
| Guarantor funds released or used | between the guarantor's savings and the loan |
| Deposit account opened or closed | between the deposit account and a savings account |

- Each scheduled run goes through its transfers one after another in one unit, and notes a refused one before it goes on.

#### component-38

When a loan operation is undone or corrected and account transfers belong to it, the system shall for each transfer undo the loan side, undo each savings movement [[component-25](#component-25)] and then mark the transfer reversed.

- The transfer remains held and still names its movements.

#### component-39

When a person moves a client to another office, the system shall act on each savings account of the client that is active or in transfer:

| Step asked for | Work |
| --- | --- |
| Propose | adds a client transfer start movement of the balance and sets the account in transfer |
| Withdraw | adds a client transfer withdrawal movement and sets it active |
| Accept | adds a client transfer approval movement at the new office and sets it active |
| Reject | sets it on hold, with no movement |

- Each added movement is followed by a recalculation of the account [[component-13](#component-13)].
- Added movements are booked by type [[component-18](#component-18)] as not being a transfer.
- Movements held before keep their office.

#### component-40

When an outside payment system commits a payment, the system shall read the account by its outside identifier and record it as follows:

1. Refuse where a withdrawal or deposit with the payment's code is already held for the account.
2. For a payment out, find the hold with the same code and amount or refuse, release it, and record a withdrawal with fee and payment type.
3. For a payment in, record a deposit with payment type.

- Neither is a transfer, and both read the account without claiming it.

#### component-41

When an operation only calculates interest, or holds, releases or blocks funds, the system shall save the account's totals and movements, and hand nothing to booking.

- Calculating interest recalculates the account [[component-13](#component-13)], so a movement may be replaced by one with another overdrawn part without being booked; later operations note both as already held.
- Holding or releasing funds adds a hold or release with the balance after it and recalculates nothing; the next recalculation of the account takes it into account.
- Under the backdating limit, calculating interest, holding and releasing claim the account; blocking never does.

### Operations on accounting set-up and the ledger

#### component-42

When a person creates, changes or deletes a savings product, the system shall treat its accounting rule and mappings as follows, in one unit with the product:

| Case | Effect |
| --- | --- |
| Created with cash or accrual | the general mappings are required and added, each checked to be of the type its name calls for; mappings for payment types and charges are added as listed, those for payment types without a check of type |
| Changed to another accounting rule | the required mappings are checked, all mappings of the product are removed and a new set is added |
| Changed within the same rule | each named mapping given is changed or added; a list of payment types or charges given replaces the one held |
| Deleted | the product is removed; its mappings are not |

- A change is allowed while accounts of the product exist, and does not alter entries already held.
- A payment type named twice in a new list is not refused.
- For fixed and recurring deposit products, overdraft portfolio control, income from interest and losses written off are not set up; escheat liability is set up only where the product tracks dormancy.

#### component-43

When a person sets, changes or removes the GL account of an organization activity, the system shall read the GL account, refuse where its type does not match the activity or the activity already has another, and save it.

- Removal does not look at whether the activity is in use.

#### component-44

When a person creates, changes, disables or deletes a GL account, the system shall do so as follows:

- Disabling is refused while a product mapping names the account; an organization activity naming it is not looked at.
- A change to a header, and deletion, are refused while entries name the account.
- A change of type is not checked against the mappings that name it.
- Deletion is not checked against product mappings; the store itself refuses it while an organization activity or an entry names the account.

#### component-45

When a person closes an office's accounting on a date, or removes a closure, the system shall save a closure that is not in the future and later than the office's latest one, or remove the latest one only.

- Movements on or before the closing date that are already being booked are not looked for.

#### component-46

When a person adds, renames or deletes a payment type, the system shall save the change, refusing deletion while a product mapping or a payment detail names it.

#### component-47

When the ledger is written or worked on by anything other than savings, the system shall leave the account, side, amount, date and origin of savings entries as they are:

| Operation | Work on the ledger |
| --- | --- |
| Entries by hand, their reversal, opening balances, provisioning, loans, shares, client charges, tellers, investors | add entries of their own; a reversal by hand takes only entries made by hand |
| Running balance run | reads entries from the earliest one not worked out, and writes only their running balances and the mark that these are worked out |
| Trial balance run, reports and lists | only read |

#### component-48

When a person changes an organization setting, the system shall save it, and operations use the value they read when they start.

### Identification

#### component-49

When an operation needs a savings account, the system shall find it by its number:

- It matches none or one; none is refused.
- An operation for a fixed or recurring deposit also requires that kind.
- An outside payment system's account is found by its outside identifier, which matches none or one.
- Under the backdating limit an ordinary deposit, withdrawal, interest posting for one account, interest calculation, reversal, hold and release claim the account and the movements they read, so that another such operation waits until they end.
- Every other operation reads it without claiming it.
- With the limit off, or no interest posted yet, all movements of the account are read; with it on, those since the limit.

#### component-50

When an operation needs a movement named by a request, the system shall find it by its number and its account, matching none or one; none is refused.

- The withdrawal fee of a withdrawal is taken to be the movement with the next number, when it is on the same account and is an unreversed withdrawal fee.
- Movements of one reference are found by the reference alone, on whatever account; it can match one or several, and all are taken.

#### component-51

When account work books an amount to a product's account, the system shall find the mapping by the product's number, savings as the kind of product, and the accounting name, with payment type, charge and charge-off reason empty:

- None ends the operation in failure, unless a payment type mapping is taken instead [[component-52](#component-52)].
- More than one ends the operation in failure.
- For fees and penalties, the charge's own GL account is taken first, then a mapping for that charge, then the general mapping.

#### component-52

When account work books an amount to savings reference, the system shall also look for a mapping with the same product, kind and name whose payment type is the movement's, and take it where found:

- Where there is none, the general mapping is taken.
- A movement without a payment type matches the mappings that have no payment type.
- More than one ends the operation in failure.

#### component-53

When account work books an amount to an organization activity, the system shall find its GL account by the activity, matching none or one; none is refused.

#### component-54

When account work asks whether a movement belongs to an account transfer, the system shall count the transfers that name the movement on their savings side, paying or receiving, reversed ones included, and take any number above zero as yes.

- A transfer between a savings account and a loan counts as well.
- While a transfer is being made it is not yet held, and the operation itself says that it is one.

#### component-55

When account work asks for the latest accounting closure, the system shall find the closure with the greatest closing date for the account's current office, matching none or one; with none nothing is refused.

- The closure is that of the account's office, also for a movement held at another office.

#### component-56

When interest is posted for a period, the system shall find the period's interest movement among the movements read, by its date and by being an unreversed interest posting or overdraft interest charge:

- It can match none, one or several; the first in order is taken.
- The withholding tax movement is found by date in the same way.

#### component-57

When an operation notes the movements held, the system shall note the numbers of all movements read and of those already reversed, and take a movement as new by the absence of its number from that note.

- An operation that calls another keeps its own note, and each compares with its own.

#### component-58

When the interest posting for all savings accounts needs accounts, the system shall take the active ordinary accounts numbered above the last one known, whose date of posted interest is empty or not after yesterday, up to a page's size.

- The page is not put in any stated order before it is cut to size.
- With each account come its unreversed and reversed movements, all of them, or those since the backdating limit.

#### component-59

When the interest posting for all savings accounts needs its two GL accounts, the system shall find them among the mappings by the product's number and by the codes of savings control and of interest on savings:

- Neither the kind of product, the payment type nor the charge is part of the search, so a mapping of a loan or share product with the same number and code matches as well.
- It can match none, one or several; of several it takes the first one the store returns, and the application states no order.
- With none for either name, no entries are added for the account.

#### component-60

When the interest posting for all savings accounts needs the numbers of the movements it has just added, the system shall find them by their references, taking the last one returned for each reference.

### Operations running together

#### component-61

While one account work holds a claim on an account under the backdating limit, when another account work that claims asks for the same account, the system shall make the later one wait until the first has ended and then read the account as the first left it.

- This holds for a second run of the same operation as well.

#### component-62

While one account work is in progress on an account and no claim keeps another away, when a second account work starts on the same account, the system shall let both proceed from what each has read, and settle them when they save:

- The second to save finds that the account's edition is no longer the one it read, and is refused as a whole, entries included.
- Where a request started it, it is carried out again from its first read [[component-12](#component-12)]; where a scheduled run did, the run records a failure.
- This holds for any two of deposit, withdrawal, interest posting for one account, undoing, reversal, correction, charge, activation, closing, deposit account operations, dividend payout, dormancy work, client transfer, outside payment, transfer, hold, release and interest calculation, for two runs of the same one, and where only one of the two claims the account.
- An account work that saves no change to the account itself does not raise the edition and does not refuse another.

#### component-63

While a transfer is in progress on one of its two accounts, when another operation works on the other account, the system shall let both proceed, and settle them for each account as for any two account works [[component-62](#component-62)].

- Two transfers in opposite directions between the same accounts can each wait for the other; the store then refuses one of them as a whole.

#### component-64

While the interest posting for all savings accounts is in progress on an account, when account work starts or ends on the same account, the system shall let both be held:

- The posting neither claims the account when it reads it, nor compares or raises the account's edition when it writes.
- Where account work ends between the posting's read and its write, its movements and entries stay; the totals, the interest dates and the parts of the movements that the posting read are then written over from the earlier reading.
- Where the posting ends between account work's read and its save, account work is not refused; the values it changed are written over those of the posting, and movements added by both stay.
- While either is writing, the other's write of the same record waits for it to end.

#### component-65

While a scheduled run is in progress, when the schedule or a person starts the same run again, the system shall not start it: the later start is dropped.

- The mark that a run is in progress is taken by one starter at a time, and is cleared when the run ends or is scheduled afresh.
- Where taking the mark fails after its repeated tries, the run starts without it.
- Different runs can be in progress at once; on one account they meet as account works do [[component-62](#component-62)] or as the interest posting does [[component-64](#component-64)].

#### component-66

While one run of the interest posting for all savings accounts is in progress, when a page of accounts has been read twice, the system shall work on it twice, one page after the other and each from its own reading, and hold what each adds [[component-22](#component-22)].

- Slices of the same page never share an account.

#### component-67

While a product's accounting rule or mappings are being changed, when a movement of the product is booked, the system shall let both proceed, neither waiting for the other:

- Booking uses the rule read with the account and the mapping found at each search, so it may use those from before or after the change.
- A mapping that is not found ends the operation in failure.
- The interest posting for all savings accounts uses the GL accounts read with the page.
- Two changes of the same product are settled by the store, the later one writing after the earlier; both can add a mapping for the same name.

#### component-68

While an organization activity's GL account or a payment type is being changed or removed, when a movement is booked, the system shall let both proceed; booking uses what it finds at its search, and fails or is refused where the activity then has none.

- Two additions for the same activity cannot both be held; the later is refused.

#### component-69

While a movement is being booked, when a GL account it uses is changed or deleted, the system shall let both proceed except that an account named by an entry cannot be removed:

- Deletion waits for the entry to be held or undone, and is then refused or done.
- An entry for an account already removed is refused, and with it the operation.
- A change of name, type, use or disabled state does not hold back booking.

#### component-70

While a movement is being booked, when an accounting closure for the office is added or removed, the system shall let both proceed; booking uses the latest closure it read at its start, and the closure does not look for bookings in progress.

- Two closures for the same office and date cannot both be held; the later is refused.

#### component-71

While savings movements are being booked, when entries are added by other parts, running balances are worked out or reports are read, the system shall let all proceed.

- Two workings-out of running balances at once are kept apart only as scheduled runs [[component-65](#component-65)]; one asked for by a person for an office can run beside them.
- None of them changes the account, side or amount of a savings entry.

#### component-72

While an operation is in progress, when an organization setting is changed, the system shall let both proceed, the operation keeping each value from when it read it.

#### component-73

While a request is in progress, when the same action on the same subject is sent with the same key, the system shall refuse the later one or, once the first has finished, return its result, so that one key never adds a movement twice [[component-12](#component-12)].

- Requests with different keys, or for which the sender gave none, are different requests.

## Verification
