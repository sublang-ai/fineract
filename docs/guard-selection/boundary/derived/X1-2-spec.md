<!-- SPDX-License-Identifier: Apache-2.0 -->
<!-- SPDX-FileCopyrightText: 2026 SubLang International <https://sublang.ai> -->

# component: Savings interest postings

## Intent

Describe the records behind savings interest postings, every operation that reads or changes them, how each finds what it uses, and which operations can be in progress together.

These words are used throughout:

- An **entry** is one recorded movement on a savings account.
- An **interest posting** is an entry of kind *credit interest* or *overdraft interest*.
- A **counter-entry** is an entry marked as the record of another entry's reversal.
- A **live** entry is one not marked reversed and not marked as a counter-entry.
- The **business date** is the date the system works on, and **today** means the business date.
- The **posted-through date** is the date an account holds as its latest interest posting.
- **Limited history** is the way of working in which an operation uses only the entries from the posted-through date on; **full history** is the other.
- A **single-account operation** loads one account, works on it and saves it; the **daily run** is the scheduled run that posts interest on many accounts.
- A **unit of work** is a set of changes kept together or undone together.

## External Behavior

### Held

#### component-1

The system shall hold each movement on a savings account as one entry with the following parts, distinguished from every other entry only by its own number:

| Part | Values |
| --- | --- |
| Number | Assigned when the entry is first stored |
| Account and office | One of each |
| Kind | Deposit, withdrawal, credit interest, withdrawal fee, annual fee, charge waived, charge paid, dividend, accrual, client-transfer steps, written off, overdraft interest, withheld tax, escheat, amount held, amount released |
| Date | A calendar day |
| Amount | A figure in the account's currency |
| Reversed | Yes or no |
| Counter-entry | Yes or no, with the number of the entry it answers |
| Manual | Yes or no |
| Running balance, balance end date, days and cumulative balance | Worked out from the live entries |
| Overdraft part | The part of the amount that falls below a zero balance |
| Reference | None or a text; several entries may share one |
| Submission date | The business date on which it was made |
| Attachments | Payment details, charges paid, tax split |

- No combination of account, date, kind, amount, manual mark and reference is required to be unique.
- An entry is never removed from an activated account; it is marked reversed.

#### component-2

The system shall hold each posting of interest as an entry [[component-1](#component-1)] whose kind and amount give the signed interest, with no other link to the period or component it was posted for:

| Kind | Effect on the balance | Amount held |
| --- | --- | --- |
| Credit interest | Added | The interest, zero or more, or less than zero where a term deposit is closed [[component-26](#component-26)], [[component-27](#component-27)] |
| Overdraft interest | Subtracted | The interest with its sign turned, above zero |

- The manual mark is set when the period of the posting ends the day before a cut date [[component-5](#component-5)].

#### component-3

The system shall hold tax withheld from interest as an entry of kind withheld tax [[component-1](#component-1)], tied to an interest posting only by having the same account and date.

#### component-4

The system shall hold each savings account as one record with the following parts, distinguished by its own number, by a unique account number and by a unique external identifier where it has one:

| Part | Values |
| --- | --- |
| Type | Savings, fixed deposit or recurring deposit |
| Status | Submitted, approved, active, client transfer in progress or on hold, closed, rejected, withdrawn, matured, closed early |
| Sub-status | None, inactive, dormant, escheat, blocked, credits blocked, debits blocked |
| Interest terms | Nominal yearly rate, posting period (daily, monthly, quarterly, half-yearly, yearly), compounding period, calculation basis, days in the year, least balance that earns |
| Overdraft terms | Allowed or not, limit, yearly rate, least overdraft that bears interest |
| Dates | Submission, activation, interest start where given, lock-in end, closing |
| Tax | Whether tax is withheld, and the tax group |
| Totals | Deposits, withdrawals, interest earned, interest posted, fees, charges, penalties, overdraft interest, withheld tax, balance |
| Interest dates | Date of the last interest calculation, posted-through date, date accrued through |
| Change number | Raised by each single-account save that changes this record; neither compared nor raised by the daily run |

#### component-5

The system shall derive an account's posting periods afresh in each calculation, without storing them, as consecutive ranges of days formed as follows:

1. The first period starts on the interest start date, or on activation where none is given; the daily run always uses activation.
2. With limited history, the first period of the daily run starts on the posted-through date, where there is one.
3. A period ends with the last day of its posting period; quarters, half-years and years follow the month in which the financial year begins.
4. A period is cut short by a **cut date** that is after its start and not after its end: it then ends the day before the cut date, and the next one starts on the cut date.
5. The cut dates are the dates carried by the live credit interest entries marked manual, in the order the entries are held, followed by the date given to a manual run as of a date.
6. The daily run treats every stored entry as not manual, so it has no cut dates.
7. Periods are formed until one starts after today.

- The **posting date** of a period is its last day where dating at period end is switched on, and the following day where it is off.
- A period whose posting date is after today gives no posting.

#### component-6

The system shall derive the components of a period as follows, without storing them:

| Calculation | Condition | Components |
| --- | --- | --- |
| Single-account operation | Always | One: the net interest of the period |
| Daily run | Overdraft is not allowed, or the product has no interest receivable account | One: the net interest of the period |
| Daily run | Overdraft is allowed and the product has an interest receivable account | An overdraft component and a credit component |

- The overdraft component is worked out from the live entries other than interest postings whose running balance is below zero, and the credit component from those whose running balance is above zero.
- For either of the two, the entries taken are those dated in the same calendar month as the start of the period, in any year; a component with no such entry is absent.
- The first of the two is the overdraft component where the first entry of that month with a balance other than zero is below zero; the second starts from the closing balance of the first.
- In the daily run a period or component whose opening and closing balances are both zero is absent; in a single-account operation it is kept, and its interest may be zero.

#### component-7

The system shall hold these settings, one value of each for the whole organization, which can be changed at any time:

| Setting | Values | Value on installation |
| --- | --- | --- |
| Date interest at period end | On or off | Off |
| First month of the financial year | A month | January |
| Allow entries dated before the last interest posting | On gives full history, off gives limited history | On |
| Days before the posted-through date still usable with limited history | On or off, and a number of days | Off |
| Add counter-entries when entries are corrected | On or off | Off |

#### component-8

The system shall hold for each savings product at most one ledger account for each purpose, of which these are used here: interest on savings, savings control, interest payable, interest receivable and overdraft portfolio.

#### component-9

The system shall hold the daily run as one job record with these parts, distinguished by its own number, its name and its schedule key:

- Schedule, by default every day at midnight in the organization's time zone, and whether it is active.
- The server it belongs to, or any server.
- Whether it is running now, whether a scheduled start was missed, and the next and last start.
- The number of workers, by default 10, and the number of accounts per worker, by default 100.
- A history with one line for each run: start, end, success or failure, and error.

### Shared steps

#### component-10

When an account's balances are recalculated, the system shall go through its entries in the order of their dates and work out each one anew from the opening balance, as follows:

1. It clears the balance parts of each entry that is not live.
2. It gives each live entry its running balance and overdraft part.
3. Where a stored entry's overdraft part differs and the entry is not an accrual, it marks the entry reversed and adds a copy with the new overdraft part; a single-account operation instead changes the part in place where the account bears no interest or the held part is zero.
4. Where counter-entries are asked for, a single-account operation adds one for each entry it reverses in this way.
5. It gives each live entry that is not an interest posting its balance end date and cumulative balance.

- The opening balance is zero with full history, and the running balance at the start of the used entries with limited history.
- Entries dated on the same day follow the time of creation and then the number in a single-account operation, and the submission date and then the number in the daily run.
- The daily run does not read the counter-entry mark, so it works on a counter-entry as on any other entry that is not reversed.

#### component-11

When an account's interest is calculated, the system shall work out the interest of each period [[component-5](#component-5)] and component [[component-6](#component-6)] in these steps, posting nothing:

1. It recalculates the balances [[component-10](#component-10)].
2. It forms the periods and their components.
3. It works out each amount from the daily balances given by the live entries other than interest postings, the interest and overdraft terms of the account and the compounded interest of the earlier periods, and rounds it to the currency.
4. It sets interest earned to the sum of the amounts and the last calculation date to today.
5. It refreshes the totals [[component-13](#component-13)].

- A single-account operation forms no period on an account with a zero yearly rate, unless overdraft is allowed with a limit and an overdraft rate other than zero.

#### component-12

When interest is posted on an account, the system shall calculate it [[component-11](#component-11)] and then, for each period and component with a posting date not after today, in date order, take the existing live posting it finds for it [[component-36](#component-36)] and do one of the following:

| Found | Action |
| --- | --- |
| None | Adds a posting dated on the posting date: credit interest where the amount is zero or more, overdraft interest where it is below zero; and adds an entry for tax where the account withholds tax and the amount is above zero |
| One with the same signed amount | Leaves it |
| One with another signed amount | Marks it reversed, adds a new posting as above, marks reversed the first live tax entry of that date and, where there was one, adds a new tax entry |

- An overdraft interest posting is compared by the amount with its sign turned.
- A live posting whose date is the posting date of no period, and any live posting on a date after the first one found, is neither compared nor changed.
- Where anything was added, the balances are recalculated again [[component-10](#component-10)], and the totals are refreshed [[component-13](#component-13)].
- Where counter-entries are asked for, a single-account operation adds one for each posting it reverses.
- Where a single-account operation forms no period, it adds and compares nothing.
- The daily run adds no tax entry, whether or not the account withholds tax.

#### component-13

When an account's totals are refreshed, the system shall set them from its live entries as follows:

- With full history each total is the sum of the live entries of its kind.
- The balance is deposits and interest posted, less withdrawals, fees, charges, penalties, overdraft interest and withheld tax.
- With limited history the interest, overdraft interest and tax of the used entries are added to the figures held as of the posted-through date.
- The posted-through date is set to the date of the last live interest posting in the order the entries are held, and is left as it was where there is none.
- In the daily run with full history, the charge and penalty totals, and the balance derived from them, use the sums of charges waived in place of the sums of charges paid.

### Operations

#### component-14

When a person or program asks for a single-account operation, the system shall carry it out as follows:

1. It refuses a caller without permission for the operation.
2. It looks for an earlier request of the same operation with the same request key; a finished one is answered with its recorded result, a failed one is refused with its recorded error, and one in progress is refused.
3. It stores the request as in progress, in a unit of work of its own.
4. It carries out the operation and stores the request's result in one unit of work.
5. Where the operation is refused or fails, it undoes that unit of work, records the error on the request and answers with it.

- A request without a key is given a new one, so its repetition counts as a new request.
- Where the operation needs a second person's approval, the unit of work is undone, the request waits, and the operation is carried out from the start when it is approved.
- Where a save is refused because the record was changed meanwhile, or the storage reports a conflict with other work, steps 2 to 4 are carried out again from reading the account, up to three attempts in all.
- Requests sent together as one unit are kept or undone together, and their repetition covers all of them.
- Where the system stops before the end of step 4, nothing of the operation is held and the request remains in progress.

#### component-15

When a person or program asks for interest to be posted on a savings account through today, the system shall, in one unit of work [[component-14](#component-14)]:

1. Read the settings [[component-7](#component-7)].
2. Read the account and its entries [[component-33](#component-33)].
3. Refuse where the client or group is not active, or where limited history is on and the account has a posted-through date and no date was given or the date given is before the earliest usable day.
4. Finish without a change where neither the yearly rate, nor the overdraft rate of an account that allows overdraft, is above zero.
5. Post interest through today with no added cut date [[component-12](#component-12)], without counter-entries.
6. Store the new entries, then the changed entries and the account, then the ledger bookings of the new and newly reversed entries.
7. Tell subscribers that interest was posted.

- The account's status is not examined.
- It ends finished, refused or failed; in the last two cases everything held is as before.

#### component-16

When a person or program asks for interest to be posted on a savings account as of a date, the system shall act as for a run through today [[component-15](#component-15)] with these differences:

- Before posting it refuses where no date is given, where the date is before the activation date (before submission on an account not activated), where any entry it has read is dated after it, reversed ones included, or where it is after today.
- The given date is added to the cut dates [[component-5](#component-5)], so that a period ends the day before it and its posting is marked manual.
- It posts every period with a posting date not after today, including those after the given date.

#### component-17

When the daily run is due or a person asks for it, the system shall decide on its start as follows:

1. A person's request is refused, and the job marked as asked for on the wrong server, where the job belongs to another server.
2. The system reads and locks the job record [[component-39](#component-39)].
3. It skips the start where the record says the run is running; a scheduled start is also skipped where the next start is still ahead, or where scheduling is suspended, in which case it is marked missed.
4. Otherwise it marks the record as running and stores it before the run begins.
5. It fixes today for the whole run and starts it.

- Where steps 2 to 4 fail, they are tried up to three times; if they still fail, the run is started without the mark.
- A skipped start leaves no line in the history.

#### component-18

While the daily run is in progress, the system shall read the accounts to work on in pages, in ascending order of account number, as follows:

1. It reads once, for the whole run, whether history is limited.
2. It takes as many active accounts of any type above the highest number already read as workers times accounts per worker.
3. Of these it keeps those that have at least one entry to read and whose posted-through date is missing or not after yesterday.
4. It reads for each its terms, totals and dates, the ledger accounts of its product, and its entries, except the manual and counter-entry marks and the interest start date.
5. With limited history it reads the entries dated on or after the posted-through date, or after activation where there is none, and sets aside those up to and including the first live interest posting among them, whose running balance becomes the opening balance.
6. While a page is worked on, it reads up to two more pages ahead.
7. It stops reading at the first page in which no account is kept.

- Pages are read outside the units of work that store the results, without locking and without holding the accounts' change numbers.

#### component-19

When a page of the daily run has been read, the system shall divide it into groups of consecutive accounts, one for each worker, and work on the groups at the same time, treating each account of a group as follows:

1. It passes over an account whose posted-through date, as read, is yesterday or later.
2. It takes an account as read, without calculating, where neither the yearly rate, nor the overdraft rate of an account that allows overdraft, is above zero.
3. Otherwise it posts interest through today on what was read [[component-12](#component-12)], storing nothing yet.

- An account whose calculation fails does not stop the calculation of the others in its group.
- A period's amount and components follow what was read of the account, its entries and its product; the date and financial-year settings are read for each account.

#### component-20

When every account of a group has been calculated without failure and at least one new entry other than zero was made in the group, the system shall store the whole group in one unit of work, in this order:

1. The totals, last calculation date and posted-through date of each account, overwriting what is held; where there is no posted-through date, the last calculation date is stored as such.
2. Each new entry with an amount other than zero, with a reference made for it.
3. For every entry that was read, its reversed mark, amount, overdraft part and balance parts, overwriting what is held, with the counter-entry mark set to no.
4. The numbers of the new entries, read back by their references [[component-38](#component-38)].
5. Two ledger bookings for each new entry, where the product has both a savings control and an interest on savings account.

- The accounts taken without calculating are stored with the group.
- Entries stored since the page was read are not changed.
- A new posting of zero is not stored, though the posting it replaces is stored as reversed.
- No ledger booking is made for an entry the run reverses.
- Nothing is compared with what is held now, and the change numbers stay as they are.

#### component-21

When a group of the daily run cannot be calculated or stored, or made no new entry other than zero, the system shall leave held for every account of the group what was held before, reversals and dates included:

| Case | Outcome of the group | Outcome of the run |
| --- | --- | --- |
| An account's calculation failed | Nothing stored | The failure is logged and the next page is worked on |
| Storing failed | Everything of the group undone | The failure is logged and the next page is worked on |
| No new entry other than zero | Nothing stored | Goes on |

- Groups already stored, and those still working when another fails, are not undone.
- After a failure the run does not wait for the remaining groups of the page before it takes the next page.
- Where reading a further page fails, the failure is logged, the pages already read are worked on, reading is tried again with each of them, and the run ends when none is left.

#### component-22

When the daily run ends, the system shall mark the job record as not running, set its last and next start and add a line to its history:

- The line says success where all pages were gone through, including when groups or the reading of a further page failed.
- The line says failure where reading the first page or another step outside the groups failed; the groups already stored stay.
- Where the system stops during the run, the groups already stored stay, groups not finished leave nothing, and the job record still says running.

#### component-23

When a server starts, the system shall prepare the jobs that belong to it as follows:

1. It schedules each job again and sets it to not running and not missed, whatever the record said.
2. It takes up again each run recorded as interrupted by an earlier stop, from the first page and with today taken at that moment.

- A run taken up again neither reads nor sets the running mark of the job record.

#### component-24

When money is moved on a savings account, the system shall, in one unit of work:

1. Read the settings and the account with its entries.
2. Refuse where the client or group, the account or its product does not allow the movement: account not active or blocked, date after today, before activation or before the earliest usable day of limited history, amount locked in or not covered.
3. Add the entry, a withdrawal fee where one applies and, for money paid in with full history, mark reversed the accruals dated on or after its date.
4. Where the entry is dated before the last posting [[component-37](#component-37)], post interest through today [[component-12](#component-12)]; otherwise only calculate it [[component-11](#component-11)].
5. Check the balance and undo everything where it is not enough.
6. Store the entries and the account, then the ledger bookings, and tell subscribers.

- Movements are deposits, withdrawals, forced withdrawals, dividends, charges and annual fees paid, deposits on several accounts of a group, and payments from other institutions.
- They are started by people and programs, by imports of files with one request for each line, by standing orders, by loan operations and by scheduled runs [[component-31](#component-31)].
- A payment between two savings accounts is a withdrawal and a deposit in one unit of work, both with full history.
- Charges are always paid with full history.
- Counter-entries are added where the setting asks for them, except when a charge is paid.

#### component-25

When a person or program undoes, replaces or reverses an entry of a savings account, or waives a charge, the system shall, in one unit of work:

1. Read the entry [[component-34](#component-34)], the settings and the account with its entries.
2. Refuse where the entry is missing, belongs to a payment between accounts and is not undone as part of it, or is dated before the earliest usable day, where an entry to replace or reverse is already reversed, or where the account is not active or does not allow changes.
3. Make the change of the table below.
4. Where the entry is of a kind that affects interest and its date, or the new date, is before the last posting [[component-37](#component-37)], post interest through today [[component-12](#component-12)]; otherwise only calculate it [[component-11](#component-11)].
5. Check the balance and undo everything where it falls too low.
6. Store the entries and the account, then the ledger bookings.

| Request | Change | Kinds of entry | History used |
| --- | --- | --- | --- |
| Undo | Marks the entry reversed, and its withdrawal fee | Any, interest postings included | Full |
| Replace | The same, and adds a new entry with the given date and amount | Deposit and withdrawal | Full |
| Reverse | Marks the entry, or all with its reference, reversed and adds a counter-entry for each and for each posting corrected | Any, interest postings included | As set |
| Waive a charge | Adds a waiver entry | Charges | As set |

- The kinds that affect interest are deposits, withdrawals, charges, dividends and credit interest; a waiver is judged by the due date of its charge.
- An undo of an entry already reversed is not refused.

#### component-26

When interest is posted on a fixed or recurring deposit at a person's request, on its maturity or by a change on the account, the system shall post it [[component-12](#component-12)] in one unit of work, always with full history and with these differences:

- A request posts through today or the day before maturity, whichever is earlier; there is no run as of a date.
- On maturity every period is posted through maturity, with a posting date after it moved to it; every amount, below zero included, is added as credit interest, and tax is withheld from the whole interest of the deposit at once.
- Activation, a deposit, withdrawal, undo, replacement, charge or waiver posts through today where it is dated before the last posting [[component-37](#component-37)], and otherwise only calculates.
- A scheduled run marks each active deposit whose maturity has come as matured, posts its maturity interest and, for a fixed deposit, carries out what was chosen for maturity: a new deposit or payment to a savings account.

#### component-27

When a fixed or recurring deposit is closed, the system shall, in one unit of work:

1. On maturity, post the maturity interest [[component-26](#component-26)]; before maturity, work out the interest due through the day before closing and add one credit interest entry on the closing date for the difference from the live credit interest, where it is not zero, without looking for a posting on that date.
2. Withhold tax where it applies, recalculate the balances and refresh the totals.
3. Pay the balance out, move it to another account or open a new deposit with it, and close the deposit.

#### component-28

When interest is calculated without posting, or another change is made to a savings account that is not a movement of money, the system shall, in one unit of work, read the account, refuse where its state does not allow the change, make it and store it:

| Change | What it does to entries and interest |
| --- | --- |
| Calculate interest at a person's request | Calculates [[component-11](#component-11)]; needs the client or group to be active |
| Start, take back or accept a client's move to another office | Adds an entry for the step, changes the status and calculates |
| Refuse a client's move | Changes the status only |
| Hold or release an amount | Adds an entry and changes the amount on hold |
| Block or unblock the account, its credits or its debits | Changes the sub-status only |
| Add, change, remove or deactivate a charge | Changes the charges only |
| Assign or remove an officer | Changes the officer only |
| Switch tax withholding on or off | Changes that part only; used by later postings |

#### component-29

When a savings account changes its place in its life, the system shall, in one unit of work, refuse where its state does not allow it and otherwise act as follows:

| Change | Effect |
| --- | --- |
| Edit an application | Changes the terms and dates; only while submitted |
| Delete an application | Removes the account; only while submitted |
| Activate | Sets the activation date, adds an opening deposit where one is required, pays activation charges, and posts interest through today where activation is before the last posting, otherwise calculates it |
| Close | Refuses where an entry is dated after the closing date, the date is after today or, if the person asks for the check, there is no live credit interest entry on the closing date; pays out the balance where asked, as a withdrawal [[component-24](#component-24)]; refuses where the balance is not zero |
| Become inactive | Pays the charges due for it and recalculates the balances |
| Become dormant | Changes the sub-status |
| Escheat | Adds an escheat entry for a balance above zero, recalculates the balances and closes the account |

- The nominal rate, posting period, overdraft terms and start date of an account are not changed after approval, except the rate of a term deposit, which is chosen anew from its rate table for the term and amount it reaches.

#### component-30

When the accrual run is due or asked for, the system shall, in one unit of work for the whole run:

1. Read the active accounts whose product books interest as it accrues and that are not yet accrued through today.
2. Pass over a savings account that allows overdraft and has no interest receivable account.
3. For each other account, read it with full history and form the periods from the date accrued through, or activation, using the cut dates [[component-5](#component-5)].
4. Add an accrual entry on the last day of each period not in the future with interest other than zero and no live accrual on that day.
5. Store the account and its entries, then the ledger bookings.

- Accrual entries do not enter the balance or the interest of a posting.
- A failure on one account does not stop the work on the others, but the run then ends as failed and everything it did is undone.

#### component-31

When a scheduled run other than the daily run works on savings accounts, the system shall carry out its operation on one account after the other in one unit of work for the whole run:

| Run | Operation | After a failure on one account |
| --- | --- | --- |
| Pay charges due | Pays each charge due before today, period by period [[component-24](#component-24)] | Goes on, ends as failed |
| Annual fees | Pays each annual fee due [[component-24](#component-24)] | Logs it, goes on, ends as failed |
| Dormancy | Makes accounts inactive, then dormant, then escheats them [[component-29](#component-29)] | Stops, ends as failed |
| Maturity | Posts maturity interest [[component-26](#component-26)] | Logs it, goes on, ends as failed |
| Move deposit interest | Pays each live credit interest entry of a deposit not yet moved to its linked account [[component-24](#component-24)] | Goes on after a refusal or a missing balance, ends as failed; stops after any other failure |

- The accounts are listed once at the start of each kind of work, and each is read again when its turn comes.
- A run that ends as failed leaves held what was held before it, on every account.

#### component-32

When a person changes a setting, a product's ledger accounts or a job, the system shall store the change in one unit of work that changes no savings account and no entry:

- A setting [[component-7](#component-7)] or ledger account [[component-8](#component-8)] is used by each operation that reads it afterwards.
- A daily run in progress keeps the history setting it read at its start and the ledger accounts it read with each page, and uses the new value of the date and financial-year settings from the next account on.
- Suspending the scheduling stops scheduled starts only; resuming it starts the active jobs marked as missed, where the scheduler is set to do so.
- Switching a job off or changing its schedule does not stop a run in progress.

### Identification

#### component-33

When a single-account operation uses a savings account, the system shall find it by its number, or by a unique external identifier translated to it, matching none or one:

- None: the operation is refused.
- With limited history, where the operation uses it, the account and the used entries are locked until the unit of work ends, except that a waiver locks the entries only.
- With full history nothing is locked.
- The entries used are all those of the account, or, with limited history, those dated on or after the posted-through date less the days still usable.

#### component-34

When an operation uses an entry named by a caller, the system shall find it by the entry's number together with its account's number, matching none or one, and refuse where there is none:

- The fee of a withdrawal being undone or replaced is the entry with the next number after it, on the same account, and only where it is a live withdrawal fee.
- A replacement looks for such a fee after a deposit too.

#### component-35

When an operation reverses a whole set of entries, the system shall find them by the reference of the entry named, matching one or several, and take them all, with no regard to the account they belong to:

- Interest postings made by single-account operations carry no reference.
- For a named entry without a reference, every entry held without one matches.

#### component-36

When interest is posted, the system shall find the existing posting of a period by the account and the posting date alone among the entries read, matching none, one or several, and take the first in the order they are held:

| Calculation | Postings considered |
| --- | --- |
| Single-account operation | Live postings of either kind |
| Daily run on a savings account that allows overdraft | For the overdraft component, live overdraft interest; for the credit component or a single component, live credit interest |
| Daily run on any other account | Live postings of either kind |

- The tax entry to replace is found in the same way among the live tax entries of that date.
- In the daily run a counter-entry that is not marked reversed counts as live.
- An interest posting outside the entries read is not found.

#### component-37

When an operation decides whether to post interest again, the system shall compare the date of its entry with the account's postings as follows:

- With full history, the date is before the last posting where any live interest posting of either kind is dated after it.
- With limited history, it is so where the posted-through date is after it, and never where the account has no posted-through date.

#### component-38

When the daily run has stored its new entries, the system shall find each one again by the reference made for it, expecting one entry for each reference; where several have the same reference the last one read is taken, and where there is none the group fails.

#### component-39

When a job is started or its record updated, the system shall find the record by the job's number, name or schedule key, matching none or one, and refuse a request that matches none.

#### component-40

When an operation uses a setting or a product's ledger account, the system shall find the setting by its name, and the ledger account by the product and the purpose, taking a missing ledger account as none.

### Together

#### component-41

While two single-account operations concern the same savings account, the system shall let them be in progress together, or make one wait, as follows, the same operation twice included:

| The two operations | In progress together | What the later one does |
| --- | --- | --- |
| Both lock the account [[component-33](#component-33)] | No | Waits for the first to end, then reads what it left |
| At least one does not lock, and both change the account record | Yes, until one stores the account | Its save is refused because the change number has moved; it is undone, and a request is carried out again from reading [[component-14](#component-14)] |
| At least one does not lock, and the later one changes entries but no part of the account record | Yes | Stores its entries |
| On different accounts | Yes | Goes on |

- These operations are manual runs, movements of money, undo, replacement, reversal, waiver, calculation, changes of state, term deposit postings and closings, and each account of the accrual run and of the other scheduled runs.
- The operations that lock with limited history are manual runs, deposits, withdrawals, reversals, holds and releases, and calculation at a person's request; all others do not.
- A lock held by one operation makes the other wait when it stores the same account or entries, not when it only reads them.
- A scheduled run whose save is refused does not try again.

#### component-42

While a single-account operation and the daily run concern the same savings account, the system shall let both be in progress together, with nothing keeping them apart and neither refused because of the other:

| Order | What the later one does |
| --- | --- |
| The operation stores after the page was read and before the group is stored | The group overwrites the account's totals and dates and the entries it had read with its own results, adds its new entries, and leaves the entries the operation added |
| The group is stored after the operation has read the account and before it is stored | The operation's save is accepted, as the change number has not moved; it stores those parts of the account and entries that it changed, with its own results, and its new entries |
| Both store at the same moment | The second waits for the first unit of work to end, then stores what it had worked out |
| The operation reads after the group is stored | It works on what the group left |

- Requests sent together as one unit are the exception on a storage that refuses to overwrite what changed since the unit began: the later save is refused, and the unit is carried out again.

#### component-43

While a daily run is in progress, the system shall treat a second daily run as follows:

| Second run | In progress together | What it does |
| --- | --- | --- |
| Started by schedule or request while the record says running | No | It is skipped [[component-17](#component-17)] |
| Started after its check of the record failed three times | Yes | It works on the same accounts; the group stored later overwrites and adds as in [[component-42](#component-42)] |
| Taken up again at a server's start [[component-23](#component-23)] | Yes, with a run started on this or another server | The same |
| Started after a server's start set the record to not running, while another server is still at work | Yes | The same |

#### component-44

While one daily run is in progress, the system shall let its parts be in progress together only on different accounts, each account number being read in one page and given to one group of that page:

- Groups of one page run at the same time, and with the reading of later pages.
- After a failure, groups of one page may still run while those of the next do.

#### component-45

While a setting, a product's ledger account or a job record is being changed, the system shall let every operation that uses it be in progress at the same time:

- A single-account operation or daily run uses the values it has read; nothing makes the change wait for it or makes it start again.
- Two changes of the same setting, ledger account or job record at once are both accepted, and the later one overwrites what it changes.
- A change of a job record and the start of the job wait for each other only while either stores the record.

#### component-46

While another scheduled run is in progress, the system shall let the daily run and single-account operations be in progress with it, each account being subject to the rules for the pair concerned [[component-41](#component-41)], [[component-42](#component-42)]:

- A second run of the same job is skipped as the daily run is [[component-17](#component-17)].
- Jobs that belong to the same schedule group of one server start one after the other when started by schedule.
- What a run other than the daily run has changed on one account becomes visible to others only when the whole run ends.

## Verification

### component-47

When entries, postings, tax entries and accounts are created through the public interface, the test shall verify the parts held:

- each entry is told apart by its number, and two entries alike in account, date, kind and amount are both kept [[component-1](#component-1)];
- interest above and below zero is held under its kind, with the manual mark for a cut period [[component-2](#component-2)];
- tax is held on the date of its posting [[component-3](#component-3)];
- the account holds its terms, totals and dates, and its change number moves with a deposit and not with the daily run [[component-4](#component-4)].

### component-48

Where the date setting is off or on and an account has or lacks a manual posting, when interest is posted by a request and by the daily run, the test shall verify:

- the periods and posting dates of each combination [[component-5](#component-5)];
- one component by request and, with overdraft allowed and an interest receivable account, up to two in the daily run [[component-6](#component-6)];
- the effect of each setting and its value on installation [[component-7](#component-7)];
- the use of the product's ledger accounts, present and missing [[component-8](#component-8)].

### component-49

When an account crosses zero several times and interest is calculated, posted, posted again and posted after an earlier entry is added, the test shall verify:

- running balances, overdraft parts and the copies made for changed ones [[component-10](#component-10)];
- amounts and interest earned without a new posting [[component-11](#component-11)];
- the added, unchanged and replaced postings with their tax entries, and the postings on other dates left as they were [[component-12](#component-12)];
- the totals and posted-through date [[component-13](#component-13)].

### component-50

When a request is sent, repeated with the same key, left without a key, held for approval, or meets a changed record, the test shall verify each outcome and what is held after it [[component-14](#component-14)].

### component-51

When interest is posted by request through today and as of a date, with each reason for refusal in turn, the test shall verify:

- the postings, the finish without change at zero rates and the refusals of a run through today [[component-15](#component-15)];
- the cut, the manual mark, the later periods and the refusals of a run as of a date [[component-16](#component-16)];
- the account found by number or external identifier, and refused when missing [[component-33](#component-33)].

### component-52

When the daily run is started on several pages of active accounts, among them one that fails, one with zero rates, one posted through yesterday and groups with only zero amounts, the test shall verify:

- the start and the skipped start [[component-17](#component-17)];
- the accounts read and passed over [[component-18](#component-18)], [[component-19](#component-19)];
- what is stored for a group and in what form [[component-20](#component-20)];
- that a failed group and one without a new amount leave everything as before [[component-21](#component-21)];
- the record and history at the end [[component-9](#component-9)], [[component-22](#component-22)];
- the new entries found again by reference [[component-38](#component-38)].

### component-53

When a server is stopped during a daily run and started again, the test shall verify that the job is set to not running and the interrupted run is taken up from the first page [[component-23](#component-23)].

### component-54

When each movement, correction, change of state and waiver is made with a date before and after the last posting, under full and limited history, the test shall verify:

- posting or calculation alone, refusals and stored entries for movements [[component-24](#component-24)] and corrections [[component-25](#component-25)];
- the other changes [[component-28](#component-28)] and the changes of state [[component-29](#component-29)];
- the entry, its fee and its set found [[component-34](#component-34)], [[component-35](#component-35)];
- the comparison with the last posting [[component-37](#component-37)].

### component-55

When a fixed and a recurring deposit are posted, mature and are closed on and before maturity, the test shall verify the postings, dates, tax and closing entry [[component-26](#component-26)], [[component-27](#component-27)].

### component-56

When the accrual run and each other scheduled run work on several accounts, one of which fails, the test shall verify the entries added and the outcome of the run [[component-30](#component-30)], [[component-31](#component-31)].

### component-57

When a setting, a ledger account and the job's schedule are changed before and during a daily run, the test shall verify the values used by the run and by the next operation [[component-32](#component-32)], [[component-40](#component-40)], [[component-45](#component-45)], and the refusal of an unknown job [[component-39](#component-39)].

### component-58

When several live postings stand on one posting date, the test shall verify which one a request and the daily run take, with and without overdraft allowed [[component-36](#component-36)].

### component-59

When each pair of operations is held at the point between its read and its store on the same account, the test shall verify:

- waiting, refusal and repetition of two single-account operations, under full and limited history [[component-41](#component-41)];
- what is held after each order of a single-account operation and the daily run [[component-42](#component-42)];
- skipping or overlapping of two daily runs [[component-43](#component-43)];
- separate accounts for the groups of one run [[component-44](#component-44)];
- the overlap of another scheduled run with both [[component-46](#component-46)].
