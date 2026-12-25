# component: Savings movements and their general ledger entries

## Intent

This package describes the records behind the general ledger (GL) entries of savings movements: the accounts, the movements with their overdrawn parts, the entries, the mappings that choose the GL accounts, and every operation that reads or changes them.

- A *movement* is one transaction recorded on a savings account; its *overdrawn part* is the part of its amount kept with it as paid from, or paid into, an overdraft.
- To *book* a movement is to write its GL entries.
- A *part above zero* is what makes the routing treat a movement as overdrawn; a part of zero and no part at all are treated alike.
- The *limit on backdated movements* is the organization setting that stops movements dated before the last interest posting. It is off in a new installation.
- A *unit of work* is a set of changes that are all kept or all undone.

## External Behavior

### Held

#### component-1

The system shall hold each savings, fixed deposit and recurring deposit account as one record, distinct by its account id:

| Part | Values |
| --- | --- |
| Product | one savings, fixed deposit or recurring deposit product |
| Office | the office of its client or group; it changes when the client or group moves to another office |
| Currency | one, with its number of decimal places |
| Status | submitted, approved, active, transfer in progress, transfer on hold, closed, and the rejected and withdrawn ones; beside it, a sub-status of none, inactive, dormant, escheat or a block on credits, debits or both |
| Interest | a nominal yearly rate; where overdraft is allowed, an overdraft limit and a yearly overdraft rate |
| Totals | balance, deposits, withdrawals, interest earned and posted, overdraft interest, fees, penalties and withheld tax, all derived from the movements; the amount on hold |
| Interest posted till | the date up to which interest was last posted, or none |
| Change number | a number raised each time an operation other than the scheduled interest posting saves changed account data |

#### component-2

The system shall hold each movement on an account as one record, distinct only by its generated movement id:

| Part | Values |
| --- | --- |
| Account and office | the account, and the office it belonged to when the movement was made |
| Kind | deposit, withdrawal, interest posting, overdraft interest, withdrawal fee, annual fee, charge payment, charge waiver, dividend payout, withheld tax, escheat, hold, release, the start, withdrawal, approval and rejection of an office transfer; also accrual and write-off, for which no operation read creates a movement |
| Date and amount | the date it counts for; an amount with up to six decimal places |
| Overdrawn part | an amount, or none |
| Balance | the account balance after it, zero once it is reversed or for a reversal record |
| Payment detail | none, or one that may name a payment type |
| Charge payments, tax details | the charges a fee movement pays; the tax components a withheld tax divides into |
| Reversed | yes or no |
| Reversal record | yes or no; where yes, the id of the movement it reverses |
| Reference | a random text, or none; not unique, since a withdrawal and its fee share one |
| Recorded | the time it was recorded and the business date then |

#### component-3

The system shall hold each GL entry as one record, distinct only by its generated entry id, so that several entries may exist for the same movement, GL account, side and amount:

| Part | Values |
| --- | --- |
| Side and amount | debit or credit; an amount |
| GL account, office, currency | one of each |
| Entry date | the movement's date |
| Transaction text | for a savings movement the letter `S` followed by the movement id |
| Movement | the savings movement, or none for entries of other origin |
| Belongs to | a kind of business record and its id; for a savings movement, savings and the account id |
| Manual | yes for an entry a person wrote |
| Reversed, reversed by | set only on manual, share and similar entries; never on a savings movement's |
| Running balances | per office and for the organization, with a mark whether they are computed |

#### component-4

The system shall hold for each savings, fixed deposit or recurring deposit product its accounting method and the GL accounts it is mapped to:

- the method is none, cash or accrual;
- each mapping joins a product id, a kind of product, an account name and a GL account, and optionally a payment type or a charge;
- a *core* mapping has neither payment type nor charge;
- the account names are savings reference, savings control, interest on savings, income from fees, income from penalties, transfers in suspense, overdraft portfolio control, income from interest, losses written off and escheat liability, and with accrual accounting also fees receivable, penalties receivable and interest payable;
- there is no account name for an interest receivable;
- storage lets more than one mapping exist with the same product, kind of product, account name, payment type and charge, each distinct by its generated id;
- loan and share products keep their mappings in the same collection, where the same product id and the same account number can stand for another kind of product.

#### component-5

The system shall hold the organization's mapping of each financial activity to a GL account, with at most one mapping for each activity, liability transfer being one activity.

#### component-6

The system shall hold the accounting closures of each office, each a closing date with comments, with at most one closure for an office and a date.

#### component-7

The system shall hold each account transfer as one record, distinct by its generated id, with the date, the amount, the paying and the receiving savings movement or loan transaction, and whether it is reversed.

#### component-8

The system shall hold the other GL accounts a savings booking uses with their own records:

| Record | GL account |
| --- | --- |
| GL account | itself: category (asset, liability, equity, income, expense), whether it takes entries directly, whether it is disabled |
| Charge | an income account of its own, or none |
| Tax component | an account to credit, or none |

#### component-9

The system shall hold the organization's settings that change what the savings operations do:

- the limit on backdated movements, on or off;
- a number of days by which that limit is relaxed, on or off;
- whether reversal records are made during deposits and withdrawals;
- whether interest is posted at the end of the current period;
- the first month of the financial year;
- the business date.

#### component-10

The system shall hold for each scheduled job whether it is marked as running, its next run time and the server it belongs to.

#### component-11

The system shall hold for each request made through its interface, distinct by action, kind of record and idempotency key, whether it is under processing, done, failed or awaiting approval, with its result.

### Operations: what every account operation shares

#### component-12

When a person or program sends a request that changes something, the system shall carry it out as one unit of work:

1. It records the request as under processing, in a unit of work of its own.
2. It runs the operation; its changes become visible to others only when the whole request is kept.
3. It records the result.

| End | What is left |
| --- | --- |
| Done | every change of the operation |
| The key was already used | the changes of the first request only; a finished one is answered with its recorded outcome, one under processing is refused |
| Needs a second person's approval | the request only; the operation runs again in full on approval |
| Refused, or an error | none of the operation's changes; the request as failed |
| Refused because a record was changed meanwhile, or storage reports a conflict between units of work | nothing; the operation is run again from the start, up to three attempts in all unless configured otherwise, after a wait of one second and then two |
| The system stops part way | none of the operation's changes; the request as under processing |

#### component-13

Where a batch of requests is sent as one enclosing unit of work, when one of them fails, the system shall undo all of them.

#### component-14

When an operation on an account starts, the system shall read the account [[component-1](#component-1)] and its movements [[component-2](#component-2)] in one of two ways:

| Limit on backdated movements | Operations | Reading |
| --- | --- | --- |
| On | deposit, withdrawal, interest posting and calculation on request, reversal, hold, release | the account is locked against every other change until the unit of work ends; then the movements dated from the interest-posted-till date, moved back by the days of relaxation, are read and locked, or all movements where that date is none |
| On | charge waiver | the same movements are read and locked; the account itself is not |
| On | every other operation | as when it is off |
| Off | all | the account and all its movements are read with no lock |

#### component-15

When an operation recomputes an account, the system shall go through its movements by date, then time recorded, then id, starting from a balance of zero or, with the limit on backdated movements on, from the balance before the first movement read, and set each one's overdrawn part [[component-2](#component-2)]:

| Movement | Overdrawn part |
| --- | --- |
| Reversed, or a reversal record | unchanged; its balance becomes zero and it does not move the running balance |
| Credit or release, balance below zero before it | the smaller of the amount and the overdraft |
| Debit or hold, balance below zero before it | the whole amount |
| Any but a hold, the rule above giving zero and the balance below zero after it | the amount by which that balance is below zero |
| Any other | none |

- A movement not yet saved takes the part directly.
- On an account that earns no interest and pays none on overdraft, a saved movement whose part differs also takes the new one directly, and no entry is written for the change.
- On any other account a saved movement whose part differs keeps its old part and is marked reversed, and a copy with the new part is added with the same kind, date, amount, office and payment detail and, for a fee, the same charge payments; tax details are not copied. Where reversal records are asked for, one is added too.

#### component-16

When an operation posts interest within an account, the system shall do these steps for each interest period that ends by the business date or the date asked for:

1. Recompute the account [[component-15](#component-15)].
2. Work out the period's interest from the daily balances.
3. Where the period has no posting, add an interest posting for interest of zero or more, or an overdraft interest movement for interest below zero.
4. Where it has one with another amount, mark it reversed, with a reversal record where those are asked for, and add a new movement with the new amount.
5. Where the account withholds tax, do the same with the period's tax movement.
6. Where step 3, 4 or 5 changed anything, recompute the account again [[component-15](#component-15)].
7. Set the totals and the interest-posted-till date.

- Where no posting is due, the operation recomputes the account and its interest earned without adding interest movements.
- No accrual movement is added and no record is kept of interest recognized before it is posted.

#### component-17

Where the product's accounting method is cash or accrual when the booking runs, when an account operation has saved its movements, the system shall book, in the same unit of work, every movement read or added that became reversed or came into being since the operation noted what existed:

1. It reads the latest closure of the account's office once [[component-6](#component-6)].
2. It takes the movements in the order the account holds them.
3. For each, it decides whether it belongs to an account transfer [[component-18](#component-18)].
4. For each, it refuses when the movement's date is on or before that closing date.
5. For each, it writes the entries of the routing for its kind, one debit and credit pair at a time [[component-19](#component-19)].

- A movement that became reversed is booked as a reversal; one that came into being and was reversed in the same operation is booked once, as a reversal.
- A reversal record added to the account during the operation is booked like a new movement of its kind with no overdrawn part.
- Any refusal undoes the whole operation, the movements included.
- With accounting method none, nothing is read or written.

#### component-18

When a movement is booked, the system shall treat it as made by an account transfer where any of these holds:

- the operation says that it runs for an account transfer;
- an account transfer record, reversed or not, names the movement as paying or receiving;
- an earlier movement of the same booking was treated so.

#### component-19

When an amount is to be debited to one account name and credited to another, the system shall do these steps:

1. Find the GL account of the debit [[component-69](#component-69)] [[component-70](#component-70)] [[component-71](#component-71)].
2. Find the GL account of the credit.
3. Write the debit entry.
4. Write the credit entry.

- The entries carry the movement's office, date and id and the account's currency and id [[component-3](#component-3)].
- For a reversal the two sides change places and nothing else does; the entries first written stay as they are.
- A name with no GL account found ends the whole operation with an error and leaves nothing.
- Neither whether the movement already has entries nor whether the GL account is disabled is looked at.

#### component-20

When a withdrawal is booked, the system shall write these entries, the opposite account being the organization's liability transfer account for a movement of an account transfer and savings reference otherwise:

| Overdrawn part | Entries |
| --- | --- |
| Above zero | debit overdraft portfolio control and credit the opposite account with that part; where the rest is above zero, debit savings control and credit the opposite account with the rest |
| None or zero | debit savings control and credit the opposite account with the whole amount |

#### component-21

When a deposit is booked, the system shall write these entries, the opposite account being the organization's liability transfer account for a movement of an account transfer and savings reference otherwise:

| Overdrawn part | Entries |
| --- | --- |
| Above zero | debit the opposite account and credit overdraft portfolio control with that part; where the rest is above zero, debit the opposite account and credit savings control with the rest |
| None or zero | debit the opposite account and credit savings control with the whole amount |

#### component-22

When an interest posting is booked other than by the scheduled interest posting, the system shall write these entries:

| Overdrawn part | Method | Entries |
| --- | --- | --- |
| Above zero | cash or accrual | debit interest on savings and credit overdraft portfolio control with that part; where the rest is above zero, debit interest on savings and credit savings control with the rest |
| None or zero, amount above zero | cash | debit interest on savings and credit savings control with the whole amount |
| None or zero, amount above zero | accrual | debit interest payable and credit savings control with the whole amount |
| Amount of zero | cash or accrual | none |

#### component-23

When an overdraft interest movement is booked other than by the scheduled interest posting, the system shall debit savings reference and credit income from interest with the whole amount, under cash and accrual accounting alike and whatever its overdrawn part.

#### component-24

When a movement of another kind is booked, the system shall write these entries:

| Kind | Entries |
| --- | --- |
| Withdrawal fee, annual fee, charge payment | debit overdraft portfolio control with an overdrawn part above zero and savings control with the rest, or savings control with the whole where there is none; credit the charge's income account [[component-72](#component-72)] |
| Withheld tax | debit savings control with the whole amount; for each tax component credit its own account, or savings reference where it has none |
| Dividend payout | debit payable dividends of the organization's activities, credit savings control |
| Escheat | debit savings control, credit escheat liability |
| Start of an office transfer | debit savings control, credit transfers in suspense |
| Withdrawal or approval of an office transfer | debit transfers in suspense, credit savings control |
| Accrual, under accrual accounting | debit interest on savings, credit interest payable |
| Write-off | debit losses written off, credit overdraft portfolio control |
| Charge waiver, hold, release, rejected office transfer | none |

- A fee movement that does not pay exactly one charge ends the operation with an error.

### Operations on savings accounts

#### component-25

When a person activates an approved savings account, or a new client's account is opened active, the system shall do these steps in one unit of work:

1. Read the account and mark it active.
2. Where an opening deposit is due, make a deposit that is not a transfer and book it [[component-26](#component-26)].
3. Pay the activation charges, recompute the account and refuse where the balance would not allow them.
4. Save the account.
5. Book what came into being since step 2 [[component-17](#component-17)].

- For a group of accounts monitored together the steps are repeated for each account within the same request.

#### component-26

When a deposit is asked for with an account, a date, an amount and optionally a payment type, the system shall do these steps in one unit of work:

1. Read the account and its movements [[component-14](#component-14)] and note which exist and which are reversed.
2. Refuse where the account is blocked for credits, not active or not open to deposits, or where the date is in the future, before activation, before the limit on backdated movements or before an office transfer.
3. Add the deposit.
4. Post interest again where the date is before the last posting [[component-16](#component-16)]; otherwise only recompute.
5. Save the deposit, then the other movements, then the account with its totals.
6. Book [[component-17](#component-17)].

- It starts from a person's request, an import, a batch, another operation of this package, or the activation of an account.
- For a group of accounts monitored together a request holds several deposits, made one after another.

#### component-27

When a withdrawal is asked for with an account, a date, an amount and optionally a payment type, the system shall do these steps in one unit of work:

1. Read the account and its movements [[component-14](#component-14)] and note which exist and which are reversed.
2. Refuse where the account is blocked for debits, not active, locked in or not open to withdrawals, or where the date is one a deposit is refused for.
3. Add a movement for each withdrawal fee that applies, then the withdrawal, all with one reference.
4. Post interest again where the date is before the last posting [[component-16](#component-16)]; otherwise only recompute.
5. Refuse where the balance, after holds, would fall below the overdraft limit or the minimum balance, unless the caller asks for no such check.
6. Save the withdrawal, then the other movements, then the account with its totals.
7. Book [[component-17](#component-17)].

#### component-28

When the scheduled dividend posting runs, the system shall add in one unit of work for each unpaid dividend a dividend payout movement to the holder's savings account as a deposit is made [[component-26](#component-26)], dated on the business date, and then mark the dividend as posted with the movement's id, a failure on any undoing the run.

#### component-29

When a person asks for interest to be posted on an account, with an optional date, the system shall do these steps in one unit of work:

1. Read the account and its movements [[component-14](#component-14)].
2. Refuse a date in the future, before activation, before the last movement or before the limit on backdated movements.
3. End with nothing changed where neither the interest rate nor, for an account that may be overdrawn, the overdraft rate is above zero.
4. Post the interest, with no reversal records [[component-16](#component-16)].
5. Save the new movements, then the account.
6. Book [[component-17](#component-17)].

#### component-30

When a person asks for an account's interest to be calculated, the system shall recompute the account, with the reversed and copied movements that may bring [[component-15](#component-15)], and save it without booking anything:

- a later operation finds these movements among those that exist and does not book them.

#### component-31

When the scheduled interest posting runs, the system shall go through the active savings, fixed deposit and recurring deposit accounts page by page:

1. It reads the setting of the limit on backdated movements once.
2. It reads a page: accounts with an id above the last one, up to the configured threads times batch size, and of these the ones that have movements and whose interest is posted till no later than the day before the business date or not at all. With each it reads its totals, its movements, or with the limit on those from the interest-posted-till date, and two GL accounts [[component-73](#component-73)].
3. It shares the page among threads and starts them. While they work, the starting thread and one more each read further pages, from the last account id each knows of, into one waiting list, so the same page may be read into it twice.
4. Each thread works on its share as one group [[component-32](#component-32)].
5. When every thread is done, it takes the next page from the waiting list, as it was read.

- It ends when no page waits; a page in which no account qualifies ends the reading.
- The failure of a group is only logged; the others go on and the run ends as completed.
- A stop of the system leaves the groups already kept and nothing of the others; no run resumes at the place where it stopped.

#### component-32

When a thread of the scheduled interest posting takes a group of accounts, the system shall do these steps in one unit of work, without reading the accounts again:

1. For each account, starting from the data read with the page, note the interest rates; where neither is above zero, leave the account's data as it is.
2. For each other account, recompute the overdrawn parts [[component-15](#component-15)] and post the interest [[component-16](#component-16)] on that data, with no reversal records.
3. Where any account failed, stop. Where no account of the group has a new movement, end with nothing written.
4. Write the totals, the balance and the interest-posted-till date of every account, whatever they are by then, leaving the change number as it is.
5. Add the new movements, each with a new random reference, its overdrawn part and its office.
6. Write reversed or not, reversal record or not, amount, overdrawn part and balances over every movement read, whatever they are by then.
7. Find the new movements by their references [[component-68](#component-68)].
8. Write the entries of each new movement [[component-33](#component-33)].

- Here a hold on an account whose balance is below zero after it also takes an overdrawn part, and a movement added by the run whose part goes back to zero is itself added as reversed beside its copy.
- Any failure undoes the group.
- A movement that was a reversal record when read is taken as an ordinary movement and written back as one.
- The new movements carry no payment detail, charge payment or tax detail.
- An account's step 1 or 2 is tried up to three times where storage reports a conflict.

#### component-33

When the scheduled interest posting writes the entries of a new movement, the system shall credit savings control and debit interest on savings with the whole amount where it found a GL account for both [[component-73](#component-73)], and write no entry otherwise:

- the kind of the movement is not looked at: interest postings, overdraft interest, withheld tax and copies made for a changed overdrawn part are treated alike;
- neither the overdrawn part, the accounting method, an account transfer, an amount of zero nor the office's closure is looked at;
- a movement it marks as reversed gets no entry, then or from a later operation that finds it reversed;
- the entries carry the movement's date and id, the office of the first movement read and the account's id, and as the kind of record they belong to the number that stands for the credit or debit side instead of the one that stands for savings.

#### component-34

When a person pays a charge, or the scheduled runs for annual fees and for due charges find one that is due, the system shall do these steps for each payment:

1. Read the charge and its account with all its movements, with no lock.
2. Refuse where the balance or the overdraft limit does not allow the payment.
3. Add the fee movement, which pays that one charge, and update what the charge owes.
4. Post interest again where the date is before the last posting [[component-16](#component-16)]; otherwise only recompute.
5. Save the movement and the account.
6. Book [[component-17](#component-17)].

- A scheduled run repeats the payment until the charge is no longer due, and makes all its payments, on every account, in one unit of work: with due charges any failure undoes the run; with annual fees a failed payment is logged and the run goes on, but the whole run is undone at its end.

#### component-35

When a person waives a charge of an account, the system shall add a waiver movement, post interest again or recompute as for a fee, save, and book what else changed [[component-17](#component-17)], the waiver itself getting no entry.

#### component-36

When a person ends a recurring charge that is paid beyond its next due date, the system shall undo its latest payments one after another [[component-37](#component-37)] until it is not, in one unit of work.

#### component-37

When a person undoes a movement of an account, or an account transfer is reversed, the system shall do these steps in one unit of work:

1. Read the account with all its movements, with no lock, and note which exist and which are reversed.
2. Find the movement by its id and account [[component-66](#component-66)].
3. Refuse where the account's kind does not allow it, the account is not active, the movement is already reversed, dated before an office transfer or before the limit on backdated movements, or belongs to an account transfer, unless the reversal of that transfer asks for it.
4. Mark it reversed and give back what it paid on a charge.
5. For a withdrawal, do the same with its fee [[component-67](#component-67)].
6. Post interest again where the date is before the last posting [[component-16](#component-16)]; otherwise only recompute; no reversal records are added.
7. Refuse where the balance would not allow it.
8. Save the account.
9. Book [[component-17](#component-17)], not as part of an account transfer unless the movement is found in one [[component-18](#component-18)].

#### component-38

When a person adjusts a deposit or withdrawal with a new date, amount or payment type, the system shall mark the movement and its fee [[component-67](#component-67)] reversed as an undo does [[component-37](#component-37)], add a new deposit or withdrawal with the new values in the same unit of work, post interest again or recompute, save, and book both [[component-17](#component-17)]:

- it refuses a movement of another kind, one already reversed, one of an account transfer, and whatever refuses an undo, a deposit or a withdrawal.

#### component-39

When a person reverses a movement, or in bulk every movement with its reference [[component-68](#component-68)], the system shall do these steps in one unit of work:

1. Read the account and its movements [[component-14](#component-14)], and note which exist and which are reversed.
2. Refuse as an undo does.
3. For each movement, make a reversal record and mark the movement reversed.
4. Post interest again or recompute, adding a reversal record for each movement that marks reversed.
5. Save the account, the movements and the reversal records.
6. Book [[component-17](#component-17)].

- The reversal records of step 3 are not booked; those of step 4 are, as new movements.

#### component-40

When a person places or releases a hold on an amount, the system shall add a hold or release movement, change the amount on hold and save the account, without booking anything:

- movements other than the hold keep the overdrawn part they have; the next operation that recomputes the account goes through the hold as well [[component-15](#component-15)].

#### component-41

When a person closes a savings account, the system shall do these steps in one unit of work:

1. Read the account with all its movements, with no lock.
2. Refuse where it is linked to an active loan, or where interest was to be posted on the closing date and was not.
3. Where asked to, withdraw a balance above zero, not as a transfer and without a fee [[component-27](#component-27)].
4. Refuse where a balance remains; otherwise mark it closed and save it.
5. Disable the standing instructions that name it.

- For a group of accounts monitored together the steps are repeated for each account within the same request.

#### component-42

When a client or group moves to another office, the system shall for each of its active accounts add a movement for the step taken, recompute, save and book [[component-17](#component-17)]:

| Step | Movement | Account afterwards |
| --- | --- | --- |
| Start | start of an office transfer, at the old office | transfer in progress |
| Withdrawal of the transfer | withdrawal of it, at the old office | active |
| Acceptance | approval, at the new office | active, at the new office |
| Rejection | none | transfer on hold |

- The movement carries the account's balance as its amount.

#### component-43

When the scheduled run for dormant accounts runs, the system shall in one unit of work for all accounts:

1. Mark as inactive each account long enough without activity, paying its inactivity charges, and book them [[component-17](#component-17)].
2. Mark as dormant each account long enough inactive, without a movement.
3. Close each account long enough dormant, with an escheat movement for a balance above zero, and book it [[component-17](#component-17)].

- A failure on one account undoes the run.

#### component-44

When a payment network asks to prepare, commit or release a transfer on an account, the system shall do so in one unit of work, not as an account transfer:

| Step | Changes |
| --- | --- |
| Prepare a payment out | a hold with the network's transfer code in its payment detail; refused where one exists or the balance does not allow it |
| Commit a payment out | a release of that hold where it is not released, then a withdrawal [[component-27](#component-27)]; refused where a withdrawal with the code exists, or no hold with the code and the same total |
| Commit a payment in | a deposit [[component-26](#component-26)]; refused where a deposit with the code exists |
| Release | a release of the hold; refused where there is none |

#### component-45

When a person uploads a sheet of savings, fixed or recurring deposit transactions, the system shall send one request for each row [[component-12](#component-12)] and note on the sheet the rows that failed, so that the rows before and after a failed one stand.

#### component-88

When a person submits, changes, approves, rejects, withdraws or deletes an application, blocks or unblocks an account, turns the withholding of tax on or off, or adds, changes or removes a charge of an account, the system shall read the account with no lock, change that data of it and save it, adding no movement and booking nothing:

- only an application not yet approved is deleted, with its account.

### Operations on fixed and recurring deposits

#### component-46

When a person activates a fixed or recurring deposit account, the system shall mark it active, take the deposit from the person as a deposit or from the linked savings account as an account transfer [[component-51](#component-51)], pay the activation charges, post the interest due, save, and book what came into being after the deposit [[component-17](#component-17)].

#### component-47

When a deposit, withdrawal, interest calculation or posting, undo, adjustment, fee or office transfer is made on a fixed or recurring deposit account, the system shall do what it does for a savings account, always reading the account with no lock and all its movements, and treating its own bookings as not part of an account transfer.

#### component-48

When the scheduled run for matured deposits runs, the system shall for each account that has reached maturity do these steps, all accounts in one unit of work:

1. Read the account with all its movements and note which exist and which are reversed.
2. Post the interest up to maturity and mark it matured.
3. For a fixed deposit to be reinvested, withdraw the sum, not as an account transfer, and open the new deposit with it; for one to be paid to savings, make an account transfer. Either books every movement that came into being up to then.
4. After either, save and book again every movement new or reversed since step 3 began that was not saved before it, those booked in step 3 included, but for the withdrawal of an account transfer and its fee.
5. Save and book every movement new or reversed since step 1, those booked in steps 3 and 4 included.

- Steps 3 and 4 do not apply to a recurring deposit or where no instruction is given.
- A failure on one account is logged and the run goes on, but the whole run is undone at its end.

#### component-49

When a person closes a fixed or recurring deposit account, at or after maturity or early, the system shall do these steps in one unit of work:

1. Read the account with all its movements and note which exist and which are reversed.
2. Post the interest due till the closing date.
3. Pay out in the way asked for: a withdrawal to the person or for reinvestment, not as an account transfer [[component-27](#component-27)], or an account transfer to a savings account [[component-51](#component-51)]. Either books every movement that came into being up to then.
4. Mark the account closed and save it.
5. Book as the way of paying out leads to:

| Pay-out | Booking in step 5 |
| --- | --- |
| Transfer to savings | every movement new or reversed since step 1 but the withdrawal and its fee, the interest movements booked in step 3 included |
| Withdrawal or reinvestment, on the early closing of a fixed deposit and on every closing of a recurring deposit | every movement new or reversed since step 1, those booked in step 3 included |
| Withdrawal or reinvestment, on the closing of a fixed deposit that is not early | none |

### Operations: account transfers

#### component-50

When a person asks for an account transfer with a paying and a receiving account, a date and an amount, the system shall do these steps in one unit of work, reading accounts with no lock and all their movements:

| Transfer | Steps |
| --- | --- |
| Savings to savings | read the payer; withdraw as part of a transfer and book [[component-27](#component-27)]; read the receiver; deposit as part of a transfer and book [[component-26](#component-26)]; refuse where the currencies differ; write the transfer record with both movements |
| Savings to loan | the withdrawal and its booking; the loan repayment; the record |
| Loan to savings | the refund of the loan; the deposit and its booking; the record |

- A withdrawal fee is taken where the payer's product applies it to transfers; it is booked as a fee.
- The movements have no payment detail.
- Any refusal undoes both sides.

#### component-51

When another operation needs an account transfer, the system shall make it as a transfer asked for by a person is made [[component-50](#component-50)], within the unit of work of the operation that needs it, with the payment detail and the balance check that operation chooses:

- the operations are the scheduled ones [[component-52](#component-52)], the activation and closing of fixed and recurring deposits, the disbursement of a loan to savings, the payment of loan charges and repayments from savings, and the release of a guarantor's funds;
- one from a loan to a loan is refused.

#### component-52

When the scheduled runs for standing instructions, for interest of deposits to savings or for loan charges from savings run, the system shall read what is due once and make the transfers one after another [[component-51](#component-51)] in one unit of work for the run:

- for a standing instruction it also writes a history line and, after a success, the date of the last run;
- standing instructions and loan charges go on to the next transfer after any failure, deposit interest only after a refusal of the data or of the balance;
- a run with any failure ends as failed and is undone as a whole, the transfers that succeeded and the history lines included.

#### component-53

When loan transactions paid by or into savings are undone, the system shall for each of their transfers not yet reversed reverse the loan side, undo the paying and the receiving savings movement [[component-37](#component-37)], and mark the transfer reversed, all in the unit of work of the loan operation.

### Operations on the choice of GL accounts

#### component-54

When a person creates a savings, fixed deposit or recurring deposit product with cash or accrual accounting, the system shall save the product and write one core mapping for each account name that applies and the mappings given for payment types and charges, in one unit of work:

- overdraft portfolio control, income from interest and losses written off are written only for savings products; escheat liability only where dormancy is tracked; the receivables and interest payable only for accrual;
- a GL account outside the category of its account name is refused: assets for savings reference, overdraft portfolio control and the receivables; liabilities for savings control, transfers in suspense, escheat liability and interest payable; expenses for interest on savings and losses written off; income for the rest;
- a charge or payment type that does not exist is refused.

#### component-55

When a person changes such a product, the system shall in one unit of work read the product and change its mappings, without touching any entry already written:

| Change | Mappings |
| --- | --- |
| Another accounting method | all mappings of the product are deleted, then written as for a new product |
| A GL account for an account name | the core mapping is found [[component-69](#component-69)] and its GL account replaced; refused where there is none, but for escheat liability, which is then written |
| A list for payment types or charges | those listed are changed or written, those not listed deleted; an empty list deletes all |

- The new method is used by the next booking that reads the product.

#### component-90

When a person deletes a savings, fixed deposit or recurring deposit product, the system shall refuse where an account uses it, and otherwise delete the product and leave its mappings.

#### component-56

When a person deletes a payment type, the system shall refuse where a mapping or a payment detail names it, and otherwise delete it.

#### component-57

When a person changes the income account of a charge, the system shall replace it, for the bookings that follow; the credit account of a tax component is given when the component is made and no operation read changes it.

#### component-58

When a person creates, changes or deletes the mapping of a financial activity, the system shall do so as follows, without touching any entry already written:

| Request | Outcome |
| --- | --- |
| Create | refused where the GL account is not of the activity's category or the activity already has a mapping; otherwise written |
| Change | the GL account, the activity or both are replaced, with the same refusals |
| Delete | deleted, without looking at whether bookings need it |

#### component-59

When a person creates, changes or deletes an accounting closure of an office, the system shall do so as follows:

| Request | Outcome |
| --- | --- |
| Create | refused where the date is in the future, before the office's latest closure or the same as one of its closures; otherwise written, without looking at movements being made or without entries |
| Change | only the comments change |
| Delete | refused unless it is the office's latest; otherwise deleted |

#### component-60

When a person changes, disables or deletes a GL account, the system shall refuse to disable one that a product mapping names, to turn one with entries into a heading, and to delete one with entries or with accounts below it:

- mappings of financial activities, charges and tax components are not looked at when it is disabled;
- storage refuses to delete one that an entry, a financial activity's mapping, a charge or a tax component names; it does not refuse for a product mapping.

#### component-89

When a person changes one of the organization's settings [[component-9](#component-9)], the system shall replace its value for the operations that read it afterwards, without touching any movement or entry.

### Operations on entries from elsewhere

#### component-61

When a person writes manual entries, or other parts of the system write entries for loans, shares, clients, provisions, investors, tellers or opening balances, the system shall add entries with GL accounts of the writer's choice, which may be those savings are mapped to, and none that names a savings movement.

#### component-62

When a person reverses entries by their transaction text, the system shall take only manual entries that are not reversed, refuse where fewer than two are found or the office is closed for their date, write the opposite entries and mark the first ones reversed, so that the entries of a savings movement are never reversed this way.

#### component-63

When the scheduled run for running balances runs, or a person's request leads to it, the system shall read the entries not yet computed in order of date and id and write only their running balances.

#### component-64

When a person or program reads entries, balances, a trial balance or a report, or attaches extra data to a movement, the system shall change neither movements nor entries.

### Identification

#### component-65

When an operation needs an account, the system shall find it by its id, which matches one or none, refusing the operation for none.

#### component-66

When an undo, adjustment or reversal needs a movement, the system shall find it by its movement id together with the account's id, which matches one or none, refusing for none.

#### component-67

When a withdrawal is undone, or any movement adjusted, the system shall take as its fee the movement of the same account whose id is the movement's plus one, where it is a withdrawal fee not reversed, and take none otherwise:

- the fee found is not compared with the withdrawal by reference, date or amount;
- a second fee of the same withdrawal is not looked for.

#### component-68

When an operation looks for movements by reference, the system shall match every movement with that reference, on any account, and take all of them:

| Operation | Result |
| --- | --- |
| Bulk reversal | the movements of one withdrawal and its fees, or the single movement; for a movement without a reference the search is made with no reference |
| Scheduled interest posting | each new movement by the reference it was just given; one it does not find gets no entries |

#### component-69

When a booking or a product change needs the GL account of an account name, the system shall find the core mapping by product id, kind of product and account name:

| Matches | Outcome |
| --- | --- |
| One | its GL account |
| None | the operation ends with an error |
| Several | the operation ends with an error; none is chosen |

#### component-70

When a booking needs savings reference, the system shall first find the core mapping [[component-69](#component-69)] and then look for a mapping that also names the movement's payment type, taking it where there is one and the core mapping where there is none:

- the core mapping must exist even where the other is taken;
- several with the same payment type end the operation with an error;
- a movement whose payment detail is missing or names no payment type is looked up with no payment type;
- other account names are never looked up by payment type.

#### component-71

When a booking needs the liability transfer account or that of another financial activity, the system shall find the organization's mapping by the activity, which matches one or none, and refuse the operation for none.

#### component-72

When a fee is booked, the system shall take the GL account to credit from the first of these that exists:

1. the income account of the charge itself;
2. the mapping of the product for that charge, under income from penalties for a penalty and income from fees otherwise;
3. the core mapping under that name, which must exist in any case [[component-69](#component-69)].

#### component-73

When the scheduled interest posting reads an account, the system shall find the GL accounts of savings control and of interest on savings by the product's id and the account's number alone:

- neither the kind of product, a payment type nor a charge is compared, so a mapping of a loan or share product with the same id and number matches too;
- it may match none, one or several; it takes those of the first line storage returns for the account, and their order is not set.

#### component-74

When a booking needs the closure of an office, the system shall take the one with the latest closing date for the account's office, or none where the office has none, without looking at the offices above it.

#### component-75

When a booking asks whether a movement belongs to an account transfer, the system shall count the transfer records that name its id as paying or receiving movement, any number above zero meaning yes:

- a copy of a transfer's movement made while recomputing is named by no record;
- a transfer's own movements are booked before its record is written.

#### component-76

When a scheduled run looks for what is due, the system shall take every account, charge, instruction or dividend that matches when it asks, once at the start of the run, and look each up again by its id when its turn comes, but for the scheduled interest posting, which uses the data first read.

### Together

#### component-77

The system shall let the operations on an account be in progress at once except as this package says, by what each does before it changes the account:

| Name | Operations |
| --- | --- |
| Locking | with the limit on backdated movements on: deposit, withdrawal, interest posting and calculation on request, reversal, hold, release |
| Comparing | with the limit on: activation, dividend, fee, waiver, end of a charge, undo, adjustment, closing, office transfer, dormancy, payment network, the other changes of an account's data, every operation on a fixed or recurring deposit, every account transfer and its undoing; with the limit off: these and the locking ones |
| Scheduled interest | the scheduled interest posting |

#### component-78

While one operation is in progress on an account, when another, or a second run of the same, starts on that account, the system shall act by the kinds of the two [[component-77](#component-77)]:

| Earlier | Later | Both in progress | Outcome |
| --- | --- | --- | --- |
| Locking | Locking | no | the later waits at its first read until the earlier ends, then works on what that left |
| Locking | Comparing | yes | the later reads the account as it was; when it saves it waits for the earlier, then is refused where the earlier changed the account |
| Comparing | Locking | yes, until the earlier has begun to save the account; from then on the later waits | where the later locks first, the earlier is refused when it saves; where the earlier has begun to save, the later works on what it left |
| Comparing | Comparing | yes | the first to save stands; the other waits for it to end and is refused |
| Scheduled interest | Locking or Comparing | yes | [[component-79](#component-79)] |
| Locking or Comparing | Scheduled interest | yes | [[component-79](#component-79)] |
| Scheduled interest | Scheduled interest | yes, for a page read twice in one run | [[component-80](#component-80)] |

- A refusal undoes the operation; made as a request it starts again from the first read [[component-12](#component-12)], made by a scheduled run it is a failure of that run.
- The comparison is of the account's change number, so an operation that saves no change of the account itself is not refused.

#### component-79

While the scheduled interest posting has read an account and not yet kept its group, when any other operation changes that account, the system shall refuse neither:

| Order | Outcome |
| --- | --- |
| The other operation is kept before the group is written | the group writes its totals and the movements it read over what the other left; movements the other added stay, are not in those totals and were not counted for the interest or the overdrawn parts; a movement the other reversed is written back as the scheduled run computed it |
| The other operation read before the group was kept and saves after it | it finds the change number unchanged and saves its totals and the movements it changed over those of the group; the group's movements and entries stay |
| Both write the account at once | the later waits for the earlier to end and then writes |

- An operation that starts after the group is kept works on what it left.

#### component-80

While a scheduled run holds the same page twice, when both copies are worked on, one after the other or at once, the system shall post both from the data each was read with, so that the second adds interest movements and entries for the same period where its copy was read before the first was kept.

#### component-81

While a scheduled job is marked as running [[component-10](#component-10)], when it is started again by its schedule or a person, the system shall not start it:

- the mark is set under a lock and removed when the run ends or the server starts its schedule;
- where setting the mark fails three times, the job runs without it;
- two different jobs may be in progress at once, and act on an account as [[component-78](#component-78)] says.

#### component-82

While an operation is in progress on one account, when another starts on other accounts only, the system shall let both be in progress:

- an account transfer acts on its payer first and then on its receiver; where a second transfer goes the other way at the same time, both may wait for each other until storage ends one, which is then handled as a refusal [[component-78](#component-78)];
- two transfers with one account in common act on that account as [[component-78](#component-78)] says, and the refusal of one side undoes both.

#### component-83

While an operation that books is in progress, when the product's mappings or method, a financial activity's mapping, a charge's income account, a GL account or a setting is changed, the system shall let both be in progress, with nothing making either wait for the other or refusing it:

- each lookup takes what its unit of work can see at that moment, so one booking may take some GL accounts from before the change and others from after it where storage shows it changes kept meanwhile;
- while a change of method has not been kept, bookings see the mappings from before it;
- each setting is read separately, when the operation needs it;
- the scheduled interest posting uses the GL accounts read with the page and the limit setting read at the start of the run.

#### component-84

While an operation that books is in progress, when a closure of its office is created or deleted, the system shall let both be in progress: the booking goes by the latest closure it could see when it began to book, and the closure is written without regard to it.

#### component-85

While one change to the choice of GL accounts is in progress, when another starts, the system shall act by what they change:

| Both change | Outcome |
| --- | --- |
| The mappings of one product | both are in progress; neither is refused for having read old data; on the same mapping the later to be kept stands, and where both add one, both stay |
| The mapping of one financial activity | both are in progress; a second mapping for one activity is refused by storage; a second change of one mapping stands over the first |
| The closures of one office | both are in progress; a second closure with the same date is refused by storage; with different dates each is compared only with the closures it can see |
| One GL account | both are in progress; the later to be kept stands |
| Different records | both are in progress, without effect on each other but where storage refuses to delete a record another one names |

- A second run of the same operation acts in the same way.

#### component-86

While an operation writes entries, when any other operation writes, reverses or reads entries or computes running balances, the system shall let both be in progress:

| Other operation | Outcome |
| --- | --- |
| A booking, manual entries or entries from elsewhere | each adds its own entries; none looks at the other's |
| The reversal of manual entries | does not touch the entries of a savings movement; two reversals of the same manual entries are both in progress, and nothing read compares them |
| Running balances | computes the entries it can see; later ones are left for the next run; it changes nothing else of an entry |
| Reading | sees the entries that are kept |
| Deleting or turning into a heading a GL account | looks for the entries it can see; storage refuses the deletion where an entry names the account |

#### component-87

While a request with an idempotency key is under processing, when another with the same action, kind of record and key arrives, the system shall refuse it after the attempts of [[component-12](#component-12)], both never being in progress:

- two requests with different keys, or with none given, are two operations even where everything else is equal.

## Verification
