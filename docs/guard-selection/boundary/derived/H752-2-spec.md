<!-- SPDX-License-Identifier: Apache-2.0 -->
<!-- SPDX-FileCopyrightText: 2026 SubLang International <https://sublang.ai> -->

# component: Savings interest postings and what changes them

## Intent

Describe the savings transactions and accounts that interest posting reads and leaves, every operation that reads or changes them, and how those operations meet on one account.

- A live transaction is one not marked reversed.
- An interest posting is a savings transaction of the kind "interest posting" (a credit) or "overdraft interest" (a debit).
- An on-request run posts interest for one account because a person or program asked for it, a repost is a posting pass that another operation starts, and the scheduled run is the daily job that posts interest for all active accounts.
- The business date is the system's "today".

## External Behavior

### Held

#### component-1

The system shall hold each savings transaction as one record of an account:

| Part | Values |
| --- | --- |
| Number | given by the system when first stored, never reused; the only part that makes one transaction distinct |
| Account, office | the account it belongs to and that account's office when it was made |
| Kind | deposit, withdrawal, interest posting, overdraft interest, withholding tax, fee or charge kinds, waiver, dividend, accrual, office-transfer kinds, hold, release, write-off or escheat |
| Date | the day it counts for |
| Amount | up to six decimals; an interest posting and an overdraft interest carry a positive or zero amount, the kind giving the direction |
| Reversed mark | off when made; an operation that reverses the transaction sets it on, and the scheduled run stores it as it read or set it [[component-17](#component-17)] |
| Reversal-entry mark | on for a record that only documents the reversal of another transaction, which it names; such a record is itself not marked reversed |
| Manual mark | on for an interest posting whose period ends the day before a manual cutoff date |
| Overdraft part | the part of the amount that used or repaid overdraft |
| Running balance, balance end date, number of days, cumulative balance | derived from the account's other transactions and rewritten on recalculation |
| Shared reference | text shared by transactions made together; may be absent and may repeat |
| External number | chosen by the caller; absent or unique among all savings transactions |
| Entered-on date, maker, changer and their times | the business date and the users at the time of entry or change |

- Two live transactions of the same account, kind and date can both be held: nothing held refuses the second.

#### component-2

The system shall hold each savings account as one record distinct by its number:

| Part | Values |
| --- | --- |
| Type | savings, fixed deposit or recurring deposit |
| Status and sub-status | submitted, approved, active, transfer in progress, transfer on hold, closed and other end states; none, inactive, dormant, escheat, or blocked for credit, debit or both |
| Activation date, interest start date | the interest start date may be absent, and the activation date then stands for it |
| Interest terms | yearly credit rate, compounding, posting frequency, calculation method, days in year, lowest balance that earns interest |
| Overdraft terms | allowed or not, limit, yearly overdraft rate, lowest overdraft that bears interest |
| Withholding tax | applied or not, with the tax group |
| Totals | deposits, withdrawals, interest earned, interest posted, overdraft interest, each fee kind, penalties, withheld tax, and the balance they add up to |
| Last interest calculation date, interest-posted-until date | the business date of the last calculation; the date of a live interest posting of either kind |
| Amounts on hold, accrued-until date | set by holds, releases and the accrual run |
| Version | a whole number that starts at 1 and rises by one with each stored change to the account's own parts |

- A stored change to a transaction alone does not raise the version.

#### component-3

The system shall treat the following as the effect of an interest posting on the balance: a live interest posting adds its amount and a live overdraft interest takes its amount away, while a reversed transaction and a reversal entry count for nothing.

#### component-4

The system shall hold the following settings for all accounts, each of which an administrator can change at any time:

| Setting | Effect | As installed |
| --- | --- | --- |
| Period-end dating | on: a posting is dated the last day of its period; off: the day after | off |
| First month of the financial year | places quarterly, half-yearly and yearly period ends | January |
| Back-dated transactions before posted interest | allowed: an operation reads all of an account's transactions; not allowed: "recent-only reading", an operation reads only transactions dated from the interest-posted-until date on | allowed |
| Look-back days | under recent-only reading, reads that many more days back | off, 0 |
| Reversal entries | on: a repost after a deposit or withdrawal adds a reversal entry for each posting it reverses | off |
| Accounts per thread and threads | size of the scheduled run's pages and shares | 100 and 10 |

#### component-5

The system shall hold for each savings product with accounting which ledger account serves each purpose, among them savings control, interest on savings, overdraft portfolio, interest payable and interest receivable, each present or absent.

#### component-6

The system shall hold for the scheduled run one record with its timetable, whether the timetable is active, its next start, its last start, whether it is marked as running, and its last error:

- As installed the timetable is active and starts the run every day at midnight.

#### component-7

The system shall hold one record for each request to change something, made distinct by action, target kind and request key, with its state (under way, done, failed or awaiting approval) and the answer it gave.

#### component-8

The system shall hold for each stored savings transaction with accounting a balanced pair or more of ledger entries that name the transaction, and for its later reversal entries that undo them, except where an operation below says it writes none.

### Operations

#### component-9

When any operation divides an account's time into interest periods up to a date, the system shall make the periods in this order:

1. Start at the interest start date, or at the activation date where none is held.
2. End the period at the last day given by the posting frequency; for monthly posting that is the last day of the calendar month.
3. Among the manual cutoff dates, take the first in the list that lies after the period's start and not after its end, and end the period on the day before it.
4. Start the next period the day after, and repeat until a period starts after the up-to date; the last period may end after that date.

- A cutoff date equal to a period's start divides nothing.
- The manual cutoff dates are the dates carried by the live interest postings of either kind with the manual mark, followed by the date of the present request where it names one.
- A period is manual where the day after its end is a manual cutoff date.
- The posting date is the period's last day with period-end dating and the next day without it.

#### component-10

When an on-request operation recalculates an account, the system shall do the following on the copy it has read, storing nothing yet:

1. Go through the transactions by date, then time of making, then number, and set each running balance and overdraft part; reversed transactions and reversal entries get empty balances.
2. Where interest applies and a stored transaction other than an accrual has a non-zero overdraft part that differs from the new one, mark it reversed and add an equal transaction with the new overdraft part, with a reversal entry where the operation asks for them; this includes interest postings.
3. Where the credit rate is not zero, or overdraft is allowed with a limit and a rate that are not zero, divide the time into periods [[component-9](#component-9)] and work out one net amount for each period from the balances of all live transactions other than interest postings, with posted interest entering as compounding directs.
4. Set interest earned and the last interest calculation date, then the totals, the balance and the interest-posted-until date from the transactions; where no live posting is among those read, the interest-posted-until date keeps its value.

- Under recent-only reading the balance starts from the last known balance before the transactions read.
- The recalculation adds no interest posting for a period.

#### component-11

When an on-request run or a repost makes its posting pass, the system shall do the following on the copy of the account it has read, storing nothing yet:

1. Recalculate the account up to the business date, or up to maturity for a recurring deposit that matures earlier [[component-10](#component-10)]; without any period the pass ends here.
2. For each period in order whose posting date is not after that date, look for an interest posting on the posting date [[component-38](#component-38)].
3. None found: add an interest posting for an amount of zero or more, or an overdraft interest for the opposite of a negative amount, and add withholding tax where the account applies it and the amount is above zero.
4. One found with the same signed amount: leave it.
5. One found with another signed amount: mark it reversed, add a reversal entry where the operation asks for them, mark reversed the withholding tax found for that date [[component-39](#component-39)], add the new posting as in step 3, and add new withholding tax only where an old one was found.
6. Where anything was added, set all running balances again as in steps 1 and 2 of the recalculation.
7. Set the totals, the balance and the interest-posted-until date.

- Each period has one net amount whether or not overdraft is allowed and an interest receivable ledger account is present.
- A live posting whose date is no longer the posting date of any period is left as it is, and so is a second live posting on a posting date.

#### component-12

When a person or program asks to post interest on one savings account, the system shall run these steps as one all-or-nothing change:

1. Check the request: known fields only, an external number of at most 100 characters.
2. Read the settings and the account with its transactions [[component-36](#component-36)].
3. Refuse where the client or group is not active, or where recent-only reading is on and the date given lies before the interest-posted-until date less the look-back days.
4. Where the request is "as on" a date, refuse a missing date, a date before activation, a date before any transaction read, reversed ones included, and a date after the business date.
5. Where neither the credit rate is above zero nor overdraft is allowed with a rate above zero, change nothing and succeed.
6. Make the posting pass up to the business date, with the "as on" date as a further manual cutoff date and without reversal entries [[component-11](#component-11)].
7. Give the external number, where one was sent, to the new manual posting dated the given date, or else to the last new manual posting; where there is none it is dropped.
8. Store the new transactions, then the changed transactions and the account with its version check [[component-45](#component-45)], then the ledger entries.
9. Announce that interest was posted.

| End | What is left held |
| --- | --- |
| Success | all changes of the pass |
| Refusal or failure at any step, or a stop partway | the account and its transactions as before the request; the record of the request stays |

- The request exists in two forms, an account action and a transaction action, which run the same steps.
- The "as on" date sets a division, not the last day of the run: every period with a posting date up to the business date is posted.

#### component-13

When a person or program asks to post interest on a fixed or recurring deposit, the system shall read the account with all its transactions without exclusive reading, refuse an inactive client or group, make the posting pass up to the business date with no manual cutoff of its own [[component-11](#component-11)], and store the account, its transactions and the ledger entries as one all-or-nothing change.

#### component-14

When the timetable, a person or a program starts the scheduled run, the system shall decide in one short change of its own whether it goes ahead:

1. Read the run's record exclusively.
2. Do not start where it is marked as running, or where the timetable asks for it before the next start held.
3. Where the timetable asks for it while the scheduler is suspended, do not start and note the missed start.
4. Otherwise mark it as running and go ahead.
5. When the run ends in any way the system sees, record the end, the outcome and the next start, and clear the mark.

- Where this change fails for a clash with another change, it is tried up to three times; where every try fails, the run goes ahead without the mark having been set by it.
- The mark is also cleared when the timetable is set up again, which happens at start-up and when a person changes the timetable, but not when missed starts are caught up after a suspension.
- What a server that stops partway leaves in the mark until its next set-up is the mark as it stood.

#### component-15

While the scheduled run is under way, the system shall read accounts in pages, holding no account back from other operations:

1. Read the setting for recent-only reading once for the whole run.
2. Take up to threads × accounts-per-thread active accounts of any type with a number above the last one read, in no stated order.
3. Of these, keep the accounts whose interest-posted-until date is absent or before the business date and that have at least one transaction to read.
4. Read each account and its transactions in one reading, with its version, terms, totals and ledger accounts; under recent-only reading only transactions dated from the interest-posted-until date, or else from activation.
5. Go on from the highest number kept, reading up to two further pages ahead while earlier ones are worked on, until a page keeps none.

- The copy carries no manual mark, no reversal-entry mark and no interest start date: every transaction in it counts as not manual and as no reversal entry, and interest starts at activation.
- Under recent-only reading with an interest-posted-until date, interest starts at that date, the transactions up to and including the first live posting read are set aside, and that posting's running balance is the opening balance.

#### component-16

While the scheduled run is under way, the system shall work out each account's postings on its copy [[component-15](#component-15)], storing nothing yet, as follows:

1. Do nothing where neither the credit rate is above zero nor overdraft is allowed with a rate above zero.
2. Set running balances and overdraft parts; where a transaction other than an accrual has an overdraft part that differs from the new one, mark it reversed and add an equal one with the new overdraft part.
3. Divide the time up to the business date into periods [[component-9](#component-9)], with no manual cutoff dates since the copy carries none.
4. Where overdraft is allowed and an interest receivable ledger account is present, work out up to two amounts for each period, one from the transactions with a balance below zero and one from those with a balance above zero, the kind that comes first in the period being worked out first; otherwise work out one net amount from all.
5. Leave out an amount that has no transactions behind it or whose opening and closing balances are both zero.
6. For each amount whose posting date is not after the business date, look for an interest posting [[component-38](#component-38)].
7. None found: add an interest posting for zero or more, or an overdraft interest for the opposite of a negative amount.
8. One found with the same signed amount: leave it.
9. One found with another signed amount: mark it reversed, mark reversed the withholding tax found for that date [[component-39](#component-39)], and add the new posting.
10. Set the running balances again where anything was added, then the totals, the balance and the interest-posted-until date.

- The copy carries the tax group without its rates, so the scheduled run adds no withholding tax.
- It adds no reversal entry.
- A live posting on another date, or of the kind not looked for, is left as it is.

#### component-17

While the scheduled run is under way, the system shall store the results of one thread's share of a page as one all-or-nothing change for that share:

1. Work out every account of the share [[component-16](#component-16)]; where one account fails, store nothing for the whole share.
2. Where no account of the share has a new transaction with an amount other than zero, store nothing and end.
3. Store each account's totals, balance and dates and raise its version, but only where its version is still the one read; leave out every account where it is not, with a warning in the log.
4. For the accounts that remain, store the new transactions other than those of zero, each with a new reference of its own.
5. Write back every transaction that was read, by its number and without comparing it with what is now stored: reversed mark, amount, overdraft part, balances, and the reversal-entry mark as off.
6. Read the new transactions back by their references to learn their numbers.
7. Write two ledger entries for each new transaction where the savings control and interest on savings ledger accounts are present.

- The interest-posted-until date stored is the last interest calculation date where the account has none.
- No ledger entry is written for a transaction the run marks reversed.
- Under recent-only reading the ledger accounts are not part of the copy.

| End | What is left held |
| --- | --- |
| Success | all accounts of the share but those left out in step 3 |
| Failure or a stop partway | nothing of the share; shares already stored stay stored |

#### component-18

When the scheduled run has gone through its pages, the system shall end it as finished, also where a share failed, was left out in part or stored nothing, with the failure only in the log:

- A failure to read a page while others are worked on is logged in the same way and ends the reading ahead.
- An account left out or failed keeps its interest-posted-until date and is read again by a later run.

#### component-19

When a deposit, withdrawal, forced withdrawal, dividend or the savings side of a money transfer is made on an account, the system shall run these steps as one all-or-nothing change:

1. Read the account with its transactions [[component-36](#component-36)] and refuse where it is not active, is blocked for this direction, or the entry breaks the account's rules.
2. Add the transaction, with its withdrawal fee where one applies, on the copy.
3. Where it is dated before a posting [[component-40](#component-40)], repost with reversal entries as set and no manual cutoff of its own [[component-11](#component-11)]; otherwise only recalculate [[component-10](#component-10)].
4. For a withdrawal, refuse where the balance rules are broken.
5. Store the new transaction, then the other transactions and the account with its version check, then the ledger entries.

- It is started by a person or program directly, by several requests sent together, a file import, a payment switch, a standing instruction, a loan payment or payout, a guarantee, a collection sheet, a share dividend, a group deposit, the daily transfer of deposit interest to a linked account, an account's opening deposit or the closing of an account.
- A refusal or failure leaves the account and its transactions as before; where the caller wraps several steps in one change, all of them are undone.

#### component-20

When a person or program asks to reverse a transaction with a reversal entry, the system shall run these steps as one all-or-nothing change:

1. Read the account with its transactions [[component-36](#component-36)] and the transaction, or for a bulk request every transaction with the same reference [[component-37](#component-37)].
2. Refuse an unknown transaction, one of a money transfer, an account that is not active or cannot be changed, and one already reversed.
3. Mark each reversed and add a reversal entry for each.
4. For each, where it calls for it and is dated before a posting [[component-40](#component-40)], repost with reversal entries [[component-11](#component-11)]; otherwise recalculate [[component-10](#component-10)]; then check the back-date and balance rules.
5. Store the account, the transactions, the reversal entries and the ledger entries.

- The transaction may itself be an interest posting.

#### component-21

When a person or program asks to undo a transaction, the system shall run these steps as one all-or-nothing change:

1. Read the account with all its transactions without exclusive reading, and the transaction [[component-37](#component-37)].
2. Refuse an unknown transaction, one of a money transfer, an account that is not active or cannot be changed, and one dated before the interest-posted-until date less the look-back days under recent-only reading.
3. Mark it reversed, and with a withdrawal also its live withdrawal fee.
4. Where it calls for it and is dated before a posting [[component-40](#component-40)], repost without reversal entries [[component-11](#component-11)]; otherwise recalculate [[component-10](#component-10)].
5. Refuse where the balance rules are broken; otherwise store the account, its transactions and the ledger entries.

- The transaction may itself be an interest posting, and one already reversed is not refused.
- Undoing a transaction on a fixed or recurring deposit follows the same steps on that type of account.

#### component-22

When a person or program asks to correct a deposit or withdrawal, the system shall run these steps as one all-or-nothing change:

1. Read the transaction and refuse one that is unknown, reversed, of another kind or part of a money transfer.
2. Read the account with all its transactions without exclusive reading and refuse one that is not active or cannot be changed.
3. Mark the old transaction reversed, and its live withdrawal fee, and add the new transaction.
4. Where the old or the new date is before a posting [[component-40](#component-40)], repost without reversal entries [[component-11](#component-11)]; otherwise recalculate [[component-10](#component-10)].
5. Refuse where the balance rules are broken; otherwise store the account, its transactions and the ledger entries.

- A correction on a fixed or recurring deposit follows the same steps on that type of account.

#### component-23

When a person or program asks to calculate interest on an account, the system shall read the account with its transactions [[component-36](#component-36)], recalculate it up to the business date without posting any period [[component-10](#component-10)], and store the account, any transactions replaced in the recalculation and their ledger entries as one all-or-nothing change.

#### component-24

When a charge on an account is paid or waived, by request or by the daily runs for due charges and annual fees, the system shall run these steps as one all-or-nothing change:

1. Read the charge [[component-42](#component-42)] and the account with its transactions, for a waiver exclusively under recent-only reading as far as the transactions go.
2. Change the charge and add the payment or waiver transaction.
3. Where the payment date or the charge's due date is before a posting [[component-40](#component-40)], repost without reversal entries [[component-11](#component-11)]; otherwise recalculate [[component-10](#component-10)].
4. Refuse where the balance rules are broken; otherwise store the account, its transactions and the ledger entries.

- The run for due charges pays each overdue charge until its due date is no longer past.
- A daily run takes all its charges in one all-or-nothing change, going on after a failed one and failing at its end.
- Making a recurring charge inactive by request changes the charge alone, after undoing the payments made for periods still to come [[component-21](#component-21)].

#### component-25

When a person or program activates an approved account, the system shall read it without exclusive reading, set it active, make the opening deposit where one is required [[component-19](#component-19)], take the charges due at activation, repost where the activation date is before a posting and otherwise recalculate [[component-11](#component-11)] [[component-10](#component-10)], and store all of it as one all-or-nothing change.

#### component-26

When a person or program closes a savings account, the system shall run these steps as one all-or-nothing change:

1. Read the account with all its transactions without exclusive reading and refuse where the closing rules are broken or a loan or other active account is linked to it.
2. Where the request asks for the interest check, refuse unless a live interest posting of either kind is dated the closing date.
3. Where the request asks for it and the balance is above zero, withdraw the balance dated the closing date [[component-19](#component-19)].
4. Set the account closed and store it.

- Closing posts no interest by itself other than by a repost in step 3.
- A group savings closing does this for each member account in turn.

#### component-27

When a fixed or recurring deposit matures or is closed, by request or by the daily maturity run, the system shall run these steps as one all-or-nothing change, which the daily maturity run makes one change for all its accounts:

1. Read the account with all its transactions without exclusive reading.
2. At maturity, for each period up to the maturity date look for a posting on its posting date, or on the maturity date where that comes first [[component-38](#component-38)]; none found, add an interest posting of the period's amount whatever its sign; found with another amount, mark it reversed and add one.
3. When closed before maturity, add one interest posting dated the closing date for the interest due less the total already posted, leaving every earlier posting as it is.
4. Apply withholding tax on the total interest where the account applies it, recalculate the balances, and store the account, its transactions and the ledger entries, with the payout or renewal the person chose.

#### component-28

When a client or group with savings moves to another office, the system shall, for each step that starts, withdraws or accepts the move, add an office-transfer transaction to each account, set the account's status, recalculate up to the transfer date [[component-10](#component-10)] and store the account, its transactions and the ledger entries, while a rejection only sets the status.

#### component-29

When the accrual run starts, by its timetable or by request, the system shall go through the accounts due in one all-or-nothing change for all of them, reading each without exclusive reading and adding an accrual transaction for each period whose last day has no live accrual:

- It takes the manual cutoff dates from the live manual postings and adds or changes no interest posting.
- An account with overdraft but no interest receivable ledger account is passed over.
- Where any account fails, the run fails.

#### component-30

When the daily inactivity run starts, the system shall, for each account whose last activity is long enough ago, mark it inactive with its inactivity charges and new running balances, mark it dormant, or move its balance out by an escheat transaction, reading each account without exclusive reading and storing all of them as one all-or-nothing change.

#### component-31

When a person or program puts an amount on hold or releases it, the system shall read the account with its transactions [[component-36](#component-36)], add a hold or release transaction with its running balance, change the amount on hold and store both as one all-or-nothing change, without recalculating interest.

#### component-32

When a person or program blocks or unblocks an account, sets its officer or its withholding tax, or a further run notes the last business date closed for it, the system shall store that change to the account alone, leaving every transaction as it is.

#### component-33

When a person or program enters, changes, approves, rejects, withdraws or deletes an account application, the system shall make that change only while the account is in the state the action needs, always before activation, so that no interest posting is held for the account at that time.

#### component-34

When a request to change something arrives, the system shall handle it in this order:

1. Take the request key sent, or make a new one where none was sent.
2. With a held request of the same action, target kind and key: refuse where it is under way or failed, and where it is done give its earlier answer without acting again.
3. Store the request as under way in a change of its own.
4. Carry out the operation and store the answer with it as one all-or-nothing change.
5. Where the operation fails because another change came first, carry out the whole operation again from its first reading, up to three tries in all, waiting one second and then two.
6. After the last try, or at once for any other failure, store the request as failed and give the error.

- Where approval by a second person is required, the operation runs when it is approved, with the state held then.
- Where several requests are sent together as one change, the tries of step 5 are not made for each of them.

#### component-35

When a person or program views accounts, transactions, or a proposed form, or a report is run, the system shall read what is stored at that time and change nothing.

### Identification

#### component-36

When an operation uses an account, the system shall find it by its number, which matches none or one, and take its transactions as follows:

| Case | Account | Transactions |
| --- | --- | --- |
| Recent-only reading off, or an operation said to read without exclusive reading | read without holding it back from others | all, in a later reading |
| Recent-only reading on, for all other operations | read exclusively until the operation ends | those dated from the interest-posted-until date less the look-back days, or all where that date is absent, exclusively, in a later reading |

- No match ends the operation with "not found".

#### component-37

When an operation uses a named transaction, the system shall find it by its number together with the account number, which matches none or one:

- A bulk reversal takes every transaction with the same shared reference, on whatever account and in whatever state, which can be one or several.
- The withdrawal fee that goes with a withdrawal is the transaction whose number is the next one, on the same account, taken only where it is a live withdrawal fee.

#### component-38

When a posting pass looks for the interest posting of a period, the system shall take the first match in its list of the account's transactions, which can hold none, one or several:

| Pass | Matches |
| --- | --- |
| On-request run, repost, maturity | live, on the posting date, of either kind, not a reversal entry |
| Scheduled run, savings account with overdraft allowed | live, on the posting date, of the kind worked out: overdraft interest for an amount from below-zero balances, interest posting for one from above-zero balances and for a net amount of either sign |
| Scheduled run, any other account | live, on the posting date, of either kind |

- The list is ordered by date, time of making and number, with transactions added during the pass after them.
- The match does not look at the manual mark, the amount or the period's first day.

#### component-39

When a posting is corrected, the system shall take as its withholding tax the first of the withholding tax transactions that were live when the pass began and are dated the posting date, which can be none, one or several.

#### component-40

When an operation asks whether a date is before a posting, the system shall say yes where any live interest posting of either kind is dated after it, and under recent-only reading where the date is before the interest-posted-until date.

#### component-41

When the scheduled run stores its results, the system shall find each account by its number and the version read, each transaction it had read by its number alone, and each new one by the reference it was given, each of which matches none or one.

#### component-42

When an operation uses a charge, the system shall find it by its number together with the account number, which matches none or one, and take the account from the charge.

#### component-43

When the scheduled run is started or ends, the system shall find its record by the name under which it is set up in the scheduler, which matches one.

#### component-44

When a request arrives, the system shall find an earlier one by action, target kind and request key, which matches none or one.

### Together

#### component-45

When two operations other than the scheduled run, neither reading exclusively, are in progress on the same account, the system shall let both go on and settle them when they store:

| What the later one to store finds | What happens |
| --- | --- |
| It changes the account's own parts and the version is no longer the one it read | it fails, everything it did is undone, and it is tried again from its first reading [[component-34](#component-34)] |
| It changes the account's own parts and the version is still the one it read | it is stored and the version rises |
| It changes only transactions and none of the account's own parts | no version is compared, and it is stored |

- This holds for each pair among the on-request run, posting on deposits, deposits and withdrawals, reversal, undo, correction, calculation, charges, activation, closing, maturity, office transfer, accrual, inactivity, holds and account-only changes, and for each of them with a second run of itself.
- An operation started by a timetable rather than a request is not tried again; everything in the same all-or-nothing change is undone with it.
- Where the earlier one has stored but not yet ended, the later one waits for its end when it stores the same record, and then goes by the table.

#### component-46

While recent-only reading is on, when two operations that read exclusively are asked for on the same account, the system shall keep the later one waiting at its reading of the account until the earlier ends, after which it reads what the earlier left:

- These are the on-request run on a savings account, deposits and withdrawals other than at activation and closing, reversal with reversal entry, calculation, holds and releases, each with each other and with a second run of itself.
- How long it waits before it gives up is not set by the system.

#### component-47

While recent-only reading is on, when an operation that reads exclusively and one that does not are in progress on the same account, the system shall let the second read the account at any time, keep it waiting only when it stores a record the first holds, and then settle it by the version [[component-45](#component-45)]:

- A waiver reads the account without holding it back and its transactions exclusively.
- Those that do not read exclusively at all are posting on deposits, undo, correction, charge payment, activation, closing, maturity, office transfer, accrual, inactivity and account-only changes.

#### component-48

While the scheduled run is under way, when any other operation is in progress on one of its accounts, the system shall let both go on and settle them when they store:

| Order | What happens |
| --- | --- |
| The other raises the account's version after the scheduled run read the account and before it stores | the scheduled run leaves the account out and changes none of its transactions |
| The other has stored such a change but not ended when the scheduled run stores | the scheduled run waits for its end, then leaves the account out where the change stands and stores it where the change was undone |
| The other changed only transactions and not the account's version | the scheduled run stores the account and writes back the transactions it had read, as it had read or changed them |
| The scheduled run stores first | the other fails its version check where it changes the account's own parts, and is tried again; where it does not, it is stored |
| The other reads exclusively | the scheduled run still reads, and waits only when it stores |

- This holds for each operation of the preceding items, whichever setting is on.
- A change of settings or ledger accounts is taken up by the scheduled run from its next reading of them, while the setting for recent-only reading stays as first read.

#### component-49

When a second scheduled run is asked for while one is marked as running, the system shall neither start the second nor queue it:

- One server also never runs the same scheduled run twice at once on its regular timetable.
- Where the start decision failed on every try [[component-14](#component-14)], or the mark was cleared by a new set-up of the timetable, nothing else keeps two runs apart, and they meet on an account by its version as in the scheduled run's storing [[component-17](#component-17)].
- Within one run, an account belongs to one thread's share only, and shares are worked on at the same time.

#### component-50

When two requests with the same request key are in progress, the system shall refuse the later one while the first is under way, while requests with different keys or none are treated as separate and meet on the account as two operations do.

#### component-51

When a change of settings, ledger accounts or application comes while a run is in progress, the system shall let both go on:

- An on-request operation reads each setting when it needs it, and one operation can read two settings before and after a change.
- A server may use a setting as it stood up to one minute earlier where another server changed it.
- An application change or deletion and an interest operation meet on the account by its version, and each refuses an account in a state it does not allow as it stood when read.

## Verification

### component-52

When an on-request run is made on an account with interest due and then made again with nothing changed, a system test shall check on the stored records:

- each held part, and the effect of the postings on the balance [[component-1](#component-1)] [[component-2](#component-2)] [[component-3](#component-3)];
- the steps and ends of the run and its pass, with one ledger pair for each stored posting [[component-12](#component-12)] [[component-11](#component-11)] [[component-10](#component-10)] [[component-8](#component-8)];
- that the second run finds each posting and adds none [[component-38](#component-38)].

### component-53

When on-request runs "as on" several dates are made with period-end dating on and then off, a system test shall check the period ends, posting dates and manual marks against the settings [[component-9](#component-9)] [[component-4](#component-4)].

### component-54

When an "as on" run is asked for with a missing, too early or future date, a date before a stored transaction, an inactive client, or an account without interest terms, a system test shall check that each ends as stated and leaves the account as it was [[component-12](#component-12)].

### component-55

When the scheduled run is made over active, closed and already posted accounts, with and without overdraft and an interest receivable ledger account, a system test shall check:

- which accounts are read [[component-15](#component-15)];
- the amounts and kinds posted for each account [[component-16](#component-16)] [[component-5](#component-5)] [[component-38](#component-38)];
- what is stored and by what it is found [[component-17](#component-17)] [[component-41](#component-41)].

### component-56

When one account of a share fails and another's version changes after it was read, a system test shall check that the share, the account left out and the run's end are as stated [[component-17](#component-17)] [[component-18](#component-18)].

### component-57

When the scheduled run is started while marked as running, before its next start, while suspended and when free, a system test shall check the decision and the held record each time [[component-6](#component-6)] [[component-14](#component-14)] [[component-43](#component-43)] [[component-49](#component-49)].

### component-58

When a deposit or withdrawal is entered dated before and after the last posting, an integration test shall check the repost in the first case, the recalculation alone in the second, and the correction of posting and withholding tax [[component-19](#component-19)] [[component-40](#component-40)] [[component-39](#component-39)] [[component-11](#component-11)].

### component-59

When a transaction, an interest posting and a withdrawal with a fee are each reversed, undone and corrected where allowed, an integration test shall check what is marked reversed, added and reposted [[component-20](#component-20)] [[component-21](#component-21)] [[component-22](#component-22)] [[component-37](#component-37)].

### component-60

When interest is calculated, a charge is paid, waived and made inactive, and an account is activated, held, released, blocked and closed, an integration test shall check the stored account and transactions after each [[component-23](#component-23)] [[component-24](#component-24)] [[component-42](#component-42)] [[component-25](#component-25)] [[component-31](#component-31)] [[component-32](#component-32)] [[component-26](#component-26)].

### component-61

When a fixed and a recurring deposit are posted on request, brought to maturity and closed early, an integration test shall check the postings left on each [[component-13](#component-13)] [[component-27](#component-27)].

### component-62

When a client moves office and the accrual and inactivity runs are made, an integration test shall check that the stated transactions are added and no interest posting is added or changed [[component-28](#component-28)] [[component-29](#component-29)] [[component-30](#component-30)].

### component-63

When an application is entered, changed, approved, undone and deleted and accounts are viewed, an integration test shall check that no interest posting is held before activation and that viewing changes nothing [[component-33](#component-33)] [[component-35](#component-35)].

### component-64

When a request is repeated with the same key while under way, after success and after failure, an integration test shall check the answers and that the operation acted once [[component-7](#component-7)] [[component-34](#component-34)] [[component-44](#component-44)] [[component-50](#component-50)].

### component-65

While two operations on one account are each held between reading and storing, when they are released in either order with recent-only reading off and then on, an integration test on each supported database shall check which waits, fails, is tried again or is stored [[component-36](#component-36)] [[component-45](#component-45)] [[component-46](#component-46)] [[component-47](#component-47)].

### component-66

While the scheduled run is held between reading and storing, when an on-request run, an undo and a change of settings are made on one of its accounts, an integration test on each supported database shall check what each leaves held [[component-48](#component-48)] [[component-51](#component-51)].
