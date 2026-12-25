<!-- SPDX-License-Identifier: Apache-2.0 -->
<!-- SPDX-FileCopyrightText: 2026 SubLang International <https://sublang.ai> -->

# component: Interest postings on savings accounts

## Intent

Describe what the system holds about interest posted to savings accounts, every operation that reads or changes it, how each finds its records and which can be in progress together.
It covers the records that [[interest-3](interest.md#interest-3)] speaks of.

| Word | Meaning |
| --- | --- |
| posting | a credit interest or overdraft interest transaction on an account |
| live | not marked reversed |
| reversal record | a separate transaction that records the reversal of another and carries no balance effect |
| posted-till date | the date the account keeps as the last one interest was posted for |
| change number | a number on the account that rises by one with each saved change of the account |
| last-posting mode | the mode in which operations use only the transactions from the posted-till date on, in force while the setting that allows back-dated transactions before the last posting is off |
| account path | posting and correcting as done for one account by every operation but the scheduled run |
| scheduled run | the job that posts interest for all active accounts |

## External Behavior

### What is held

### component-1

The system shall hold for each savings account, made distinct by its account number, one record with these parts:

| Part | Values |
| --- | --- |
| kind | ordinary savings, fixed deposit or recurring deposit |
| status | submitted, approved, active, transfer in progress or on hold, matured, closed or another ended status, with a sub-status of none, inactive, dormant, escheated or a block |
| dates | activation, optional start of interest, optional lock-in end, and maturity for a deposit account |
| interest terms | yearly credit rate, posting frequency, compounding frequency, balance method, days in the year and least balance for interest |
| overdraft terms | allowed or not, limit, yearly overdraft rate and least overdraft for interest |
| withholding | on or off, with an optional tax group |
| totals | deposits, withdrawals, fees, penalties, credit interest earned, credit interest posted, overdraft interest, withheld tax and the account balance |
| progress | last interest calculation date, posted-till date and the date accrued to, each possibly empty |
| change number | a whole number |

### component-2

The system shall hold for each account any number of transactions, each made distinct only by its own number, with these parts:

| Part | Values |
| --- | --- |
| kind | deposit, withdrawal, credit interest, overdraft interest, withheld tax, accrual, fee or charge, waiver, dividend, hold, release, transfer step, escheat and others |
| date and entry date | the date it counts from, and the business date on which it was entered |
| amount | its size, with its effect on the balance given by its kind; below zero only where a deposit account closed early has had more interest posted than is due [[component-31](#component-31)] |
| reversed | yes or no |
| reversal record | yes or no, with the number of the transaction it reverses |
| manual | yes or no |
| overdraft part, running balance, balance end date, days and cumulative balance | derived from the account's other transactions |
| reference | a text shared by the transactions made by one request, or empty |
| external identifier | optional, and unique among all transactions |

### component-3

The system shall hold each posting as a transaction [[component-2](#component-2)] of the credit interest or overdraft interest kind, where nothing held prevents two live postings of the same account, kind and date:

- Credit interest adds its amount to the balance and overdraft interest takes it away.
- A posting names no period; its date alone relates it to one.
- The manual mark is yes for a posting made for a period that ends the day before a manual cutoff date, and no otherwise.

### component-4

The system shall hold withheld tax as a transaction of its own on the date of the credit interest it was taken from, with its split over tax components where the account path made it and without that split where the scheduled run made it, and with no link to the posting.

### component-5

The system shall hold an accrual as a transaction dated at the end of the period it covers, with no effect on the account balance or on the interest totals.

### component-6

The system shall hold ledger entries for a savings transaction as debit and credit entries that carry the transaction's number, date and amount and a ledger account each.

### component-7

The system shall hold these installation settings, each read while an operation runs:

| Setting | Values | As delivered |
| --- | --- | --- |
| back-dated transactions allowed before the last posting | on or off; off puts last-posting mode in force | on |
| days of grace before the posted-till date | off, or a number of days | off |
| postings dated at the current period's end | on, dated the last day of the period; off, dated the day after | off |
| first month of the financial year | a month | January |
| reversal records made for reversed transactions | on or off | off |
| back-dated transactions disallowed | off, or on with a number of days tolerated | off |

### component-8

The system shall hold for each savings product a mapping from purposes to ledger accounts, among them savings control, interest on savings, interest payable, overdraft portfolio and interest receivable, each possibly absent.

### component-9

The system shall hold a business date for each installation, on which every operation bases what is due today.

### component-10

The system shall hold for the scheduled interest job one record with its timetable, whether it is active, whether it is running now, its last and next run times, and the server allowed to run it.

### Dividing and calculating

### component-11

When an operation divides an account's time for interest, the system shall make consecutive periods from a start date until a period starts or ends after the up-to date:

1. The start is the account's start of interest, or else its activation date; in last-posting mode it is the posted-till date, or that date less the days of grace on the account path, where a posted-till date is held.
2. A period's natural end follows the posting frequency: each day, month, quarter, half-year or year of the financial year, or each month, quarter, half-year or year counted from the start date.
3. A manual cutoff date later than the period's start and not later than its natural end ends the period on the day before that date, and the next period starts on that date.
4. The cutoff dates used are those that [[component-41](#component-41)] finds, taken in the order found, with the date asked for in the request last.
5. A cutoff date is used as the posting carries it, whether postings are dated at period end or on the day after.
6. The posting date of a period is its last day where postings are dated at the current period's end, and the following day otherwise.
7. A period is marked manual when the day after its last day is one of the cutoff dates.

### component-12

When an operation recalculates an account's balances, the system shall go through the transactions it has loaded, by date, entry time and number, and set the derived parts of each:

- A reversed transaction or reversal record gets zero balances.
- Each other transaction gets the running balance after it, the days its end-of-day balance lasts and the part of it met from overdraft.
- A saved transaction, other than an accrual, whose overdraft part differs from the one held is marked reversed, and a copy with the new overdraft part is added in its place.
- Postings are left out of the end-of-day balances on which interest is calculated.

### component-13

When an operation posts and corrects interest on the account path, the system shall do the following on the account and transactions it has read, before anything is saved:

1. Recalculate balances [[component-12](#component-12)], and divide the time up to the up-to date into periods [[component-11](#component-11)].
2. Calculate one net amount of either sign for each period, whether or not a ledger account for interest receivable is mapped, and rounded to the currency; no period is made unless the credit rate is not zero, or overdraft is allowed with a limit and an overdraft rate that are not zero.
3. End here, with the totals recalculated, where there is no period.
4. For each period in order whose posting date is not after the up-to date, look for the existing posting [[component-39](#component-39)].
5. With none, add a credit interest posting for an amount of zero or more, or an overdraft interest posting for the amount's size below zero, and withheld tax on an amount above zero where withholding applies.
6. With one of the same signed amount, leave it.
7. With one of another signed amount, mark it reversed, mark the withheld tax found for it [[component-42](#component-42)] reversed, add a new posting as in step 5 and, where a withheld tax was reversed, add withheld tax for the new amount; where reversal records are asked for, also add one for the old posting.
8. Leave every live posting whose date is not the posting date of a period of this division.
9. Recalculate balances again where anything was added, and set the totals.

### component-14

When an operation sets an account's totals, the system shall work them out from the live transactions it has loaded, that are not reversal records:

- With all transactions loaded, every total is worked out anew, and the balance is their sum.
- In last-posting mode, the interest and tax totals and the balance are carried on from those held as of the posted-till date, by the postings and taxes loaded after it.
- The posted-till date becomes the date of the last live posting met in the order of the loaded list, and stays as it was where there is none.

### Posting for one account

### component-15

When a person, or a program on a person's behalf, asks to post interest on a savings account, optionally as of a date and with an external identifier, the system shall post what is due up to the business date in one saved step:

1. Read the account and its transactions [[component-38](#component-38)], [[component-46](#component-46)].
2. Refuse where the account is not found, or its client or group is not active.
3. Refuse a given date that is before the posted-till date less the days of grace in last-posting mode, or earlier than the setting that disallows back-dated transactions tolerates.
4. Where the request is as of a date, refuse a missing date, a date before the account was submitted or activated, a date before that of any transaction read, reversed ones and postings included, and a date after the business date.
5. Change nothing on the account, and still report success, where the credit rate is not above zero and overdraft is not allowed with a rate above zero.
6. Post and correct on the account path [[component-13](#component-13)] with the business date as the up-to date, no reversal records, and the given date as an added cutoff where the request is as of a date.
7. Give the external identifier to one new posting [[component-45](#component-45)].
8. Save the new transactions, the changed transactions and the account, and add ledger entries [[component-36](#component-36)].

- A request as of a date also posts periods that end after that date's cutoff and whose posting date has come by the business date.
- The account's status is not among the checks.
- On refusal, or when it stops before the end, everything held stays as before the request.

### component-16

When interest posting is asked for on a fixed or recurring deposit account, the system shall post on the account path [[component-13](#component-13)] up to the business date in one saved step, without cutoff date or reversal records, refusing where the client or group is not active:

- For a recurring deposit the up-to date is at most the day before maturity.
- On refusal or stopping partway, everything held stays as before.

### The scheduled run

### component-17

When its timetable comes due, a missed time is caught up on start-up, or a person starts it, the system shall claim the scheduled interest job before running it:

1. Read the job's record for this job alone, other claims waiting.
2. Drop this start where the job is marked running, or where a timetable start finds the next run time still to come.
3. Leave this start unrun and mark it as missed where scheduled work is suspended.
4. Otherwise save that the job is running, as a step of its own.
5. Try again up to three times in all where another change of the record gets in the way, and go ahead with the run where none succeeds.

- When the run ends in any way the server notices, the running mark is cleared and the outcome recorded.
- The mark is also cleared when a server puts the job on its timetable, at start-up or after the timetable is changed; when missed runs are caught up after scheduled work was suspended, it is kept.
- As delivered, the timetable starts the job at midnight every day in the installation's time zone.

### component-18

When the scheduled run starts, the system shall go through the accounts it finds due [[component-43](#component-43)] one page after another, with several groups of a page handled at the same time:

1. Read once whether last-posting mode is in force.
2. Read a page of accounts with their terms, totals, change number, ledger mappings and transactions.
3. Split the page into groups, each account wholly in one group.
4. Handle each group [[component-19](#component-19)], [[component-20](#component-20)], while the next pages are already being read.
5. Go on with the next page when all groups of this one are done, until a page yields no account due.

- A group that fails is written to the server's log, and the run goes on and ends as successful.
- A run that stops partway leaves the groups already saved as saved, and the others as they were.

### component-19

When the scheduled run handles an account, the system shall work out its postings, on what the page held and before anything is saved, up to the business date:

1. Leave the account as it is unless its credit rate is above zero, or overdraft is allowed with a rate above zero.
2. Recalculate balances [[component-12](#component-12)] and divide the time into periods [[component-11](#component-11)], where no date is asked for.
3. Where overdraft is allowed and a ledger account for interest receivable is mapped, make for each period up to two parts: overdraft interest from the transactions with a balance below zero in the period, and credit interest from those with a balance above zero, the one of the first balance other than zero in the period first.
4. Otherwise make one net part of either sign for each period, treated as a credit part.
5. Make no part from no transactions, nor one that opens and closes with a balance of zero, where each part opens with the closing balance of the part before it.
6. For each part in order whose posting date is not after the business date, look for the existing posting [[component-40](#component-40)].
7. With none, add a posting, credit interest for an amount of zero or more and overdraft interest below zero, and withheld tax on an amount above zero where withholding applies to an ordinary savings account.
8. With one of the same signed amount, leave it; with one of another, mark it and the withheld tax found for it [[component-42](#component-42)] reversed without a reversal record, add the new posting and, where a tax was reversed, add withheld tax for the new amount.
9. Leave every live posting for which no part was made.
10. Recalculate balances again where anything was added, and set the totals [[component-14](#component-14)].

- New postings carry the manual mark only where a cutoff date was found for the run.

### component-20

When every account of a group has been worked out, the system shall save the group in one saved step:

1. Save nothing for the whole group where working out any of its accounts failed.
2. Save nothing for the whole group where none of its accounts has a new transaction of an amount other than zero.
3. For each account of the group, save its totals, balance, last calculation date and posted-till date, and raise its change number, only where the change number held is still the one read with the page; an empty posted-till date is saved as the last calculation date.
4. Leave out each account whose change number differs, with a warning in the server's log and nothing of it saved.
5. For the accounts saved, add each new transaction of an amount other than zero, with a new reference and entry date.
6. For the same accounts, save the reversed mark, the amount, the derived parts and the reversal-record mark of every transaction the page held, by its number and as worked out from the page.
7. Find the added transactions again by reference [[component-44](#component-44)], and add for each one debit and one credit ledger entry where ledger accounts for savings control and for interest on savings are mapped.

- New transactions of zero are not saved.
- No ledger entry is added for a transaction marked reversed.
- Where saving fails, nothing of the group is kept; it is tried again, up to three times in all with waits of one second and then two, only where the failure to begin or to complete the saved step was a conflict with another change.

### Other changes of an account

### component-21

When someone asks to recalculate interest on an account, the system shall save the account's totals and derived balances [[component-12](#component-12)], [[component-14](#component-14)] in one saved step, without adding or correcting a posting.

### component-22

When money is put into or taken from an account, the system shall add the transaction and bring interest up to date in one saved step:

1. Read the account and its transactions [[component-38](#component-38)], [[component-46](#component-46)].
2. Refuse where the account does not allow it: not active, client or group not active, blocked, a date in the future, before activation or before the date that last-posting mode allows, or too low a balance.
3. Add the transaction, with a withdrawal fee where one applies.
4. Where its date is before the last posting [[component-48](#component-48)], post and correct on the account path [[component-13](#component-13)] up to the business date, with reversal records where the setting asks for them.
5. Otherwise recalculate only [[component-21](#component-21)].
6. Save the transactions and the account, and add ledger entries [[component-36](#component-36)].

| Set to work by | As |
| --- | --- |
| people and other programs | deposit, withdrawal, forced withdrawal and deposit for a group of accounts |
| transfers between accounts and standing instructions | a withdrawal on one account and a deposit on the other |
| payments from other institutions | a hold, a release, a withdrawal or a deposit |
| the job that moves deposit interest to a savings account | a transfer |
| the job that pays share dividends | a deposit of the dividend kind |
| an imported sheet of savings transactions | one deposit or withdrawal request for each row, each saved or refused by itself |

- On refusal or stopping partway, everything held for that request stays as before.

### component-23

When someone asks to undo a transaction of an active account, or a transfer with a side on it is undone, the system shall do so in one saved step:

1. Read the account with all its transactions, in whichever mode.
2. Refuse where the transaction is not found or its date is not allowed, and where it belongs to a transfer unless the transfer itself is being undone.
3. Mark the transaction found [[component-47](#component-47)] reversed, a posting included, and the withdrawal fee that goes with a withdrawal.
4. Where the transaction is of a kind that bears on interest and dated before the last posting [[component-48](#component-48)], post and correct on the account path [[component-13](#component-13)] without reversal records; otherwise recalculate only.
5. Refuse where a balance would not be allowed, and otherwise save the account and add ledger entries [[component-36](#component-36)].

- On refusal or stopping partway, everything held stays as before.

### component-24

When someone asks to reverse a transaction, alone or with all that share its reference, the system shall mark each reversed and add a reversal record for each, in one saved step:

- After them, for each in turn, interest is posted and corrected on the account path [[component-13](#component-13)] with reversal records where the transaction bears on interest and is dated before the last posting [[component-48](#component-48)], and recalculated only otherwise.
- The transactions and the account are saved, with ledger entries [[component-36](#component-36)].
- It is refused as an undo is [[component-23](#component-23)], and then everything held stays as before.

### component-25

When someone corrects a live deposit or withdrawal that belongs to no transfer, the system shall mark the old transaction and its withdrawal fee [[component-47](#component-47)] reversed, add one with the new date and amount, post and correct on the account path [[component-13](#component-13)] without reversal records where either date is before the last posting [[component-48](#component-48)] and recalculate only otherwise, and save all in one step:

- All transactions of the account are read, in whichever mode.
- On refusal or stopping partway, everything held stays as before.

### component-26

When a charge is paid, falls due, is waived or is ended on an account, the system shall change the charge and its transactions and, where the charge's transaction is dated before the last posting [[component-48](#component-48)], post and correct on the account path [[component-13](#component-13)], and recalculate only otherwise, in one saved step for each account:

- It is set to work by people and by the jobs that pay due savings charges and yearly fees.
- A charge that is ended undoes its payment where asked, as an undo does [[component-23](#component-23)].
- Each job goes from charge to charge, logs one that fails and goes on; at the end the due-charges job reports failure where any failed, and the yearly-fee job does not.
- Adding, changing or deleting an unpaid charge changes no transaction.

### component-27

When an account is activated, the system shall make it active, add its opening deposit and activation charges, post and correct on the account path [[component-13](#component-13)] where a posting is dated after them, and recalculate only otherwise, in one saved step:

- It is set to work by people, by opening a group of accounts, by an imported sheet of accounts and by other parts of the system that open an account for a client.

### component-28

When someone closes an account, the system shall close it in one saved step, without posting interest:

1. Refuse where it is linked to an active account, still has a balance or has a transaction after the closing date.
2. Refuse, where the request asks for this check, unless a live credit interest posting is dated on the closing date.
3. Take out the balance first, where asked, as a withdrawal [[component-22](#component-22)].
4. Set the status to closed and end its standing instructions.

### component-29

When a client with an account moves to another office, the system shall add a transfer transaction to each of the client's accounts at each step, change the account's status or office and recalculate only, in the saved step of the move.

### component-30

When a fixed or recurring deposit account reaches maturity, found by the job that updates maturities or in closing it, the system shall post interest up to the maturity date and mark it matured or closed, in one saved step for each account:

1. For each period, with a posting date after maturity set to the maturity date, look for a live posting on that date.
2. Add a credit interest posting where there is none, or mark a posting of another amount reversed and add a new one.
3. Work out withheld tax once, for the account's whole interest, on the maturity date.
4. Save the account, and add ledger entries [[component-36](#component-36)].

- The job logs an account that fails, goes on with the next and ends as successful.

### component-31

When a fixed or recurring deposit account is closed before maturity, the system shall add one credit interest posting on the closing date for the interest due at the reduced rate less the live interest posted so far, unless that is zero, leave the earlier postings as they are, and work out withheld tax once for the account's whole interest on the closing date, in one saved step with the closing.

### component-32

When the dormancy job runs, the system shall for each account long without use set its sub-status to inactive or dormant, or escheat it, each in one saved step and without posting interest:

- Becoming inactive also adds the charges for no activity and recalculates balances [[component-12](#component-12)].
- Escheating adds a transaction that takes out the balance and closes the account.

### component-33

When the accrual job runs, or accruals are asked for, up to a date, the system shall add accruals [[component-5](#component-5)] to every account due for them in one saved step for all accounts together:

- Accounts that allow overdraft are left out where no ledger account for interest receivable is mapped.
- For each account, the time from the date accrued to is divided with the live manual credit postings as cutoffs, and an accrual other than zero is added at each period's end that has no live accrual.
- It adds, corrects and reverses no posting.
- Where one account fails, the run reports failure; what is then kept of the other accounts is not shown by the code read.

### component-34

When someone holds or releases an amount, or blocks or unblocks an account or one of its directions, the system shall add a hold or release transaction where there is an amount, change the amount held or the account's sub-status, and save the account in one step, without posting interest.

### component-35

When someone changes an installation setting, the business date, a product's ledger mapping or an account's withholding, the system shall save the new value without changing any transaction or posting already held:

- Changing an account's withholding saves the account as other changes of it do.
- An account's own rates, frequencies and overdraft terms can be changed only before it is approved.

## Internal Behavior

### component-36

When an operation on the account path has saved its transactions, the system shall add ledger entries for each transaction that is new, and opposite entries for each that it marked reversed, in the same saved step and where the product keeps a ledger.

### component-37

When a person's or program's request for one operation fails because another change of the same record came between, the system shall start the whole operation again from its first read, up to three times in all with waits of one second and then two:

- A request that is part of an enclosing batch is not started again.
- After the last failure the requester gets an error, and everything held stays as the other changes left it.
- A repeated request with an identifier that was already processed is answered without running the operation again.

### Finding records

### component-38

When an operation on one account reads it, the system shall find it by its account record number, which matches none or one, and refuse the operation where it matches none:

- A posting request for a group of accounts passes on the number it was given as the account's.

### component-39

When the account path looks for the existing posting of a period, the system shall match by the period's posting date alone among the loaded live postings of either interest kind that are not reversal records, which can match none, one or several, and take the first by date, entry time and number.

### component-40

When the scheduled run looks for the existing posting of a part, the system shall match among the live postings that are not reversal records and that the page held, which can match none, one or several, and take the first in the page's order:

| Account | Match |
| --- | --- |
| ordinary savings that allows overdraft | the posting date and the kind of the part: overdraft interest for an overdraft part, credit interest for a credit or net part |
| any other | the posting date alone, of either interest kind |

### component-41

When an operation looks for manual cutoffs, the system shall take the dates of all postings that match these conditions, which can be none, one or several:

| Operation | Match |
| --- | --- |
| account path, and the accrual job | live credit interest postings with the manual mark held on the account, those from the posted-till date less the days of grace in last-posting mode; overdraft interest postings with the mark are not taken |
| scheduled run | live credit interest postings with the manual mark among those read with the page, where the page carries every stored posting without its manual mark |

### component-42

When a posting is corrected, the system shall find its withheld tax by the posting's date alone among the live withheld taxes loaded, which can match none, one or several, and take the first.

### component-43

When the scheduled run looks for accounts due, the system shall match by these conditions, which can be none, one or several, and take them all in pages:

1. A page starts from a set number of active accounts, of every kind, with a record number above that of the last account the page before yielded; the request names no order by which that number of them is chosen.
2. Of those, the accounts are kept whose posted-till date is empty or before the business date.
3. Of those, only the ones with at least one transaction appear, each with all its transactions, or with those from its posted-till date on in last-posting mode.
4. In last-posting mode the first live posting among them gives the opening balance, and it and every transaction before it in the order of date and entry time are then set aside.

- A page yields its accounts in the order of their record numbers.
- Whether a month has ended is not part of the match.

### component-44

When the scheduled run looks for the transactions it added, the system shall match by the reference it gave each, made anew at random, and take the one found for each; nothing held makes a reference unique.

### component-45

When a posting request carries an external identifier, the system shall give it to the first new manual credit interest posting dated on the date given, or else to the last new manual credit interest posting, and to none where there is no such posting.

### component-46

While last-posting mode is in force and a posted-till date is held, the system shall read for posting, deposits, withdrawals, recalculation, holds, releases and reversals only the transactions from the posted-till date on, less the days of grace where set, and take the running balance held from before them as the opening balance:

- With days of grace set, that balance is taken from the last live transaction dated one day before the days of grace begin, and it is zero where none is dated so.
- Every other operation reads all the account's transactions.

### component-47

When an operation names a transaction, the system shall find it by its number together with the account's, which matches none or one, and its companions as follows:

| Companion | Match | Taken |
| --- | --- | --- |
| withdrawal fee | the transaction of the same account numbered one higher, where it is a live withdrawal fee | none or one |
| transactions reversed with it | every transaction with the same reference | all |

### component-48

When an operation asks whether a date is before the last posting, the system shall answer yes where any live posting that is not a reversal record is dated after that date or, in last-posting mode for the operations that read by it, where the date is before the posted-till date.

### In progress together

### component-49

While one operation on an account from posting by request, deposit posting, recalculation, deposits and withdrawals, undoing, reversing, correcting, charges, activation, closing, office moves, maturity, early closure, dormancy, accruals, holds and blocks or a change of withholding is in progress, the system shall let any other of them, and a second run of the same one, be in progress on the same account:

- Each works on what it read at its start, and the one that saves the account second finds the change number changed, is refused and saves nothing.
- A refused request starts again from its first read [[component-37](#component-37)]; one inside a job counts as that account's failure and is not started again in that run.
- The accrual job saves all its accounts in one step, so its changes become visible, and other saves of those accounts can go on, only when it ends.

### component-50

While last-posting mode is in force, the system shall let only one operation from posting by request, recalculation, deposits and withdrawals, holds, releases and reversals be in progress on the same account from its first read on:

- The later one waits at its first read until the earlier one is saved or refused, and then reads what that left.
- The other operations of [[component-49](#component-49)] do not wait at their read, and meet the change number as there; their save waits for the end of the operation in progress.

### component-51

While the scheduled run has read an account and not yet saved it, the system shall let every operation of [[component-49](#component-49)] be in progress on the same account:

- Where the other is saved first, the run finds the change number changed and leaves the account out until a later run.
- Where the run saves first, the other finds the change number changed and is refused, and starts again where [[component-37](#component-37)] applies.
- Where the other is in the middle of saving the account, the run's save waits for it to end, and the reverse.
- An operation that starts after the run has saved the account's group works on what the run left.

### component-52

While the scheduled run is marked running, the system shall not run a second one, whose start is dropped and not kept for later:

- Two runs can be in progress at once where a start went ahead without its claim saved, or the mark was cleared by a start-up or a change of the timetable [[component-17](#component-17)] while a run was still going; for an account in both, the one that saves second finds the change number changed and leaves the account out.
- Groups of the same run are in progress together and share no account.
- The scheduled run and any other job can be in progress together.

### component-53

While any operation is in progress, the system shall let a change of an installation setting, the business date or a ledger mapping be in progress and be saved, and two such changes likewise:

- An operation on one account goes on with each value as it was when it read it, and may read another setting later.
- The scheduled run keeps its answer about last-posting mode, its business date and each page's ledger mappings, and reads the setting on posting dates and the financial year again for each account.
- Two changes of the same setting are both saved in turn, or the later is refused where the record's own change number shows the earlier; which of the two is not shown by the code read.

### component-54

The system shall treat each pair of operations, taken in these groups, as the items named describe:

| | One account | Scheduled run | Accrual job | Settings and mappings |
| --- | --- | --- | --- | --- |
| One account (posting, recalculation, money in and out, undo, reverse, correct, charges, activation, closing, office move, maturity, early closure, dormancy, holds, withholding) | both at once [[component-49](#component-49)], or one after the other for those named in [[component-50](#component-50)] | both at once [[component-51](#component-51)] | both at once [[component-49](#component-49)] | both at once [[component-53](#component-53)] |
| Scheduled run | as above | second dropped while the first is marked [[component-52](#component-52)] | both at once [[component-51](#component-51)] | both at once [[component-53](#component-53)] |
| Accrual job | as above | as above | second dropped while the first is marked, as for every job [[component-52](#component-52)] | both at once [[component-53](#component-53)] |
| Settings and mappings | as above | as above | as above | both at once [[component-53](#component-53)] |

## Verification

### component-55

When a savings account with deposits, withdrawals and postings is read back through the public interface together with its ledger entries, the test shall show the parts held:

- the account and its totals [[component-1](#component-1)];
- its transactions, postings, withheld taxes and accruals [[component-2](#component-2)], [[component-3](#component-3)], [[component-4](#component-4)], [[component-5](#component-5)];
- the ledger entries of each [[component-6](#component-6)], [[component-36](#component-36)].

### component-56

When interest is posted by request on accounts covering each posting frequency, each value of the dating setting and requests with and without a date, the test shall show the periods, postings and derived balances described:

- the division and posting dates [[component-11](#component-11)], [[component-41](#component-41)];
- the balances and totals [[component-12](#component-12)], [[component-14](#component-14)], [[component-21](#component-21)];
- the posting found and what is done with it [[component-13](#component-13)], [[component-39](#component-39)], [[component-42](#component-42)];
- each refusal, and the account unchanged after it [[component-15](#component-15)], [[component-38](#component-38)];
- the holder of the external identifier [[component-45](#component-45)].

### component-57

When the scheduled run is started over accounts with and without overdraft, interest receivable mapping, withholding and earlier postings, the test shall show what is saved for each:

- the accounts and transactions taken [[component-43](#component-43)], [[component-18](#component-18)];
- the parts, the postings found and those added or marked reversed [[component-19](#component-19)], [[component-40](#component-40)], [[component-41](#component-41)];
- the totals, transactions and ledger entries saved, and what is left out [[component-20](#component-20)], [[component-44](#component-44)];
- the effect of each setting and mapping [[component-7](#component-7)], [[component-8](#component-8)], [[component-9](#component-9)].

### component-58

When each other operation is performed on an account that already has postings, with dates before and after the last one, the test shall show the postings, totals and ledger entries it leaves:

- money in and out, by request, transfer and imported sheet [[component-22](#component-22)], [[component-48](#component-48)];
- undoing, reversing and correcting [[component-23](#component-23)], [[component-24](#component-24)], [[component-25](#component-25)], [[component-47](#component-47)];
- charges, activation, closing and office moves [[component-26](#component-26)], [[component-27](#component-27)], [[component-28](#component-28)], [[component-29](#component-29)];
- dormancy, accruals, holds and changes of terms and settings [[component-32](#component-32)], [[component-33](#component-33)], [[component-34](#component-34)], [[component-35](#component-35)].

### component-59

When fixed and recurring deposit accounts are posted by request, matured by the job and closed early, the test shall show their postings and withheld tax [[component-16](#component-16)], [[component-30](#component-30)], [[component-31](#component-31)].

### component-60

When last-posting mode is in force, with and without days of grace, the test shall show the transactions read and the opening balance used [[component-46](#component-46)], and the later of two operations waiting for the earlier [[component-50](#component-50)].

### component-61

When two operations of each pair of groups are held in progress on one account and then allowed to finish in either order, the test shall show what each saved and how the later ended:

- operations on one account [[component-49](#component-49)], [[component-37](#component-37)];
- the scheduled run with an operation on one account [[component-51](#component-51)];
- a change of a setting during either [[component-53](#component-53)];
- the whole table of pairs [[component-54](#component-54)].

### component-62

When the scheduled job is started while it is marked running, while scheduled work is suspended and while neither holds, the test shall show which starts run and what the job's record holds after each [[component-10](#component-10)], [[component-17](#component-17)], [[component-52](#component-52)].
