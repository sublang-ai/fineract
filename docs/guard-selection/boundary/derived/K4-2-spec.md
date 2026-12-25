# component: Schedule and charge allocations of a re-aged progressive loan

## Intent

This package describes what Fineract holds for a progressive loan's repayment schedule and its charges, which operations read or change it, how they find what they use and what happens when they meet.
It covers progressive loans that use advanced payment allocation, the only loans that can be re-aged.
Undoing an earlier repayment of a re-aged loan ([[loan-reage-undo-1](loan-reage-undo.md#loan-reage-undo-1)]) is one of these operations.

A *rebuild* is a regeneration of the schedule from the loan's terms followed by a replay of the loan's transactions.
A *loan change* is any operation below that changes what is held for a loan.

## External Behavior

### Held

### component-1

Fineract shall hold each loan as one record, distinct by its generated identifier and its unique account number, with these parts:

| Part | Values |
| --- | --- |
| Terms | principal, interest rate and method, number and frequency of instalments, disbursements, whether interest is recalculated, whether it bears interest |
| Status | submitted, approved, active, closed, written off, overpaid and others, with marks for charged-off, contract terminated, loan withdrawal, foreclosed and non-performing |
| Totals | principal, interest, fees and penalties charged, paid, waived, written off and outstanding; amount overpaid; expected and actual maturity |
| Owned records | instalments, charges, transactions, term changes |
| Change count | a number raised each time a change to the loan's own values is stored |

### component-2

Fineract shall hold each instalment of a loan's schedule as one record, distinct by its generated identifier alone, with these parts:

| Part | Values |
| --- | --- |
| Number | a positive whole number giving its place in the schedule; nothing in what is held keeps two instalments of a loan from having the same number |
| Period | from date and due date |
| Principal, interest, fees, penalties | for each: charged, paid, waived, written off; accrued for all but principal; credited by a chargeback or a credit balance refund |
| Paid in advance, paid late | amounts |
| Obligations met | yes or no, with the date |
| Kind | regular, down payment, additional or re-aged, held as separate marks |
| Allocations | the charge allocations of [[component-4](#component-4)] that name this instalment |

- An additional instalment is added after the last regular one and holds what falls due after it: a charge with a later due date, a chargeback or a credit balance refund.
- A re-aged instalment is one that a re-aging created or took over.
- An instalment has no change count.

### component-3

Fineract shall hold each charge of a loan as one record, distinct by its generated identifier and, where given, by its unique external identifier, with these parts:

| Part | Values |
| --- | --- |
| Time type | due at disbursement, on a specified date, per instalment, with a down payment or for an overdue instalment |
| Dates | submitted on; due date where the type has one |
| Calculation | flat amount or a percentage of a base |
| Amounts | amount, paid, waived, written off, outstanding |
| Kind | fee or penalty |
| Marks | paid, waived, active |
| Allocations | the charge allocations of [[component-4](#component-4)] that name this charge |

- A charge has no change count.

### component-4

Fineract shall hold each charge allocation, the share of one charge that one instalment carries, as one record distinct by its generated identifier alone, with these parts:

| Part | Values |
| --- | --- |
| Charge | exactly one |
| Instalment | exactly one |
| Amounts | amount, paid, waived, written off, outstanding |
| Marks | paid, waived |

- Nothing in what is held keeps a charge and an instalment from being joined by more than one allocation.
- Nothing in what is held ties the sum of a charge's allocations to the amount of the charge.
- A charge due on a specified date has no allocation until a re-aging spreads it; until then only its due date ties it to an instalment.
- A new allocation has nothing paid and its whole amount outstanding.
- While an operation works, an allocation is in the list of its charge, in the list of its instalment or in both; [[component-19](#component-19)], [[component-25](#component-25)] and [[component-35](#component-35)] say which list they change.
- Whether an allocation that an operation took off its instalment's list but left in its charge's list is still held afterwards is not determined by this description.

### component-5

Fineract shall hold each transaction of a loan as one record, distinct by its generated identifier and, where given, by its unique external identifier, with these parts:

| Part | Values |
| --- | --- |
| Type | repayment, refund, waiver, charge payment, charge adjustment, chargeback, re-age, re-amortize, disbursement, accrual, charge-off and others |
| Dates | transaction date, submitted on, creation time |
| Amounts | total and its principal, interest, fee, penalty and overpaid portions |
| Reversed | yes or no, with the business date of the reversal and an optional external identifier of the reversal, unique where given |
| Links | the instalments and charges it paid; the transactions it replaced, refunded or charged back |
| Change count | raised each time a change to the transaction is stored |

- An undone transaction stays held with its reversed mark.

### component-6

Fineract shall hold with each re-age transaction one set of re-age terms, distinct by that transaction, with these parts:

| Part | Values |
| --- | --- |
| Number of instalments | a positive whole number |
| Frequency | a positive whole number of days, weeks, months or years |
| Start date | the due date of the first new instalment |
| Interest handling | default, waive interest, equal amortization of the payable interest, equal amortization of the full interest |
| Reason | optional, one of the configured re-age reasons |

- The number of instalments, frequency, start date and interest handling are the agreed terms that every replay of the transaction uses.

### component-7

Fineract shall hold at most one saved interest calculation for each loan, distinct by the loan, with these parts:

| Part | Values |
| --- | --- |
| Periods | each period's dates, due and paid principal and interest, and marks for re-aged periods |
| Worked out for | a business date |
| Form | the version of the form in which it is stored |
| Change count | raised each time a change to it is stored |

### component-8

Fineract shall hold each change to a loan's terms as one record of the loan, distinct by its generated identifier, with its type, the date from which it applies, its value and whether it is active:

- types include a changed interest rate, a changed instalment amount, a changed due date, an interest pause and added instalments;
- the active ones take part in both parts of a rebuild.

### component-9

Fineract shall hold each request to change something as one record, distinct by the joined action, kind of record and request key, with its status (under processing, awaiting approval, processed or failed) and its result.

### component-10

Fineract shall hold at most one closing-day lock for each loan, distinct by the loan, with its kind (held for the whole run or for one step) and, after a failed run, the recorded error.

### Requests

### component-11

When a person or a program sends a request to change a loan, Fineract shall handle it in these steps, each stored before the next begins:

1. Unless the request is for the recalculation of [[component-29](#component-29)] or its sender is exempt, read the loan's closing-day lock [[component-10](#component-10)] and refuse with a conflict if the lock is held without a recorded error; if the loan is behind the closing date, run the closing day of [[component-32](#component-32)] for it first; if its saved interest calculation has an outdated form, work it out anew [[component-34](#component-34)].
2. Read the request record with the same key [[component-9](#component-9)] and, if there is one, answer from it; otherwise store a new one as under processing.
3. Carry out the operation and store its changes together with the result as processed, all or nothing.
4. If the operation failed because another change was stored first, start step 3 again from a fresh read, three attempts in all by default.
5. On any other failure, or after the last attempt, store the failure and answer with it.

- A failure in step 3 leaves everything held about the loan as it was before the attempt.
- A request that needs a second person's approval leaves the loan as it was and is held as awaiting approval; its operation runs, from a fresh read, once approved.
- A stop during step 3 leaves the loan as it was and the request under processing.
- Requests sent together as one all-or-nothing batch share one step 3, are stored or dropped together and are tried again together.

### component-12

When a request arrives with the key of an earlier request for the same action and kind of record, Fineract shall answer from the earlier one without carrying out the operation again:

| Earlier request | Answer |
| --- | --- |
| Under processing | refused as still under processing, after the attempts of [[component-11](#component-11)] |
| Processed | the earlier result |
| Failed | the earlier failure, except that a failure marked as recoverable frees the key and the operation is carried out |

- A request sent without a key gets a new one of its own, so a second sending without a key is a new request.

### Re-aging

### component-13

When a person asks to re-age a loan, giving the number of instalments, frequency, start date and optionally interest handling, amount, reason, external identifier and note, Fineract shall do the following as one all-or-nothing change:

1. Read the loan with its instalments, charges and transactions, within the offices the person may see.
2. Check the request against the refusals of [[component-14](#component-14)].
3. Create a re-age transaction dated today, or dated the start date if that is earlier, with its re-age terms.
4. For equal amortization, for a transaction dated before today or where an active term change applies after today, regenerate the schedule [[component-19](#component-19)] and replay all transactions and the new one [[component-20](#component-20)]; otherwise apply the new transaction alone to the schedule and the saved interest calculation.
5. If an amount was given and it differs from the amount worked out, refuse.
6. Store the transaction, the schedule, the allocations, the charges, the totals and the note, then announce the re-aging, on which overdue classification is worked out again.

- It ends with the new schedule held, or refused with nothing changed.

### component-14

When a person asks to re-age a loan, Fineract shall refuse in these cases, leaving everything as it was:

- a value is missing, not positive or unknown, the external identifier is too long or the start date is before the disbursement date;
- the loan is not progressive with advanced payment allocation, or is not active;
- the loan is charged off, terminated or withdrawn;
- a re-age transaction dated today exists and is not reversed;
- the start date is today or later and no principal is outstanding;
- interest is to be waived, or the default handling is asked for on an interest-bearing loan without interest recalculation.

### component-15

When a person asks to preview a re-aging, Fineract shall work out the schedule as [[component-13](#component-13)] does and return it with nothing stored.

### component-16

When a person asks to undo a re-aging, Fineract shall do the following as one all-or-nothing change:

1. Read the loan and refuse if it never had a re-age transaction or has none that is not reversed.
2. Take the re-age transaction chosen by [[component-41](#component-41)].
3. Regenerate the schedule [[component-19](#component-19)].
4. Mark the transaction reversed today, refusing if a refund of a charge follows it.
5. Replay the remaining transactions [[component-20](#component-20)] and store everything.

- Later transactions on the loan do not cause a refusal.

### Undoing and replacing a transaction

### component-17

When a person or a program asks to undo a transaction of a loan, naming the loan and the transaction with an amount of zero, Fineract shall do the following as one all-or-nothing change:

1. Read the transaction [[component-40](#component-40)], then the loan with its instalments, charges and transactions.
2. Check the request against the refusals of [[component-18](#component-18)].
3. Mark the transaction reversed today, detach it from the instalments it paid and hold the reversal's external identifier where given; for a merchant or payout refund, reverse its linked interest and fee refunds too.
4. Regenerate the schedule from the loan's terms [[component-19](#component-19)].
5. Replay every transaction that is not reversed, in order, the re-age transactions with their held terms among them [[component-20](#component-20)].
6. Work out the loan's status and accruals again.
7. Store the instalments, then the loan with its charges, allocations and transactions, then the note, and announce the change.

- A re-aging dated after the undone transaction does not cause a refusal.
- An already reversed transaction does not cause a refusal: the steps run again and the date of the reversal becomes today.
- It ends with the rebuilt schedule held, or with nothing changed: after a refusal, after a failure to store in step 7 or after a stop at any step.
- With an amount above zero the same steps apply and a replacement transaction with the given date and amount is added before step 4.

### component-18

When a person or a program asks to undo or replace a transaction, Fineract shall refuse in these cases, leaving everything as it was:

- the transaction or loan is not found, or the client or group is not active;
- the loan is closed as foreclosed or as written off;
- the transaction belongs to a transfer between accounts, has been charged back, or is an interest or fee refund that belongs to another refund;
- the type is not one that can be undone, such as a disbursement, re-age or charge payment;
- the given date is in the future, a holiday or a non-working day where those are not allowed, or the transaction's date is before the client's transfer to the office;
- the transaction is dated before a refund of a charge;
- a replacement is asked for a chargeback, or for a refund with a linked refund;
- a given external identifier is already in use;
- principal repaid would exceed what was disbursed on a loan with further disbursements to come.

### Rebuilding the schedule

### component-19

When an operation regenerates a loan's schedule, Fineract shall make the held schedule equal to the one that the loan's terms and active term changes give, without regard to transactions:

1. Work out the regular and down-payment instalments, numbered from one.
2. For each, take the held instalment with that number [[component-38](#component-38)], clear its paid, waived, written-off, accrued and credited amounts, its allocations and its additional and re-aged marks, and give it the worked-out dates and amounts; if there is none, add one.
3. Remove each held instalment whose number was not worked out, with its allocations and its links to transactions.
4. Work out the loan's totals and maturity.
5. Work out the amount of each active charge that is not waived; for a charge per instalment, replace its allocations by one for each instalment that is neither a down payment, additional nor re-aged.

- A charge due on a specified date keeps its due date and gets no allocation here.
- For such a charge, steps 2 and 3 take the allocations off the instalments' lists alone; the charge's own list is not changed.
- It is a part of the operation that started it and is stored or dropped with it.

### component-20

When an operation replays a loan's transactions, Fineract shall build the schedule up again from the regenerated one:

1. Read the loan's transactions that are not reversed and take part in a schedule, in order of date, creation time and identifier; if there are none, end with nothing changed.
2. Set the paid amount of every active charge, except those due at disbursement, back to nothing.
3. Remove every re-aged and every additional instalment, and clear the settled amounts of the others.
4. Work out a new interest calculation from the remaining instalments.
5. Put term changes, charges and transactions in the order of [[component-21](#component-21)] and apply each: a term change to the interest calculation, a charge as in [[component-22](#component-22)], a re-aging as in [[component-23](#component-23)], every other transaction to the instalments and charges it pays.
6. Where a charge is placed after a transaction that left an amount overpaid, use that amount on the charge.
7. Keep each transaction whose portions came out as held; reverse each other one and add a replacement with the new portions, its external identifier and, for a re-aging, a copy of its terms.
8. Work out interest up to today, the obligations met of each instalment, and the loan's totals and status.
9. Replace the saved interest calculation [[component-7](#component-7)].

- It is a part of the operation that started it and is stored or dropped with it.

### component-21

When Fineract orders what a replay applies, it shall sort by effective date, then by submission date, then by creation time:

| What | Effective date |
| --- | --- |
| Transaction | its transaction date |
| Term change | the date from which it applies |
| Charge due before it was submitted | its due date |
| Any other charge | its submission date |
| Fee due with a down payment | the due date of that down payment |

- On one date a disbursement comes before fees per instalment, a down-payment fee before its down payment, and posted accrual activity last.
- Two charges with one submission date are ordered by due date.

### component-22

When a replay or a request places a charge due on a specified date on a schedule, Fineract shall add the charge's amount to the fees or penalties of the instalment whose period holds the due date:

- a period holds the dates after its from date up to and including its due date, and the first period also its from date;
- if the due date is after the last instalment that is not a down payment, an additional instalment is used: a held additional one is extended to the due date, and otherwise one is added, numbered one above the count of instalments, running from the last due date to the charge's due date;
- no allocation is created.

### component-23

When a replay applies a re-aging with equal amortization of the payable interest, Fineract shall replace what is unpaid at that point of the replay by the agreed number of new instalments:

1. Take the outstanding amounts and charges off the instalments [[component-24](#component-24)].
2. Give the re-age transaction the principal, payable interest, fees and penalties taken; if they come to nothing, mark it reversed and, where interest is not recalculated, end there.
3. Divide each of them over the agreed number of instalments [[component-25](#component-25)].
4. Put the new instalments into the schedule, as [[component-26](#component-26)] says where interest is recalculated and as [[component-27](#component-27)] says where it is not.
5. Number all instalments from one in order of due date and let each that is not a down payment start on the due date of the one before.

### component-24

When a re-aging with equal amortization takes the outstanding amounts, Fineract shall go through every instalment except down payments, additional ones included and whatever their due date:

- outstanding principal and interest are added up and taken off the instalment;
- payable interest is the interest that the interest calculation gives as due up to the date of the re-aging;
- outstanding fees and penalties are added up, and the instalment keeps only what was paid, waived or written off;
- each charge that belongs to the instalment [[component-39](#component-39)] and has an outstanding amount is noted, once for each instalment to which it belongs;
- fees, penalties and interest accrued beyond what was paid are taken off, and the amount to carry over is that of the last instalment that has one.

### component-25

When a re-aging divides an amount over its new instalments, Fineract shall give each new instalment an equal part and an allocation for each noted charge:

- each part is the amount divided by the agreed number of instalments, rounded to the currency, and the last part takes the difference;
- for each charge noted in [[component-24](#component-24)], and for each time it is noted, each new instalment gets one allocation with that instalment's part of the charge's outstanding amount;
- the instalment that holds what was paid early gets no allocation;
- a new allocation is added to the instalment's list alone.

### component-26

Where the loan's interest is recalculated, when a re-aging puts its new instalments into the schedule, Fineract shall take the periods from the interest calculation:

1. Change the interest calculation to the re-aged periods, with one extra period up to the date of the re-aging for what was paid early where there is any.
2. Remove each regular and re-aged instalment due on or after the date of the re-aging, and each additional one due on or before the new maturity on which nothing was paid, waived or written off.
3. Let each additional instalment due after the new maturity start there and keep it.
4. For each period due before the re-aging, keep the instalment with the same from and due dates with only what was settled on it, and stop the whole operation with an error if there is none.
5. For each later period, add a new re-aged instalment.
6. Remove every other instalment that is neither additional nor a down payment.

### component-27

Where the loan's interest is not recalculated, when a re-aging puts its new instalments into the schedule, Fineract shall count on from the last instalment due before the earlier of the start date and the date of the re-aging:

1. If the re-aging is dated on or before the maturity so far, remove the instalment before the first new one if it is re-aged and empty, taking over its number and from date; then add a re-aged instalment up to that date that holds what was paid early, take the next number for the first new instalment and raise the number of every instalment from there on by one.
2. For each agreed instalment, with its due date the start date plus that many frequencies, look for the held instalment with its number [[component-38](#component-38)].
3. If there is none, add the new instalment.
4. If it is regular or re-aged, or additional and due no later than the new one, let it take the new dates, add the new amounts to what was settled on it and mark it re-aged and not additional; it keeps its record and its allocations and gets the new ones.
5. If it is additional and due later, raise its number and every later one by one and add the new instalment.
6. Remove each regular or re-aged instalment numbered after the last new one on which nothing was paid.

### Charges

### component-28

When a person or a program adds a charge to a loan, giving its type, amount and dates, Fineract shall do the following as one all-or-nothing change:

1. Read the loan and refuse if it is charged off, if its client or group is not active, if the currency differs, if the date is before the disbursement or fits no down payment, if the amount is nothing or if the charge is one for overdue instalments.
2. Hold the charge and place it on the schedule [[component-22](#component-22)].
3. If the charge is due after the last transaction and the loan is not overpaid, bring the interest up to date where it is recalculated; otherwise rebuild [[component-19](#component-19)], [[component-20](#component-20)].
4. Store the loan and work out accruals and the overdue classification.

### component-29

When a person asks to recalculate a loan, Fineract shall refuse if the closing-day lock of [[component-10](#component-10)] is held without a recorded error, if the loan is not progressive or if its status does not allow it, and otherwise rebuild the schedule and store it as one all-or-nothing change.

### component-30

When one of these operations on a charge is asked for, Fineract shall carry it out as one all-or-nothing change to the loan:

| Operation | Reads and changes, in order | Refused when |
| --- | --- | --- |
| Change or delete a charge | changes its amounts and dates, or makes it inactive and removes it with its allocations | the loan is no longer awaiting approval |
| Waive a charge | for a charge per instalment, chooses the allocation [[component-39](#component-39)]; marks the charge or the allocation waived; adds a waiver; regenerates the schedule; replays if something was paid on the charge, and otherwise works out only the fees and penalties of the regenerated instalments | the loan is not active, or the charge is paid or waived |
| Undo a waiver | reverses the waiver; gives the amount back to the charge, its allocation and its instalment; brings the interest up to date; does not rebuild | the loan is not active or was charged off on or after the waiver, the waiver is already reversed, or the charge is paid or not waived |
| Pay a charge from a savings account | moves the amount between the accounts and records the payment on the charge, its allocation and its instalment | no savings account is linked, or the charge is not of the kind paid by transfer |
| Adjust a charge | adds an adjustment; rebuilds where interest is recalculated and otherwise applies the adjustment alone | the adjustment exceeds the charge |
| Refund a charge | records a refund as in [[component-31](#component-31)] | nothing was paid on the charge |
| Add penalties for overdue instalments | adds a penalty for each overdue instalment that has none for that period, with an additional instalment where needed; rebuilds | the loan is charged off: nothing is done |
| Remove penalties for overdue instalments | makes those from a given date inactive with their allocations, clears the accrued penalties of the instalments from that date, and undoes each accrual from that date as in [[component-17](#component-17)]; without such an accrual it does not rebuild | a penalty is already inactive |

### Other loan changes

### component-31

When a repayment, a refund, a waiver of interest, a credit balance refund or a payment credited for goodwill is recorded, Fineract shall read the loan, add the transaction and store the result as one all-or-nothing change:

- if the transaction is the latest, no charge is affected by it and, where interest is recalculated, it is dated today and the saved interest calculation can be used, only that transaction is applied to the held schedule, charges and allocations;
- otherwise the schedule is rebuilt with it [[component-19](#component-19)], [[component-20](#component-20)];
- it is refused when the loan is closed or not yet disbursed, when the date is in the future or on a day not allowed, or when the external identifier is in use.

### component-32

When the closing day is run for a loan, by schedule or before a request on a loan that is behind, Fineract shall take the loan through these steps:

1. Store a lock for the loan [[component-10](#component-10)]; a loan already locked by another run is left out.
2. Read the loan and carry out the configured steps, among them adding penalties for overdue instalments [[component-30](#component-30)], bringing the interest up to date [[component-34](#component-34)] and posting accruals [[component-35](#component-35)].
3. Store all changes and the new last closed date as one all-or-nothing change.
4. Remove the lock; after a failure keep it with the error, and leave the loan as it was.

- A stop between steps 1 and 4 leaves the lock held.

### component-33

When one of these operations is asked for on a progressive loan, Fineract shall rebuild the schedule [[component-19](#component-19)], [[component-20](#component-20)] and store it with the operation's own changes as one all-or-nothing change:

| Operation | Own change |
| --- | --- |
| Disburse, disburse a further part, undo a disbursement, change planned disbursements | disbursement and its transaction |
| Reschedule | term changes, with the instalments from the given date on worked out anew |
| Add, change or remove an interest pause | the pause |
| Add or remove changes to the schedule before disbursement | the term changes; no replay |
| Charge off, terminate or withdraw, where interest is recalculated | the transaction and the loan's mark; without recalculation only that transaction is applied |
| Undo a charge-off, a termination or a withdrawal | the reversal |
| Write off in the past where interest is recalculated, undo a write-off | the transaction or its reversal |
| Charge back a payment, where interest is recalculated | the chargeback, possibly with an additional instalment; without recalculation only that transaction is applied |
| Re-amortize, where interest is recalculated, and undo a re-amortization | the transaction or its reversal |
| Add or adjust capitalized income, where interest is recalculated or the date is in the past | the transaction |

- Each other failure or refusal leaves everything as it was.

### component-34

When interest is to be brought up to date for a progressive loan, by the closing day, a scheduled run or a change of holidays, Fineract shall read the saved interest calculation, work it out up to today where it was worked out for an earlier day, and set the principal and interest of each instalment that has the from and due dates of one of its periods:

- the schedule is not regenerated and no transaction is replayed;
- the saved interest calculation itself is stored anew only by a replay, by applying a single transaction and before a request that finds it in an outdated form;
- in that last case it is worked out by a rebuild on a working copy and stored alone, before the request is carried out, with the loan and its schedule unchanged.

### component-35

When accruals are posted for a loan, by the closing day, a scheduled run or as a part of another operation, Fineract shall add accrual transactions and set the accrued amounts of the instalments:

- the charges due are found by due date, and a charge per instalment through its allocation for the instalment's number;
- for a charge per instalment, one more allocation with the accrued amount is added to the charge and the instalment;
- a charge due on a specified date gets no allocation.

### component-36

When a person or a program reads a loan, its schedule or its charges, or asks for a payoff amount, a past balance or an interest refund estimate, Fineract shall answer from what is held or from a working copy, with nothing about the loan stored.

### Together

### component-37

When two operations are in progress at once on the same loan, Fineract shall treat them as follows for each pair, a second run of the same operation included:

| Pair | Can both be in progress | What the later one does |
| --- | --- | --- |
| Any two loan changes of [[component-13](#component-13)], [[component-16](#component-16)], [[component-17](#component-17)], [[component-28](#component-28)] to [[component-31](#component-31)], [[component-33](#component-33)] and [[component-35](#component-35)] | yes; reading the loan holds back no one | where the first to store changed the loan's own values, or a transaction that the other also changes, the other fails on storing and leaves nothing; a request is tried again from a fresh read as [[component-11](#component-11)] says, and a scheduled run leaves the loan to a later run; where it changed neither, both are stored |
| Two undos of the same transaction | yes | fails on storing if both read the transaction before either stored; tried again, or started after the first was stored, it finds the transaction reversed and goes through all steps again [[component-17](#component-17)] |
| Two re-agings | yes | fails on storing as above; tried again, it is refused if the first is dated today and otherwise adds a second re-aging |
| Two undos of a re-aging | yes | fails on storing as above; tried again, it undoes the next one that is not reversed, or is refused if there is none |
| Two requests with the same key | no; the key of a request can be held once | is answered from the earlier one [[component-12](#component-12)] |
| A request for a loan change sent while a closing-day run holds the loan | no, unless its sender is exempt or the lock carries an error | is refused with a conflict |
| A closing-day run that begins while a loan change is in progress | yes; the lock is read only when a request arrives | whichever stores second fails on storing as above; the closing day then keeps its lock with the error |
| Two closing-day runs | no; a loan has at most one lock | leaves the loan out |
| A preview or a read with any operation | yes | the read returns what was held when it read; neither waits for or changes the other |
| Two previews or reads | yes | both answer |
| Two requests in one all-or-nothing batch | no; they are carried out one after the other | sees the changes of the one before, not yet stored for others |

- Regenerating, replaying, placing a charge and dividing ([[component-19](#component-19)] to [[component-27](#component-27)]) are always a part of one of these operations and meet others only as that operation does.
- Between the read of the loan and the storing of a change another operation's change can be stored; between the parts of one storing it cannot be seen by others.

## Internal Behavior

### Identification

### component-38

When an operation looks for an instalment of a loan, Fineract shall find it as follows:

| Used by | Found by | Matches | Taken |
| --- | --- | --- | --- |
| Regeneration [[component-19](#component-19)] | its number, of any kind | none, one or several | the first in the schedule's order; every instalment with a worked-out number is kept |
| Re-aging without interest recalculation [[component-27](#component-27)] | its number, down payments left out | none, one or several | the first in the schedule's order |
| Re-aging with interest recalculation [[component-26](#component-26)] | from date and due date | none, one or several | the first; none stops the operation with an error |
| Placing a charge [[component-22](#component-22)] | a period that holds the due date | none, one or several | every one that matches |
| Placing a charge after the last instalment | the additional mark | none, one or several | the last; none leads to a new one |
| Undoing the waiver of a charge due on a specified date [[component-30](#component-30)] | a period that holds the due date | none, one or several | the first; none is an error |
| Undoing the waiver of a charge per instalment | the allocation for the number held with the waiver | none, one or several | the first; none is an error |

### component-39

When an operation looks for the charges of an instalment or the instalment of a charge, Fineract shall find them as follows:

| Used by | Found by | Matches | Taken |
| --- | --- | --- | --- |
| Re-aging [[component-24](#component-24)], for any instalment | active charges whose due date the instalment's period holds | none, one or several | all, each once for this instalment |
| Re-aging, for any instalment | charges per instalment with an allocation whose instalment has this number | none, one or several | all, each once for this instalment |
| Re-aging, for an instalment already re-aged | charges of any type with an allocation whose instalment has this number | none, one or several | all, each once for this instalment |
| Waiving or paying a charge per instalment | its allocation by due date or, without one, by number, or else an unpaid one | none, one or several | the first; none is an error |

- The allocations looked at are those in the charge's own list, so one that a re-aging added earlier in the same operation is looked at only if that list was first read after it was stored.
- An allocation is matched through the number that its instalment has at that moment, not through the identity of the instalment.
- A charge that matches one instalment by due date and another by number is taken for both; one that matches the same instalment in both ways is taken once.

### component-40

When an operation is given a transaction or a loan, Fineract shall find it by its identifier or its external identifier:

- a transaction is found by its identifier together with the loan's, and can match none or one;
- a loan can match none or one, and one outside the offices that the person may see counts as none;
- none is answered as not found.

### component-41

When a re-aging is to be undone, Fineract shall find it among the loan's re-age transactions that are not reversed by the latest transaction date, which can match none, one or several; of several with that date it takes one, and which one is not defined.

### component-42

When an operation needs the saved interest calculation, Fineract shall find it by the loan, which can match none or one:

- a replay replaces it or, if there is none, creates it;
- applying a single transaction brings it up to that transaction's date and stops with an error if there is none.

### component-43

When the interest or a due date of a re-aging is worked out, Fineract shall use the business date, the currency's decimals, the configured rounding and the configured treatment of month ends as they are at that moment, not as they were when the re-aging was first made.

## Verification

### component-44

When an active progressive loan with a charge due after its last instalment is re-aged with equal amortization of the payable interest, once with interest recalculation and once without, the test shall verify what is held afterwards:

- the loan, its instalments with their marks, the charge, its allocations, the re-age transaction, its terms and the saved interest calculation have the parts of [[component-1](#component-1)], [[component-2](#component-2)], [[component-3](#component-3)], [[component-4](#component-4)], [[component-5](#component-5)], [[component-6](#component-6)] and [[component-7](#component-7)];
- the steps and result are those of [[component-13](#component-13)] and [[component-23](#component-23)], with the outstanding amounts taken and divided as in [[component-24](#component-24)] and [[component-25](#component-25)];
- the instalments are those of [[component-26](#component-26)] with interest recalculation and of [[component-27](#component-27)] without, found as in [[component-38](#component-38)], and the charge is found as in [[component-39](#component-39)];
- the dates and rounding follow [[component-43](#component-43)].

### component-45

Where a loan has a repayment, a later re-aging and a charge on its additional instalment, when the repayment is undone, the test shall verify the reversed mark, the regenerated and replayed schedule, the allocations and the stored result, for the undo and for a replacement [[component-17](#component-17)], [[component-19](#component-19)], [[component-20](#component-20)], [[component-22](#component-22)], [[component-40](#component-40)].

### component-46

When re-aging, undoing and replacing are asked for in each case of refusal, the test shall verify the refusal and that everything held is as before [[component-14](#component-14)], [[component-18](#component-18)].

### component-47

When a loan is re-aged twice on different days and re-agings are previewed and undone, the test shall verify that the preview stores nothing [[component-15](#component-15)] and that each undo takes the latest one and rebuilds [[component-16](#component-16)], [[component-41](#component-41)].

### component-48

When charges, term changes and transactions with equal and different dates are replayed, the test shall verify the order in which they take effect [[component-8](#component-8)], [[component-21](#component-21)].

### component-49

When each operation on a charge is carried out on a re-aged loan, the test shall verify the charge, its allocations and the schedule [[component-28](#component-28)], [[component-30](#component-30)].

### component-50

When repayments, the operations that rebuild, a recalculation, a refresh of interest, a posting of accruals and reads are carried out on a re-aged loan, the test shall verify the schedule, the allocations and the saved interest calculation after each [[component-29](#component-29)], [[component-31](#component-31)], [[component-33](#component-33)], [[component-34](#component-34)], [[component-35](#component-35)], [[component-36](#component-36)], [[component-42](#component-42)].

### component-51

When a request is sent twice with one key, sent without a key, fails, or needs approval, the test shall verify the answers, the request record and what is held about the loan [[component-9](#component-9)], [[component-11](#component-11)], [[component-12](#component-12)].

### component-52

When a closing day runs for a loan, succeeds and fails, the test shall verify the lock, the recorded error, the loan and the answer to a request sent meanwhile [[component-10](#component-10)], [[component-32](#component-32)].

### component-53

When both operations of each pair are started on one loan so that each has read it before either stores, the test shall verify the outcome of the later one and what is held at the end [[component-37](#component-37)].
