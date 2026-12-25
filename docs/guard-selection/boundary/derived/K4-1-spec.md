# component: Re-aged schedules of progressive loans

## Intent

Describe what Fineract holds of a progressive loan's repayment schedule, its charges and its re-agings, and what each operation that reads or changes them does today.

Words used here:

| Word | Meaning |
| --- | --- |
| Progressive loan | A loan whose schedule is of the progressive type and whose payments are allocated by the advanced payment allocation strategy |
| Regular instalment | An instalment produced from the loan's terms that is not a down payment |
| Additional instalment | An instalment after the last regular one, made to carry what falls due later, such as a charge |
| Re-aged instalment | An instalment made by a re-aging |
| Allocation | The share of one charge placed on one instalment |
| Rebuild | Making the schedule again from the loan's terms |
| Replay | Applying the loan's charges, term changes and transactions again, in order, to the rebuilt schedule |
| Business date | The date the application takes as today |

## External Behavior

### What is held

#### component-1

Fineract shall hold each loan as one record with these parts:

| Part | Values |
| --- | --- |
| Identity | A generated number; an optional external ID, unique among loans |
| Schedule type | Progressive or cumulative |
| Payment allocation strategy | One of the configured strategies; re-aging requires advanced payment allocation |
| Terms | Principal, disbursements, number and frequency of repayments, interest terms, whether interest is recalculated, down payment terms |
| Status | Submitted, approved, active, overpaid, closed (obligations met, written off, rescheduled), withdrawn, rejected |
| Sub-status | None, foreclosed, contract terminated or withdrawn |
| Charged-off mark | Whether and when the loan was charged off |
| Dates | Expected and actual maturity, taken from the last instalment that is neither a down payment nor additional |
| Totals | Charged, paid, waived, written off and outstanding amounts for principal, interest, fees and penalties, and any overpaid amount |
| Last closed business date | The last date the close-of-business run completed for it |
| Change count | A number that is compared when the loan's own record is saved |

#### component-2

Fineract shall hold a loan's schedule as a list of instalments, each with these parts:

- Identity: a generated number; two instalments of one loan are distinct records even with the same instalment number, because nothing held forbids two with one number.
- Instalment number: a small whole number, always present.
- Period: a from date and a due date.
- Kind: down payment, regular, additional or re-aged; a new or rebuilt instalment is neither additional nor re-aged.
- Principal, interest, fees and penalties: for each, the amounts charged, paid, waived and written off, and for interest, fees and penalties the amount accrued.
- Credited principal, interest, fees and penalties, for amounts added back by a refund of a credit balance or a chargeback.
- Amounts paid in advance and paid late.
- Whether its obligations are met and since when.
- Its allocations [[component-4](#component-4)] and the transaction portions put on it [[component-6](#component-6)].

#### component-3

Fineract shall hold each charge of a loan as one record with these parts:

- Identity: a generated number; an optional external ID, unique among charges; the same charge definition may be on a loan several times.
- Kind: fee or penalty.
- When it is due: at disbursement, at a down payment, on a specified date, as an instalment fee on every instalment, or for an overdue instalment.
- How it is calculated: a flat amount or a percentage of an amount, with optional lower and upper caps.
- Due date and submission date.
- Amount charged, paid, waived, written off and outstanding.
- Marks for paid, waived and active; an inactive charge takes no part in the schedule.
- Its allocations [[component-4](#component-4)].

#### component-4

Fineract shall hold each allocation of a charge to an instalment as one record with these parts:

- Identity: a generated number alone; nothing held forbids two allocations of one charge to one instalment.
- The charge and the instalment, both always present.
- Amount, and the parts of it paid, waived, written off, outstanding and paid through a direct charge payment.
- Marks for paid and waived.
- It is reached both from its instalment and from its charge; within an operation the two can differ, as [[component-52](#component-52)] and [[component-56](#component-56)] state.

#### component-5

Fineract shall hold each transaction of a loan as one record with these parts:

- Identity: a generated number; an optional external ID, unique among loan transactions.
- Type: among them repayment, refunds, down payment, charge payment, charge adjustment, charge refund, waivers, chargeback, credit balance refund, disbursement, accrual, charge-off, write-off, contract termination, re-age and re-amortization.
- Transaction date, submission date and creation time.
- Total and its principal, interest, fee, penalty and overpaid portions.
- Reversed mark with its date and an optional reversal external ID; a reversal is never taken back.
- A mark that a person adjusted or reversed it.
- A change count of its own, compared when the transaction is saved.
- Links to other transactions: replayed from, chargeback of, refund related to, adjustment of a charge.

#### component-6

Fineract shall hold, for each transaction, one record per instalment it was put on and one per charge it paid, waived or accrued, with these parts:

- Per instalment: the principal, interest, fee and penalty portions.
- Per charge: the amount and, where known, the instalment number.
- Identity: a generated number alone.

#### component-7

Fineract shall hold the terms of each re-aging as one record belonging to one re-age transaction, with these parts:

- Frequency type and number.
- Start date: the first due date of the new instalments.
- Number of instalments.
- Interest handling: default, waive interest, equal amortization of the payable interest, or equal amortization of the full interest.
- An optional reason.
- Nothing held forbids two such records for one transaction.

#### component-8

Fineract shall hold each change to a loan's terms as one record with a type, the date it applies from, a value or a second date, whether it applies to one instalment only, and whether it is active:

- Types used for a progressive loan include a changed interest rate, a changed due date, an extension, a changed instalment amount and an interest pause.
- Identity: a generated number alone.

#### component-9

Fineract shall hold at most one saved interest calculation for each loan, with the calculation's content, the business date it was brought up to, its format version, when it was saved and a change count of its own.

#### component-10

Fineract shall hold at most one close-of-business mark for each loan, with its owner (the scheduled run or a run for one request), when it was placed, the date it is for and the error, if any, that ended the run.

#### component-11

Fineract shall hold each request to change something as one record with its action, its subject, a key that identifies the request, its state and its result, no two records having the same action, subject and key.

### Undoing a repayment

#### component-12

When a person or program asks to adjust a transaction of a loan with the amount zero, Fineract shall undo that transaction in these steps:

1. Given: loan, transaction, date, amount, and optionally a note, an external ID and a reversal external ID.
2. Refuse a malformed request: a missing date or amount, a negative amount, an over-long note or ID, or an unsupported field.
3. Find the transaction [[component-41](#component-41)].
4. Read the loan, its schedule, charges and transactions, within the offices the person may see.
5. Refuse where:
   - the loan is closed by foreclosure or written off;
   - the client or group is not active;
   - the transaction belongs to an account transfer;
   - the transaction has a chargeback;
   - it is an interest refund or a fee refund;
   - it is a chargeback and the loan is not progressive;
   - the date falls on a holiday or a non-working day on which transactions are not allowed;
   - the transaction is dated before the client was transferred;
   - it is not of a type that can be undone; a repayment that is already reversed counts as such;
   - a charge refund dated after the transaction stands.
6. Mark the transaction reversed and adjusted by a person, with the reversal external ID, and drop its portions on instalments.
7. For a merchant or payout refund, reverse its linked interest and fee refunds likewise.
8. Refuse where the date given is after the business date.
9. Rebuild the schedule [[component-52](#component-52)].
10. Replay the remaining transactions [[component-54](#component-54)].
11. Set the loan's status from its balances, and refuse where the principal disbursed no longer fits a multi-disbursement loan.
12. Bring existing accruals into line with the new schedule.
13. Save every instalment, the loan and what belongs to it.
14. Save the note; post accruals, the delinquency classification, accounting entries and events.
15. End: done, with everything above held; or refused or failed at any step, with everything held as before the request.

#### component-13

When a person or program asks to adjust a transaction with an amount above zero, Fineract shall replace it as an undo does [[component-12](#component-12)] with these differences:

- A chargeback, and a merchant or payout refund with interest or fee refunds enabled or linked, is refused.
- The replacement, of the same type with the given amount and date, takes part in the replay.
- The replacement is saved with its own identity, and the note belongs to it.

#### component-14

When a person or program undoes an account transfer that paid a loan, Fineract shall undo the loan transaction with the steps of an undo from the reversal on [[component-12](#component-12)], together with the transfer's other side.

### Re-aging

#### component-15

When a person or program asks to re-age a loan, Fineract shall re-age it in these steps:

1. Given: frequency type and number, start date, number of instalments, and optionally interest handling, reason, amount, note and external ID.
2. Read the loan with its schedule, charges and transactions, within the offices the person may see.
3. Refuse where:
   - a field is missing or out of range, or the start date is before the disbursement of a progressive loan;
   - the loan is not progressive with advanced payment allocation, or is not active;
   - the loan is charged off, contract terminated or withdrawn;
   - a re-aging that stands is dated on the business date;
   - no principal is outstanding, unless the start date is in the past.
4. Make a re-age transaction with its terms, dated on the business date or on the start date if that is earlier.
5. With either equal amortization, a date in the past, or a term change that applies later than the submission date: rebuild the schedule [[component-52](#component-52)] and replay with the re-age transaction added [[component-54](#component-54)]. Otherwise apply the re-age transaction alone to the schedule as held [[component-60](#component-60)].
6. Refuse where an amount was given and differs from the amount found.
7. Save the transaction, its terms, the loan and its schedule.
8. Set the maturity dates; save the note; send events, on which the delinquency classification is worked out again.
9. End: done; or refused or failed, with everything held as before the request.

#### component-16

When a person or program asks for a re-aging preview, Fineract shall work the re-aging out as for a re-aging [[component-15](#component-15)] in a separate read of the loan, return the resulting schedule and keep nothing.

#### component-17

When a person or program asks to undo a re-aging, Fineract shall undo the latest one in these steps:

1. Read the loan with its schedule, charges and transactions.
2. Refuse where the loan never had a re-aging.
3. Find the re-age transaction [[component-44](#component-44)]; none that stands ends the request with a not-found answer.
4. Rebuild the schedule of a progressive loan [[component-52](#component-52)].
5. Refuse where a charge refund dated after the re-aging stands.
6. Mark the re-age transaction reversed and save, which also writes the rebuilt schedule within the same unit of work.
7. Replay the remaining transactions [[component-54](#component-54)], which a re-aging before the undone one takes part in.
8. Set the maturity dates; save the note; send events.
9. End: done; or refused or failed, with everything held as before the request.

### Charges

#### component-18

When a person or program adds a charge to a loan, Fineract shall add it in these steps:

1. Given: the charge definition, an amount, and optionally a due date and an external ID.
2. Read the loan.
3. Refuse where the loan's state does not allow it, the currency differs, the amount is zero, a due date is missing or before disbursement, or the charge is an overdue-instalment charge.
4. Add the charge and put its amount on the schedule, making or extending an additional instalment where the charge falls due after the last one [[component-55](#component-55)].
5. Save the charge.
6. Where the charge is due after the last transaction, and neither an overpaid loan nor an automatic down payment calls for more, change nothing else of the schedule.
7. Otherwise rebuild the schedule [[component-52](#component-52)] and replay [[component-54](#component-54)].
8. Save the loan; post accruals where due; set the delinquency classification; send events.
9. End: done; or refused or failed, with everything held as before the request.

#### component-19

When a person or program changes or deletes a charge of a loan, Fineract shall do so only while the loan is submitted and awaiting approval, putting the remaining charges on the schedule again and, on deletion, removing the charge.

#### component-20

When a person or program pays a charge from the client's linked savings account, Fineract shall move the amount from the account and apply a charge payment to the loan:

- The charge must be active, neither paid nor waived, and payable by transfer.
- For an instalment fee the allocation is found as [[component-46](#component-46)] states.
- The payment goes to the charge's instalment [[component-45](#component-45)] as the latest transaction, without a rebuild.
- End: done; or refused or failed, with the loan and the account as before.

#### component-21

When a person or program adjusts a charge with an amount, Fineract shall record a charge adjustment, refusing an amount above what remains of the charge:

- A loan that recalculates interest is rebuilt [[component-52](#component-52)] and replayed [[component-54](#component-54)] with the adjustment.
- Any other loan has the adjustment applied alone [[component-60](#component-60)].

#### component-22

When a person or program refunds a charge that was paid, Fineract shall record a charge refund and apply it as a repayment is applied [[component-28](#component-28)].

#### component-23

When a person or program waives a charge, Fineract shall waive it in these steps:

1. Refuse where the loan is not active or the charge is paid or already waived.
2. For an instalment fee, find the allocation [[component-46](#component-46)] and waive what is outstanding on it; otherwise waive what is outstanding on the charge.
3. Record a waiver transaction.
4. Rebuild the schedule of a progressive loan [[component-52](#component-52)].
5. Where the charge is not due at disbursement and is paid or partly paid, replay [[component-54](#component-54)]; otherwise put the active charges on the rebuilt schedule again.
6. Save the loan and send events.
7. End: done; or refused or failed, with everything held as before the request.

#### component-24

When a person or program undoes the waiver of a charge, Fineract shall reverse the waiver transaction and restore the charge:

- The transaction must be a waiver of this loan that is not reversed; the charge must not be paid; the loan must be active; a waiver dated on or before the date of a standing charge-off, or before a standing charge refund, is refused.
- Only charges due on a specified date and instalment fees are supported.
- The waived amount is given back on the charge; for an instalment fee also on the allocation and instalment with the transaction's instalment number; otherwise on the first instalment whose period contains the due date.
- The saved interest calculation is brought up to date; the schedule is not rebuilt.

#### component-25

When overdue instalments of a loan are found by the scheduled job or in the close-of-business run, Fineract shall apply the product's overdue charge to them:

1. Do nothing for a charged-off loan or a product without such a charge.
2. For each overdue instalment, find the instalment by its number, and add one charge for each date due by the product's frequency that has none yet.
3. Make or extend an additional instalment where the last charge falls due after the last instalment.
4. Rebuild the schedule of a progressive loan [[component-52](#component-52)] and replay [[component-54](#component-54)].
5. Save the loan, post accruals and set the delinquency classification.
6. End: done, or failed with this loan as before.

#### component-26

When a person or program deactivates a loan's overdue charges from a date on, Fineract shall mark each such charge inactive, clear the accrued penalties of the instalments from that date on and reverse the accruals dated from then on, without rebuilding the schedule itself:

- Each charge is saved by itself before the loan is read; all of it is one unit of work.
- A charge that is not an overdue charge or is already inactive refuses the request.

### Payments and other transactions

#### component-27

When a transaction of a loan other than a repayment is recorded, Fineract shall take it through the same choice as a repayment [[component-28](#component-28)] unless another item states otherwise.

#### component-28

When a person, a program, a standing instruction or a transfer records a repayment, recovery, down payment, merchant or payout refund, goodwill credit or interest waiver, Fineract shall apply it in these steps:

1. Read the loan with its schedule, charges and transactions.
2. Refuse where the loan's state, the date, the amount or a later charge refund does not allow it, or the date is after the business date.
3. Where it is the latest transaction and the loan does not need more, apply it alone [[component-60](#component-60)].
4. Otherwise rebuild the schedule of a progressive loan [[component-52](#component-52)], add the transaction and replay [[component-54](#component-54)].
5. Set the loan's status from its balances.
6. Save the transaction, the loan and its schedule; post accruals, delinquency classification, accounting entries and events.
7. End: done; or refused or failed, with everything held as before the request.

#### component-29

When a person or program charges back a repayment, Fineract shall record a chargeback linked to it, refusing one that is reversed, is part of a transfer, or whose chargebacks together would exceed its amount:

- A progressive loan that recalculates interest is rebuilt [[component-52](#component-52)] and replayed [[component-54](#component-54)]; any other has the chargeback applied alone [[component-60](#component-60)].
- The amount goes to the instalment that contains the date, or to an additional instalment after the last one [[component-59](#component-59)].

#### component-30

When a person or program refunds a credit balance, Fineract shall record a credit balance refund on an overpaid loan and set the loan's status, without changing the schedule then:

- A date after the business date, before a charge-off or before the last repayment is refused.
- A later replay takes the refund up; a part the overpayment does not cover is then put on an instalment as a chargeback is [[component-59](#component-59)].

#### component-31

When a person or program disburses a loan or one of its tranches, or undoes a disbursement, Fineract shall change the loan's disbursements and rebuild its schedule [[component-52](#component-52)]:

- The rebuild on undoing every disbursement is left out where neither dates, amounts nor terms differ and interest is not recalculated.
- A disbursement also replays where transactions stand [[component-54](#component-54)].
- Undoing every disbursement reverses the loan's transactions and removes the term changes made by disbursements; undoing the last one replays what remains.
- Adding or changing a tranche of an active progressive loan rebuilds and replays.

#### component-32

When a person or program re-amortizes a loan or undoes a re-amortization, Fineract shall spread the overdue amounts over the remaining instalments, or take that back:

- An interest-bearing loan that recalculates interest is rebuilt [[component-52](#component-52)] and replayed with the re-amortization [[component-54](#component-54)]; any other has it applied alone [[component-60](#component-60)].
- An undo rebuilds a progressive loan, reverses the re-amortization and replays, refused where a charge refund dated later stands.

#### component-33

When a request to reschedule a loan is approved, Fineract shall activate its term changes, archive the present schedule, make the schedule again from the changed terms, renew the charges [[component-53](#component-53)] and replay [[component-54](#component-54)]:

- Making a reschedule request only records it with inactive term changes; rejecting it changes no schedule.
- A new interest rate replaces an active one that applies from the same date.
- End: done; or refused or failed, with everything held as before the approval.

#### component-34

When a person or program adds, changes or removes an interest pause of an active loan, Fineract shall save the term change, rebuild the schedule [[component-52](#component-52)] and replay [[component-54](#component-54)], as one unit of work.

#### component-35

When a person or program charges off a loan, writes it off, closes it, terminates its contract or withdraws it, Fineract shall record that transaction as follows:

| Operation | Schedule |
| --- | --- |
| Charge-off | Where interest is recalculated: rebuild [[component-52](#component-52)], but not for a loan marked non-performing, and renewing only charges without a due date or due on or after the last transaction by a person; then replay with it [[component-54](#component-54)]; otherwise applied alone [[component-60](#component-60)] |
| Write-off | Where interest is recalculated and the date is in the past: rebuild [[component-52](#component-52)] and replay; otherwise applied alone |
| Close within the arrears tolerance | Applied alone |
| Contract termination, withdrawal | Where interest is recalculated: rebuild and replay with it; otherwise applied alone |

- Each is refused where the loan's state, the date or a later transaction does not allow it.
- A termination and a charge-off that accelerates maturity shorten the schedule [[component-59](#component-59)].

#### component-36

When a person or program undoes a charge-off, a write-off, a contract termination or a withdrawal, Fineract shall reverse its transaction, lift the loan's mark or status, rebuild a progressive loan [[component-52](#component-52)] and replay [[component-54](#component-54)]:

- A charge-off must be the loan's last transaction by a person.
- A later charge refund refuses it.

#### component-37

When a person or program forecloses a loan, Fineract shall replace every instalment not yet due with one instalment due on the foreclosure date, make charges due later inactive, reverse waivers of those charges and record the payment.

#### component-38

When a person or program asks to recalculate a loan, Fineract shall rebuild its schedule [[component-52](#component-52)] and replay [[component-54](#component-54)]:

- Only a progressive loan that is active, overpaid, closed with obligations met or written off is accepted.
- A close-of-business mark without an error refuses it.
- Accruals, status and delinquency classification follow; instalments and loan are saved as one unit of work.

#### component-39

When the close-of-business run or a scheduled job works on a loan, Fineract shall run these steps, each acting on the loan as the step before left it:

- Close of business: the configured steps, among them overdue charges [[component-25](#component-25)], interest recalculation, delinquency classification, arrears, accruals, accrual activity, amortization of deferred income, and transfers of ownership; the loan's last closed business date is then set.
- Interest recalculation of a progressive loan brings the saved interest calculation up to the date and changes the interest of instalments not yet due; it rebuilds no schedule.
- Each group of loans in the scheduled run is one unit of work; a failing loan is set apart and tried by itself, and its error is written on its close-of-business mark.
- Jobs outside the run: overdue charges, interest recalculation, accruals, meeting-date and holiday changes, standing instructions.
- An accrual on an instalment fee adds a further allocation of the accrued amount to that charge and instalment.

#### component-40

When a loan, its schedule, charges or transactions are read, a payoff or a past date is previewed, or a report is made, Fineract shall return what is held or worked out from it and keep nothing:

- A payoff or past-date view of a progressive loan replays in memory on its own copy.
- Before a request that changes a loan whose saved interest calculation is missing or of another format version, the calculation is worked out by a rebuild and replay whose loan changes are not kept, and saved by itself.

### How records are found

#### component-41

Where an operation is given a loan transaction, Fineract shall find it by its number together with the loan's number, or by its external ID resolved to that number:

- It matches none or one.
- None ends the request with a not-found answer.
- A transaction of another loan is not matched.

#### component-42

Where an operation is given a loan, Fineract shall find it by its number or its external ID, matching none or one, refusing the request for none and for a loan outside the offices the person may see.

#### component-43

When a rebuild takes an instalment from the loan's terms, Fineract shall find the held instalment by the instalment number:

- The number can match none, one or several.
- None: a new instalment is made.
- Several: the first in the loan's list is taken, which is read in the order of the instalment numbers, the order among equal numbers not being stated; the others keep their contents.

#### component-44

When a re-aging is undone, Fineract shall take the latest re-age transaction by date among those not reversed, which can be none or one of several.

#### component-45

When a charge is matched with instalments, Fineract shall use these rules, by which a charge can match none, one or several instalments:

| Instalment | Charge matches where |
| --- | --- |
| Down payment | It is one of that down payment's fees |
| Any | Its due date is after the from date and not after the due date; for the first instalment the from date counts too |
| Any | It is an instalment fee and an allocation reached from the charge is on an instalment with the same instalment number |
| Re-aged | An allocation reached from the charge, whatever the charge's kind, is on an instalment with the same instalment number |

- A charge payment goes to the first instalment that matches the due date, or to the one whose number is given.

#### component-46

When an operation needs one allocation of a charge, Fineract shall take it from those reached from the charge:

- By instalment number: the first match; the allocations are held in no stated order.
- By due date of the instalment: the first match.
- For a payment or waiver without either: the unpaid allocation with the earliest due date.
- None: a payment or waiver is refused; an accrual skips the charge.

#### component-47

When the re-aging step or a term change needs the instalment of an interest period, Fineract shall take the first instalment, not a down payment, with the same from and due dates, or else the first regular one with the same due date, failing the operation in the re-aging step where none matches.

#### component-48

When an operation needs a loan's saved interest calculation, its re-age terms or its close-of-business mark, Fineract shall find the calculation and the mark by the loan, each matching none or one, and the terms by the re-age transaction.

### Operations together

#### component-49

While one operation that changes a loan is in progress, when another that changes the same loan starts, including a second run of the same one, Fineract shall let both be in progress without either seeing the other's unsaved changes:

| Pair | What decides |
| --- | --- |
| Any two of undo or replace a repayment, undo a transfer, re-age, undo a re-aging, add, change, delete, pay, adjust, refund, waive or restore a charge, repay, charge back, refund a credit balance, disburse or undo a disbursement, re-amortize or undo it, approve a reschedule, change an interest pause, charge off, write off, close, terminate, withdraw or undo these, foreclose, recalculate | Both read the loan as it was when they started; the first to finish is kept; the later, where it writes the loan's own record or a transaction the first has changed, finds the change count moved and fails |
| Any of these with overdue charges, interest recalculation, accruals, meeting-date changes or standing instructions run as jobs | The same; a job's failure is the job's own result for that loan |
| Any of these with a refresh of the saved interest calculation | The refresh is saved by itself and does not write the loan's own record; for one loan only one calculation can be held, and the later to save one the other has made or changed fails |
| Two requests with the same action, subject and key | The later is refused as in progress or gets the earlier result |

- Neither waits for the other until it writes a record the other has written and not yet saved for good; it then waits for that one to end.
- A request that fails this way is run again from the start, on what is then held, up to three times in all by default, unless it is part of a batch run as one unit, which fails as a whole.
- Run again, the second undo of one repayment is refused, because the repayment is already reversed.
- Instalments, charges and allocations have no change count; whether an operation that changes only these also moves the loan's is not told by the code.
- What the later finds when both change the same instalment, charge or allocation depends on the database; the code sets no lock of its own.

#### component-50

While the close-of-business run has marked a loan, when a request that changes that loan arrives, Fineract shall answer by what it finds before the operation starts:

| Found | Answer |
| --- | --- |
| A mark without an error | Refused as a conflict; the person or program may ask again |
| A mark with an error, or no mark, and the loan behind the last closed date | The close-of-business steps are first run for this loan, then the operation |
| No mark or a mark with an error, and the loan up to date | The operation starts |

- The mark is read once, before the operation; a run that marks the loan after that is not held back, and both are then in progress together as [[component-49](#component-49)] states.
- The run does not look for requests in progress before it marks a loan.
- Two runs do not work on one loan: a loan already marked is left out by the scheduled run, and by a run for a request unless its mark has an error.
- Jobs outside the run, transfers started from a savings account and persons allowed to bypass the check do not look at the mark; a batch step that names its loan by an earlier step's result is not checked either.
- The check exists only where the close-of-business run for loans is enabled, which it is by default.

#### component-51

While an operation that changes a loan is in progress, when a read, preview, payoff or past-date view of the same loan runs, Fineract shall answer from what was saved before, never from the unsaved change, and neither waits for or refuses the other.

## Internal Behavior

### Making the schedule again

#### component-52

When a schedule is rebuilt, Fineract shall make it from the loan's terms and disbursements and lay it over the instalments held, in these steps:

1. Work out the down payments and regular instalments, numbered from one without gaps, and the charges due within their periods; nothing is made after the last one.
2. For each, find the held instalment [[component-43](#component-43)] and give it the new dates and amounts, clear what was paid, waived, written off and accrued, take off its allocations and its additional and re-aged marks, and keep its identity and number; or make a new instalment.
3. Remove every held instalment whose number was not made.
4. Set the maturity dates and the loan's totals.
5. Renew the charges [[component-53](#component-53)].

- Allocations taken off an instalment in step 2 are not taken off the charge, except those of instalment fees in step 5.
- It saves nothing by itself; a failure ends the operation it is part of.

#### component-53

When charges are renewed, Fineract shall work out each active charge that is not waived again:

- A percentage charge gets its amount from the present principal or interest.
- An instalment fee gets one allocation for each instalment, replacing those it had.
- Any other charge keeps its allocations as reached from the charge.

#### component-54

When a loan is replayed, Fineract shall apply everything that stands again, in these steps:

1. Take the transactions that are not reversed and take part in payment allocation, with any new one added; none ends the replay without a change.
2. Set the paid amounts of the active charges not due at disbursement, and of the allocations reached from them, back to unpaid.
3. Remove every re-aged and additional instalment.
4. Clear the balances of the rest and make a new interest calculation from them.
5. Put term changes, charges and transactions in one order: by the date each takes effect, and on one date a disbursement before instalment fees and accrual activity last, then by submission date, then charges by due date, then by creation time.
6. Apply each once: term change [[component-58](#component-58)], charge [[component-55](#component-55)], transaction by its type; a re-aging by [[component-56](#component-56)] or [[component-57](#component-57)].
7. After a charge left unpaid, apply earlier overpaid transactions to it again.
8. Bring interest up to the business date and set the instalments' states.
9. For each transaction whose portions changed, reverse the old one and record a replacement linked to it, which takes over its external ID and a copy of its re-age terms; one whose portions did not change is kept.
10. Update the loan's totals, save the replacements and their accounting entries, and save the interest calculation.

- A change to a transaction dated before a charge refund that would replace it is refused, which ends the operation it is part of.
- Where fee refunds have to be made again, the replay is run a second time.

#### component-55

When a charge is applied during a replay or on being added, Fineract shall put its amounts on the instalments it belongs to:

1. A charge with a specified due date after the last instalment that is not a down payment: extend the additional instalment already at the end to that date, or make one, numbered one above the count of instalments, from the last due date to the charge's due date.
2. An instalment fee goes on every instalment that is not a down payment; any other on the one whose period contains its due date.
3. Add the amounts due, waived and written off to the instalment's fees or penalties.

- For a charge with a specified due date no allocation is made here.

#### component-56

When a replay reaches a re-aging with equal amortization of a loan that recalculates interest, Fineract shall replace the instalments from the re-age date on, in these steps:

1. Work out the principal and interest outstanding at the re-age date; amounts the interest calculation does not know are taken from the additional instalments, and an additional instalment left with nothing due and nothing paid is removed.
2. From every instalment that is not a down payment, additional ones included, take the outstanding principal, interest, fees, penalties and unpaid accruals, leaving only what was paid, waived or written off.
3. For each of these instalments, list each charge that matches it [[component-45](#component-45)] and has an outstanding amount; a charge is listed once for each instalment it matches.
4. Set the re-age transaction's portions; an amount of zero reverses it.
5. Split fees, penalties, accruals and the outstanding amount of each listed charge over the number of instalments asked for [[component-61](#component-61)].
6. Take the amounts already paid on instalments due on or after the re-age date.
7. Remove the regular and re-aged instalments due on or after the re-age date, and the additional ones due no later than the new maturity unless something was paid, waived or written off on them.
8. An additional instalment due after the new maturity starts at the new maturity and gets the count of interest periods as its number.
9. For each interest period of the new schedule:
   - due before the re-age date: keep its instalment [[component-47](#component-47)], with interest and principal cut to what is settled;
   - holding early payments: make a re-aged instalment with those payments and no share of fees, penalties or charges;
   - otherwise: make a re-aged instalment with the next share of fees, penalties and accruals and, for each listed charge, one new allocation with that share.
10. Remove regular instalments that no period used and renumber [[component-62](#component-62)].

- The new allocations are added to the instalment and not to those reached from the charge until both are read again.
- The charge itself keeps its due date and amounts.

#### component-57

When a re-aging is applied in any other case, Fineract shall do as follows:

| Case | What is done |
| --- | --- |
| Interest-bearing, equal amortization of the full interest, interest recalculated | As [[component-56](#component-56)], with the full interest |
| Interest-bearing, equal amortization, interest not recalculated | The common steps below, with interest, fees, penalties and charges spread; for the payable interest the operation fails where the interest calculation is not at hand |
| Interest-bearing, default handling, interest recalculated | New equal instalments are worked out for the outstanding principal and interest; charges are not spread |
| Interest-bearing, default handling, interest not recalculated | Not supported: the operation fails |
| Waived interest | Not supported: the operation fails |
| Not interest-bearing, equal amortization | The common steps below, with fees, penalties and charges spread |
| Not interest-bearing, default handling | The common steps below, with principal alone spread |

The common steps are:

1. Take the outstanding amounts to be spread from every instalment that is not a down payment, additional ones included, listing charges as in [[component-56](#component-56)].
2. Set the re-age transaction's portions; an amount of zero reverses it and ends the step.
3. Split each amount [[component-61](#component-61)].
4. Where the re-age date is not after the last regular due date, make one re-aged instalment that ends on the re-age date and holds what was paid early.
5. For each new instalment, its date counted from the start date by the frequency, merge it into the first instalment, not a down payment, with the same number, or add it; before an additional instalment that is due later it is inserted and the later numbers move up by one. Give it one new allocation for each listed charge.
6. Remove the regular and re-aged instalments numbered after the last new one on which nothing was paid, and renumber [[component-62](#component-62)].

### component-58

When a replay reaches a term change, Fineract shall change the interest calculation and the instalments from the date it applies from:

- A changed due date moves the later instalments.
- An additional instalment due before the new maturity, on which nothing was paid, waived or written off, is merged into the last regular instalment with its fees, penalties and allocations.

#### component-59

When a disbursement, chargeback, credit balance refund, charge-off or termination is applied, Fineract shall make, extend or remove instalments as follows:

- A chargeback or credit balance refund after the last due date makes or extends an additional instalment.
- A disbursement may add a down payment instalment and moves what is on an additional instalment into the schedule where the schedule becomes longer.
- A termination or accelerated maturity ends the instalment that contains the date on that date, removes the later ones and moves their fees and penalties.

#### component-60

When a transaction is applied alone, Fineract shall apply it to the schedule, charges and saved interest calculation as held, without a rebuild:

- A progressive loan needs its saved interest calculation; without one the operation fails.
- A re-aging applied alone takes its charges from the instalments as held.

#### component-61

When an amount is split equally over a number of instalments, Fineract shall give each the amount divided by the number, rounded to the currency, and the last one the rest:

- Where the rest would be below zero, each share is given while the total covers it, and later instalments get zero.
- An amount of zero gives every instalment zero.

#### component-62

When instalments are renumbered, Fineract shall number them from one in the order of due date, then from date, and start each one that is not a down payment on the due date of the one before.

#### component-63

When an operation that changes a loan ends well, Fineract shall save all of its changes to the loan, instalments, charges, allocations and transactions together, and when it fails save none of them:

- The same holds for the saved interest calculation written by a replay.
- An external ID already in use is answered as a refusal that names the field.
- The request record [[component-11](#component-11)] and a close-of-business mark's error are saved apart from the operation.

## Verification

### component-64

Where a progressive loan that recalculates interest has a repayment, a charge due after its last instalment and a re-aging with equal amortization of the payable interest, when the repayment is undone through the public interface and the loan is read again, the test shall compare what is held with these statements:

- The repayment is reversed, a second undo is refused, and a refused undo leaves the loan as it was [[component-12](#component-12)], [[component-5](#component-5)], [[component-41](#component-41)], [[component-63](#component-63)].
- The instalments' numbers, dates, kinds and amounts follow the rebuild, replay, re-aging and renumbering steps [[component-2](#component-2)], [[component-43](#component-43)], [[component-47](#component-47)], [[component-52](#component-52)], [[component-54](#component-54)], [[component-56](#component-56)], [[component-62](#component-62)].
- The charge and its allocations follow the renewal, matching and split [[component-3](#component-3)], [[component-4](#component-4)], [[component-45](#component-45)], [[component-53](#component-53)], [[component-55](#component-55)], [[component-61](#component-61)].
- The loan's totals, maturity and transaction portions agree with its instalments [[component-1](#component-1)], [[component-6](#component-6)].

### component-65

When a repayment before a re-aging is replaced by another amount, and when a transfer that paid the loan is undone, the test shall find the replacement or reversal and the replayed schedule [[component-13](#component-13)], [[component-14](#component-14)].

### component-66

When a loan is previewed, re-aged with each interest handling, re-aged again on a later date and the re-aging undone, the test shall find for each step the stated schedule, terms, refusal or absence of change [[component-7](#component-7)], [[component-15](#component-15)], [[component-16](#component-16)], [[component-17](#component-17)], [[component-44](#component-44)], [[component-57](#component-57)].

### component-67

When charges of each kind are added, changed, deleted, paid, adjusted, refunded, waived, restored, applied for overdue instalments and deactivated on a loan before and after a re-aging, the test shall find the stated charge, allocation and schedule after each [[component-18](#component-18)], [[component-19](#component-19)], [[component-20](#component-20)], [[component-21](#component-21)], [[component-22](#component-22)], [[component-23](#component-23)], [[component-24](#component-24)], [[component-25](#component-25)], [[component-26](#component-26)], [[component-46](#component-46)].

### component-68

When each other operation that changes a schedule is run on a loan, the test shall find the stated transaction, schedule and refusals:

- Repayments, latest and backdated, other transactions, chargeback and credit balance refund [[component-27](#component-27)], [[component-28](#component-28)], [[component-29](#component-29)], [[component-30](#component-30)], [[component-59](#component-59)], [[component-60](#component-60)].
- Disbursements, re-amortization, reschedules and interest pauses [[component-8](#component-8)], [[component-31](#component-31)], [[component-32](#component-32)], [[component-33](#component-33)], [[component-34](#component-34)], [[component-58](#component-58)].
- Charge-off, write-off, closing, termination, withdrawal, their undos and foreclosure [[component-35](#component-35)], [[component-36](#component-36)], [[component-37](#component-37)].
- Recalculation [[component-38](#component-38)].

### component-69

When a loan is read, previewed and changed after its saved interest calculation is removed, the test shall find that reads keep nothing and that one calculation is saved before the change [[component-9](#component-9)], [[component-40](#component-40)], [[component-48](#component-48)].

### component-70

While an operation on a loan is held just before it is saved, when a second operation on the same loan, or a read of it, is run to its end, the test shall find the stated result for the later one [[component-49](#component-49)], [[component-51](#component-51)].

### component-71

While a loan has a close-of-business mark with and without an error, when a change to it is requested and the close-of-business run is started, the test shall find the stated refusal, catch-up or exclusion [[component-10](#component-10)], [[component-39](#component-39)], [[component-50](#component-50)].

### component-72

When the same request is sent twice with one key, and a loan is asked for that does not exist or lies outside the person's offices, the test shall find one change and the stated refusals [[component-11](#component-11)], [[component-42](#component-42)].
