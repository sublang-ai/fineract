# component: Interest postings on savings accounts

## Intent

This package describes how savings interest postings are held, found, added, replaced and reversed, and which operations touch them.

- An entry is one line of an account's history, such as a deposit, a fee or an interest posting.
- A posting is an entry that pays credit interest or charges overdraft interest.
- A live entry is one that is neither marked reversed nor a reversal record.
- A reversal record is an extra entry that documents a reversal and names the entry it reverses.
- Today is the organization's business date.
- Limited history is an optional mode in which work on an account reads only entries from its posted-till date onward; by default the mode is off and the whole history is read.
- The account run is the interest posting done on one account by a person's request or as part of another operation, and the interest job is the scheduled posting over all active accounts.

## External Behavior

### Held

### component-1

The system shall hold for each savings account one record, distinct by its generated identifier, its account number and its external identifier where given:

| Part | Values |
| --- | --- |
| Kind | ordinary savings, fixed deposit, recurring deposit |
| State | applied, approved, active, transfer in progress, transfer on hold, matured, closed and the refused states, with the date of each step |
| Interest terms | yearly rate; compounding, posting, calculation and days-in-year choices; minimum balance for interest |
| Overdraft terms | allowed or not, limit, yearly overdraft rate, minimum overdraft for interest |
| Interest start | an optional date that replaces the activation date as the start of the first period |
| Tax | whether tax is withheld, and the tax group |
| Totals | deposits, withdrawals, fees, credit interest posted, overdraft interest, tax withheld, balance |
| Last calculation date | the day interest was last calculated |
| Posted-till date | the date of the latest live posting when the totals were last worked out, kept unchanged when there is no live posting |
| Version | a number that rises each time an account operation other than the interest job changes the record |

### component-2

The system shall hold each entry of an account as a separate record, distinct only by its generated identifier, so that several entries of one account may share kind, date and amount:

| Part | Values |
| --- | --- |
| Kind | credit interest, overdraft interest, withheld tax, deposit, withdrawal, fee, waiver, accrual, hold, release, transfer steps, dividend, closing of an unclaimed account |
| Date | the day it counts for |
| Amount | not negative; its kind says whether it adds to or takes from the balance |
| Reversed | yes or no |
| Reversal record | yes or no, with the entry it reverses |
| Manual | yes when the posting's period was ended by a requested or manual cut |
| Balance figures | balance after it, days the balance lasted, part that used overdraft |
| Reference | a text shared by entries of one movement, not required to be unique |
| Origin | branch, day entered, who made and last changed it and when |

### component-3

The system shall hold these settings, each with one current value, that decide what an operation does to postings:

| Setting | Holder | Value when first installed |
| --- | --- | --- |
| Post on the last day of the period instead of the day after | organization | off |
| Limited history | organization | off |
| Days before the posted-till date still open to change in limited history | organization | off, 0 days |
| Keep reversal records when a movement causes a correction | organization | off |
| First month of the financial year | organization | January |
| Rounding choice | organization | as configured |
| Interest receivable account and the other accounting accounts of a savings product | product | none until mapped |

### component-4

The system shall hold for the interest job one schedule record with its run times, next run time, node, worker count, group size, currently-running mark and missed-run mark, and one history record for each finished run.

### Working out periods and amounts

### component-5

When interest is worked out up to a day, the system shall divide the time from the interest start into consecutive periods, each beginning no later than that day:

- The first period begins on the interest start, or on the activation date where there is none.
- A monthly period ends on the last day of its month; the other posting choices end at their own calendar ends.
- Where a cut date lies after the period's first day and not after its last, the first such date in the list ends the period on the day before the cut date, and the next period begins on the cut date.
- The posting date is the period's last day or the day after, as the setting says [[component-3](#component-3)].
- A period is marked manual when the list of cut dates holds the day after its last day.
- The last period may end after the day asked for.

### component-6

When an account run works out periods, the system shall take as cut dates the posting date of each posting of either kind that is marked manual and not reversed, followed by the as-on date where one was requested:

| Mode | Reversal records in the list | Beginning |
| --- | --- | --- |
| Whole history | left out | the interest start or activation date |
| Limited history, no open days | included | the interest start or activation date, over only the entries read |
| Limited history, open days set | included | the posted-till date less the open days, which is also stored as the account's interest start |

### component-7

When the interest job works out periods, the system shall use no cut date, because it treats every stored posting as not manual, and begin at the interest start or activation date, or in limited history at the posted-till date where there is one.

### component-8

When an account run works out the interest of a period, the system shall produce one net signed amount for that period, rounded to the currency, from the daily balances of the live entries other than postings, with earlier periods' interest brought forward by the compounding choice, whether or not an interest receivable account is mapped.

### component-9

When the interest job works out the interest of a period, the system shall produce its amounts by these cases:

| Case | Amounts |
| --- | --- |
| Overdraft not allowed, or no interest receivable account mapped | one net signed amount |
| Overdraft allowed and an interest receivable account mapped | one amount from the entries that left a negative balance and one from the entries that left a positive balance |

- In the second case an entry belongs to the period when its month has the same name as the month in which the period begins, whatever its year or day.
- The part that comes first is the one matching the first balance other than zero in that month, and the second part opens with the balance the first one closed with.
- A part with no entries gives no amount.
- An amount whose opening and closing balances are both zero is left out.

### Operations

### component-10

When an account run posts interest, the system shall do these steps on the entries it has read:

1. Recalculate the running balances, replacing any entry whose overdraft part changed with a copy of the same date, amount and manual mark, and marking the old one reversed.
2. Work out the periods [[component-5](#component-5)], [[component-6](#component-6)] and amounts [[component-8](#component-8)], and stop where there is no period.
3. For each period whose posting date is not after the last day of the run, look for a live posting on that date [[component-34](#component-34)].
4. Where none is found, add a credit posting for an amount of zero or more, or an overdraft posting for a negative amount, and add withheld tax where the account is ordinary savings, withholds tax and the amount is above zero.
5. Where one is found with a different amount, mark it reversed, mark the tax of that date reversed [[component-35](#component-35)], add a new posting as in step 4, and add new tax only where old tax was reversed.
6. Where one is found with the same amount, leave it, whatever its manual mark.
7. Recalculate the running balances again where anything was added, then the totals and the posted-till date.

- A credit posting is compared with the amount as it stands and an overdraft posting with the amount's sign turned.
- A live posting dated on no period's posting date is not looked at and stays live.
- A second live posting on a period's posting date is not looked at and stays live.
- A reversal record is added with a correction only where the calling operation asks for it.

### component-11

When a person or program asks to post interest on one account, with or without an as-on date, the system shall carry out these steps as one unit of storage:

1. Read the account [[component-33](#component-33)] and its entries, holding both against other changes only in limited history.
2. Check the request [[component-12](#component-12)].
3. Where the yearly rate is above zero, or overdraft is allowed with an overdraft rate above zero, post interest up to today without reversal records [[component-10](#component-10)], using the as-on date only as an added cut date.
4. Store the new entries, then the account and the changed entries, checking that the account's version is still the one read.
5. Store the accounting lines for the entries added and reversed, and announce the posting.

- Success leaves all of it stored; where neither rate condition holds, success leaves everything as it was.
- A refusal, an error or a stop before the end leaves the account and its entries as they were before the request.
- An account that is not active is not refused for that reason.

### component-12

When a request to post interest on one account is checked, the system shall refuse it in these cases and change nothing:

| Case | Applies to |
| --- | --- |
| The account does not exist | every request |
| The client or group of the account is not active | every request |
| In limited history with a posted-till date, the given date is before that date less the open days, or no date is given | every request |
| No as-on date is given | as-on request |
| The as-on date is before the activation date, or before the application date where not activated | as-on request |
| The as-on date is before the date of any entry read, reversed entries included | as-on request |
| The as-on date is after today | as-on request |

### component-13

When the schedule or an operator starts the interest job, the system shall read the job's schedule record under a lock and either mark it currently running or skip the start:

| Found | Result |
| --- | --- |
| Marked currently running | skipped, not queued |
| Started by the schedule while the next run time is still ahead | skipped |
| Started by the schedule while scheduling is suspended | skipped and marked missed, to run on resuming where so configured |
| Otherwise | marked currently running and started with today's date read once for the run |

### component-14

When the interest job runs, the system shall read active accounts of every kind page by page and hand each page to parallel workers:

1. Take up to one page of active accounts with an identifier above the highest one read so far, in no stated order.
2. Of those, keep the accounts that have at least one entry and whose posted-till date is empty or not after yesterday, with all their entries, or in limited history only the entries from the posted-till date onward.
3. Split the page into one group for each worker, never splitting an account.
4. Post each group separately [[component-15](#component-15)] while further pages are being read.
5. End when a page comes back empty.

- The reading takes no lock and is finished before the group's unit of storage begins.
- A reading does not tell reversal records from ordinary entries.

### component-15

When a worker posts one group, the system shall work out each account of the group in turn from what was read earlier:

1. Skip the account where the posted-till date read is yesterday or later.
2. Leave its postings as read where the yearly rate is not above zero and there is no allowed overdraft with a rate above zero.
3. In limited history set aside the entries up to and including the first live posting, and open with that posting's running balance.
4. Follow the steps of an account run up to today [[component-10](#component-10)] with the job's periods [[component-7](#component-7)] and amounts [[component-9](#component-9)], and without reversal records.
5. For ordinary savings with overdraft allowed, look for a posting of the kind the amount belongs to; otherwise for one of either kind [[component-34](#component-34)].
6. On a correction mark the old tax of that date reversed, and add no withheld tax in any case.

- The kind of a new posting follows the sign of the amount: zero or more is credit, below zero is overdraft.
- A calculation refused by a storage conflict is tried up to three times.

### component-16

When every account of a group has been worked out without an error, the system shall store the group as one unit in this order, and only where the group holds at least one new entry with an amount other than zero:

1. Overwrite the totals, last calculation date and posted-till date of each worked-out account by its identifier, without checking or raising its version, using the last calculation date where no posted-till date is known.
2. Add each new entry with an amount other than zero, giving it a new random reference.
3. Overwrite the reversed mark, the reversal-record mark, the amount and the balance figures of every entry that was read, by its identifier, with the values worked out from the reading.
4. Read the new entries back by reference [[component-38](#component-38)].
5. Add a pair of accounting lines for each new entry where the savings control and interest expense accounts are mapped, and none for reversed entries.

- A new entry of zero is not stored, also where it was to replace a reversed posting.
- Where the group holds no new entry other than zero, nothing is stored for any account of the group, reversed marks and totals included.
- A reversal record that was read is stored back without its reversal-record mark.

### component-17

When working out or storing a group fails or stops partway, the system shall leave every account of that group as it was, log the first failure of the page, and go on with the next page:

- Other groups of the page keep running and store their own results.
- The run still ends as successful in the job history.
- A failure of the first reading ends the run as failed.
- A failure while reading a further page is logged, and the run ends after the pages already read.

### component-18

When the interest job ends or its node stops, the system shall settle the currently-running mark by these cases:

| Case | Result |
| --- | --- |
| The run ended | mark removed, history record added |
| The node stopped during the run | mark stays until that node schedules its jobs at start-up or the job is rescheduled |
| Unfinished runs found at start-up | restarted from the first account without looking at the mark, up to a configured number of tries |

- Groups stored before a stop stay stored.

### component-19

When a deposit, a withdrawal, a charge payment, a yearly fee, a due charge, a dividend or a waiver is made on an account, the system shall add its entry and then treat the postings by these cases, as one unit of storage:

| Case | Result |
| --- | --- |
| A live posting is dated after the movement; in limited history, the movement is dated before the posted-till date | an account run up to today [[component-10](#component-10)] |
| Otherwise | interest worked out for the totals, no posting added or reversed |

- A deposit or withdrawal keeps reversal records for the postings it corrects where the setting says so; the others keep none.
- A waiver counts as dated on the due date of its charge, and as before every posting where the charge has none.
- A withdrawal adds its fee entries, and a deposit or withdrawal marks accruals dated on or after it reversed.
- A refusal for the account's state or block, the date, the balance or the limited-history date leaves everything as it was.
- A movement that arrives through a transfer between accounts, a standing instruction, a payment network, an import or a batch follows this item for each savings account it touches.

### component-20

When a person changes the date or amount of an earlier deposit or withdrawal, the system shall mark the old entry and its fee [[component-37](#component-37)] reversed, add the new one, and run interest up to today where a live posting is dated after the old or the new date, or otherwise only work it out:

- It is refused, changing nothing, for an entry that is missing, reversed, of another kind or part of a transfer between accounts, for an account that is not active or whose kind forbids it, and where the balance would not allow it.

### component-21

When a person undoes an entry of an account, a posting included, the system shall do these steps as one unit of storage:

1. Read the whole account without holding it, and the entry [[component-37](#component-37)].
2. Refuse, changing nothing, where the entry is missing, belongs to a transfer, is dated before the limited-history date, or where the account is not active or its kind forbids undoing.
3. Mark the entry reversed, and for a withdrawal its fee too.
4. Where the entry is a deposit, withdrawal, charge, dividend or posting of either kind and a live posting is dated after it, make an account run up to today without reversal records [[component-10](#component-10)]; otherwise only work interest out.
5. Refuse, changing nothing, where the balance would not be allowed; otherwise store the account, its entries and the accounting lines.

- Undoing the latest posting leaves its date without that posting until a later run.

### component-22

When a person reverses an entry, or all entries sharing its reference where asked, the system shall act as for undoing [[component-21](#component-21)] except that it reads the account as the limited-history mode says, adds a reversal record for each entry reversed and for each posting corrected, and does not look for a fee.

### component-23

When a person asks only to calculate interest on an account, the system shall recalculate running balances and totals up to today and store them without adding or correcting a posting, where a stored entry whose overdraft part changed is still replaced by a copy as in [[component-10](#component-10)].

### component-24

When an approved account is activated, the system shall set it active, add the opening deposit and activation charges dated that day, treat postings as for any movement [[component-19](#component-19)], and leave it approved with no entry added where refused.

### component-25

When a person closes an ordinary savings account, the system shall do these steps as one unit of storage and leave the account's postings as they are unless step 3 corrects them:

1. Refuse where the account is linked to an active loan.
2. Where asked, refuse unless an entry of either posting kind that is not marked reversed is dated on the closing day.
3. Where asked, withdraw the whole balance dated that day [[component-19](#component-19)].
4. Refuse where the account is not active, the day is in the future or before activation or before the last entry, or the balance is not zero.
5. Set the account closed.

### component-26

When a client moves to another branch, the system shall add an entry for each step of the move on each of the client's savings accounts, change the account's state, and work interest out up to that day without adding or correcting a posting.

### component-27

When the inactivity job finds an account without movement for the product's number of days, the system shall set it inactive, dormant or unclaimed, adding inactivity charges or the closing entry with its totals recalculated, and add or correct no posting.

### component-28

When a person holds or releases an amount, blocks or unblocks an account, or changes its officer, charges, tax choice or, before approval, its terms, the system shall store that change and add or correct no posting.

### component-29

When the accrual job runs, the system shall add accrual entries for the interest earned so far to the accounts it covers, with periods cut at live manual postings, and add or correct no posting.

### component-30

When a person posts interest on a fixed or recurring deposit account, the system shall act as for one savings account [[component-11](#component-11)] with these differences:

- There is no as-on date, no limited history and no rate condition.
- Periods are worked out only up to the maturity or closing date where that is before today.

### component-31

When a fixed or recurring deposit account reaches maturity, by the maturity job or by closing, the system shall work out its periods up to maturity and post each one, moving a posting date later than the maturity or closing date to that date:

- For each posting date it looks for a live posting [[component-34](#component-34)]: none adds a credit posting, a different amount reverses it and adds a credit posting, the same amount leaves it.
- The job also sets the account matured and carries out its instruction to pay out, move or reinvest the money.
- An account that is not active is refused by the job and left as it was.

### component-32

When a fixed or recurring deposit account is closed before maturity, the system shall add one credit posting on the closing day for the difference between the interest due under the early-closing terms and the interest already posted, unless that difference is zero, without looking for a posting on that day.

### Identification

### component-33

When an operation needs an account, the system shall take the one account with the given identifier, or for a payment network the one with the given external identifier, and refuse where there is none; it can never match several.

### component-34

When an operation looks for the posting of a period, the system shall look among the entries it has read for live postings on the exact posting date, and take the first in order of date, time made and identifier:

| Operation | Kind looked for |
| --- | --- |
| Account run, maturity posting | either kind |
| Interest job, ordinary savings with overdraft allowed | the kind of the amount |
| Interest job, every other account | either kind |

- It can match none, one or several, and those after the first are left alone.
- The period, the manual mark and the amount are not part of the match.

### component-35

When a posting is corrected, the system shall take as its tax the first live withheld-tax entry on the same date among those live when posting began; it can match none, one or several, and nothing links the tax to its posting.

### component-36

When an operation asks whether a movement lies before the latest posting, the system shall answer yes where at least one live posting of either kind is dated after it, or in limited history where the stored posted-till date is after it, and answer no where there is none.

### component-37

When an entry is to be undone or changed, the system shall take the one entry with the given identifier on the given account, and take as its fee the entry of the same account whose identifier is one higher where that is a withdrawal fee not marked reversed; each can match none or one.

### component-38

When the interest job reads its new entries back, the system shall find each by the random reference it was given, taking the last one read where several share it, and fail the group where there is none.

### component-39

When the interest job reads an account, the system shall find the product's accounting accounts by product and purpose, treat a missing one as not mapped, and read the account's entries once for each match where several exist; the interest receivable, overdraft and interest payable accounts are matched without regard to the kind of product.

### Together

### component-40

While two operations on one account other than the interest job are in progress, the system shall let them go on together or in turn by these cases:

| Pair | Whole history | Limited history |
| --- | --- | --- |
| Both hold the account while they work | both in progress; the later to store is refused | the later waits, then reads what the earlier left |
| One or neither holds it | both in progress; the later to store is refused | both in progress; the later to store is refused, but one that holds the account and starts while the other is storing waits, then reads what it left |

- The operations that hold the account in limited history are: posting on one savings account, calculating, deposit, withdrawal, yearly fee, reversing, hold and release.
- The others never hold it: undoing, changing a movement, charge payment and waiver, activation, closing, client move, inactivity, settings of an account, accrual, and all operations on fixed and recurring deposits.
- A refusal here means that the account's version is no longer the one read: all of the later operation is undone.
- A refused request is run again from a new reading, up to three tries in all; inside an all-or-nothing batch the batch is run again instead.
- An operation that changes only entries and leaves the account record as it was is not checked and is stored beside the other.
- Each row holds also for a second run of the same operation.

### component-41

While the interest job and any other operation on the same account are in progress, the system shall keep neither waiting for the other except while both are writing the same record:

| Order | What is left |
| --- | --- |
| The other stores between the job's reading and the job's storing | the job overwrites the totals and every entry it had read with values from its reading, adds its own postings, and leaves in place, uncounted in the totals, entries the other added |
| The job stores between the other's reading and the other's storing | the other finds the version it read and stores the totals and entries it changed, beside the postings the job added |
| Both write at once | the later write waits for the earlier unit to end, then goes on as above |
| The other begins after the job's group is stored, or the job reads after the other is stored | each reads what the other left |

### component-42

While the interest job is in progress, the system shall skip a second start of it [[component-13](#component-13)], except by these cases:

- After the mark was removed by a node start-up or a rescheduling, a second run can be in progress with the first.
- A restart of an unfinished run can be in progress with a run that was started normally.
- Two such runs on the same account each work from their own reading and each store their postings, the later one overwriting the totals and the entries it read.
- Within one run different accounts are posted at the same time and one page holds an account once.

### component-43

While the interest job is in progress, the system shall let the accrual, maturity, inactivity, due-charge, yearly-fee and standing-instruction jobs run at the same time, each kept apart only from a second run of itself, with the results of [[component-41](#component-41)] on a shared account and of [[component-40](#component-40)] among themselves.

### component-44

While a posting operation is in progress, the system shall let a change of an organization setting, a product's accounting accounts or the business date be stored at once, the operation keeping each value it has already read and using the new one where it reads later:

- The interest job reads today's date and the limited-history mode once for the run, the accounting accounts with each page, and the posting-day setting for each account.
- An account run reads each setting when it begins.
- Two changes of one setting are stored in turn, the later one standing.

### component-45

When an application is deleted, the system shall remove the account with all its entries only while it is submitted and not yet approved, so that no posting operation of the interest job reads it; a posting request on it at the same time is refused where the account is already gone, and otherwise follows [[component-40](#component-40)].

### component-46

When a request carries a key already used for the same kind of request, the system shall answer it without posting again:

| Earlier request | Answer |
| --- | --- |
| Finished | its stored result |
| Still in progress | tried again, then refused |
| Failed | its stored failure |

- Without a key each request is new.
- Where a second person must approve the request, nothing is posted until the approval, which runs the request then.

## Verification

### component-47

When the integration test creates two ordinary accounts, a fixed deposit and two postings with the same account, kind, date and amount, the test shall assert:

- each account record carries the listed parts and its version rises with an account operation [[component-1](#component-1)];
- both postings are kept as separate entries with the listed parts [[component-2](#component-2)];
- a new installation shows the listed settings [[component-3](#component-3)] and one schedule record for the job, with one history record after one run [[component-4](#component-4)].

### component-48

When the integration test posts interest on an account activated on the first of a month through three month ends, with each value of the posting-day setting, the test shall assert:

- periods and posting dates [[component-5](#component-5)];
- after an as-on run on the 25th, a later account run divides that month at that posting's own date in each history mode [[component-6](#component-6)];
- the interest job divides no month [[component-7](#component-7)];
- the net amount of the account run for a month with both balances [[component-8](#component-8)] and the one or two amounts of the job with and without the interest receivable account, with entries of the same month in another year included [[component-9](#component-9)].

### component-49

When the integration test runs an account posting on accounts with no posting, an equal one, a different one, two on one date, and one on a date that ends no period, the test shall assert:

- what is added, reversed and left in each case, tax included [[component-10](#component-10)];
- the posting found is the first in order [[component-34](#component-34)] and the tax reversed is the first of that date [[component-35](#component-35)].

### component-50

When the integration test sends posting requests, plain and as-on, for each refusal case and for each rate condition, the test shall assert:

- the stored result of success, of no rate and of an error before the end [[component-11](#component-11)];
- each refusal with nothing changed [[component-12](#component-12)], an unknown account included [[component-33](#component-33)].

### component-51

When the system test starts the interest job by schedule and by operator while it is idle, running and suspended, the test shall assert:

- which starts run and which are skipped [[component-13](#component-13)], [[component-42](#component-42)];
- the mark after an end, a node stop, a start-up and a restart of an unfinished run [[component-18](#component-18)].

### component-52

When the system test runs the interest job over several pages holding accounts without entries, accounts posted till yesterday, reversal records and one account that fails, the test shall assert:

- the accounts read [[component-14](#component-14)] and what each group works out [[component-15](#component-15)];
- what a group stores with and without a new entry other than zero [[component-16](#component-16)], its new entries found by reference [[component-38](#component-38)];
- the failing group left as it was, the others stored and the run recorded as successful [[component-17](#component-17)];
- the effect of a missing and a doubled accounting account [[component-39](#component-39)].

### component-53

When the integration test makes each kind of movement before and after the latest posting, the test shall assert:

- whether postings are run again [[component-19](#component-19)], [[component-36](#component-36)];
- the same for a changed deposit and withdrawal [[component-20](#component-20)], an undone entry [[component-21](#component-21)] and a reversed entry with its reversal records [[component-22](#component-22)], the fee found by its identifier [[component-37](#component-37)].

### component-54

When the integration test calculates interest, activates, closes, moves a client, runs the inactivity and accrual jobs, holds an amount and changes a charge on accounts with live postings, the test shall assert the postings left by each:

- calculation [[component-23](#component-23)], activation [[component-24](#component-24)] and closing [[component-25](#component-25)];
- client move [[component-26](#component-26)], inactivity [[component-27](#component-27)], other changes [[component-28](#component-28)] and accrual [[component-29](#component-29)].

### component-55

When the integration test posts, matures and closes early a fixed and a recurring deposit account, the test shall assert the postings left by posting [[component-30](#component-30)], by maturity [[component-31](#component-31)] and by early closing [[component-32](#component-32)].

### component-56

When the integration test pauses each pair of operations on one account between reading and storing, in both history modes, the test shall assert:

- which waits, which is refused and what is left for operations other than the job [[component-40](#component-40)];
- what is left for the job with each other operation in each order [[component-41](#component-41)] and for the other jobs [[component-43](#component-43)];
- the values used when a setting changes during a run [[component-44](#component-44)];
- the outcome of deleting an application at the same time [[component-45](#component-45)].

### component-57

When the integration test repeats a posting request with one key after success, during processing and after failure, and sends one that needs approval, the test shall assert the answers and that no second posting run took place [[component-46](#component-46)].
