# What the code does around undoing a repayment on a re-aged loan

"Share" below means the part of one charge that one instalment carries.
"Replay" means working out every transaction of a loan again, from the first, over a fresh schedule.

## Held

### H1 Loan

- Parts: terms (principal, rate, number and frequency of repayments, schedule type, payment allocation strategy and rules, whether interest is recalculated), status, sub-status, summary totals, overpaid amount, dates (disbursement, closed, charged off, last closed business day, interest recalculated on), non-performing flag, and a version number that rises when the loan's own row is written.
- Status values that matter here: submitted, approved, active, overpaid, closed with obligations met, closed written off, closed rescheduled, transfer in progress, transfer on hold. Sub-status values that matter here: charged off, foreclosed, contract terminated, withdrawn.
- "Progressive" is a schedule type. A progressive loan uses the advanced payment allocation strategy.
- Holds its instalments (H2), charges (H3), transactions (H5) and term changes (H7). Taking one out of the loan's collection of instalments, charges, transactions or term changes deletes it when the loan is written.
- One loan is distinct from another by its generated id. It also has an account number and an optional external id.

### H2 Instalment

- Parts: number, from date, due date; charged, paid, waived, written off and accrued amounts for principal, interest, fees and penalties as they apply; credited principal and interest; paid early and paid late totals; the date it was settled and a settled flag.
- Flags: additional (sits after the last scheduled one to carry something due later), down payment, re-aged. A regular instalment has none of the three.
- Holds the shares placed on it (H4) and the links to the transactions that paid it (H6). Clearing either collection deletes what was in it when the loan is written.
- Distinct by generated id. The number orders the instalments of a loan and is used to find them. Nothing in the database makes the number unique within a loan.

### H3 Charge

- Parts: amount, percentage, minimum and maximum cap, paid, waived, written off and outstanding amounts, due date, submitted date, time type, calculation type, fee or penalty, active or inactive, paid flag, waived flag, optional external id.
- Time types that matter here: on a given due date, instalment fee, overdue instalment, at disbursement, at a tranche, at a down payment.
- Holds its own collection of shares (H4). This is a second collection over the same records that instalments hold. The two are filled separately, in the program's memory, and are only brought together by reading from the database.
- A charge made inactive empties its own collection of shares.
- Distinct by generated id.

### H4 Share of a charge on an instalment

- Parts: the charge, the instalment, amount, paid, waived, written off and outstanding amounts, amount paid through a charge payment, paid flag, waived flag.
- An instalment fee has a share for each instalment it falls on. A charge of any other kind has shares only after a re-aging has spread it.
- Distinct by generated id only. Nothing in the database or in the code's notion of equality keeps one charge from having two shares on one instalment.

### H5 Transaction

- Kinds include disbursement, repayment and the kinds treated like it (goodwill credit, refunds, charge adjustment, down payment, interest payment waiver), waive interest, waive charges, charge payment, accrual, accrual activity, chargeback, credit balance refund, capitalized income, charge-off, write-off, contract termination, re-age, re-amortize, and transfer markers.
- Parts: date, submitted date, amount, principal, interest, fee, penalty and overpaid portions, reversed flag and date, "adjusted by a person" flag, external id, version number, relations to other transactions (replayed, chargeback, linked refund), links to instalments (H6) and to charges (H8).
- Distinct by generated id.

### H6 Link from a transaction to an instalment

- Parts: transaction, instalment, principal, interest, fee and penalty portions and amount.
- Held in the transaction's collection and in the instalment's collection.

### H7 Term change

- A due date change, interest rate change, interest pause or added repayment periods, with the date from which it applies, value and active flag. Replayed together with transactions and charges.

### H8 Link from a transaction to a charge

- Parts: transaction, charge, amount, instalment number. The number is a plain value, not a reference to an instalment.

### H9 Re-age agreement

- Parts: frequency type and number, first due date, number of instalments, interest handling, optional reason. One belongs to each re-age transaction.
- Interest handling values: default, equal amortization of the payable interest, equal amortization of the full interest, waive interest.
- This is where the agreed number of new instalments is held.

### H10 Stored interest schedule

- One per progressive loan: the repayment periods with their balances and rates as text, the format version of that text, the business date it was worked out for, a version number and the time it was changed. The database allows one per loan.

### H11 Daily processing lock

- One per loan at most: who holds it (batch or on-demand daily processing), when, for which business day, and an error if that processing failed.

### H12 Request record

- One for each command sent to the system, with an idempotency key, a state (under processing, processed, error, awaiting approval, rejected) and the saved answer.

### H13 Business date and daily processing date

- Per tenant. The day the system treats as today, and the day daily processing has to reach.

## Operations

Unless an entry says otherwise, an operation started by a person or another program runs in one database transaction with all its steps, its accounting entries and its answer. A refusal or a failure at any step leaves what was held before. Reads of the loan at the start of an operation take the loan, its instalments, charges and transactions as last committed.

O1 to O12 are the parts that other operations are made of.

### O1 Rebuild the schedule from the loan's terms

- Started by: other operations.
- Given: the loan and its terms, disbursements and term changes.
- Steps:
  1. Works out a new schedule from the terms.
  2. For each period of it, finds the loan's instalment with the same number. If there is one, overwrites it: balances go to zero, its collection of shares is emptied, dates and due amounts are taken from the new period, and the additional and re-aged flags are taken off. The record keeps its id. If there is none, adds a new instalment.
  3. Takes out of the loan every instalment whose number is not in the new schedule.
  4. Updates the loan's totals.
  5. Recalculates each active charge that is not waived (O11).
- The charges' own collections of shares are not touched by steps 2 and 3. Step 5 touches them only for instalment fees.
- Ends: with the regular schedule in memory, transactions not yet applied. If no schedule comes out of step 1, nothing changes.

### O2 Rebuild the schedule on a loan whose interest is recalculated

- Started by: other operations (named where they use it).
- Steps:
  1. Returns with nothing changed if interest is not recalculated or the loan is non-performing. The callers that prepare a full replay use O1 instead for a charged-off loan and for a non-performing progressive one.
  2. Works out a new schedule and overwrites, adds and removes instalments by number as in O1. Where the new schedule comes as periods, shares on overwritten instalments are emptied. Where it comes as instalments, amounts, dates and flags are copied.
  3. Notes today as the day interest was recalculated.
  4. For each active charge not due at disbursement: refreshes the link of an overdue charge to its instalment, and recalculates the charge (O11) if it has no due date or is due on or after the last transaction made by a person. Other charges stay as they are. On a loan that is not progressive, a charge due after the last instalment is made inactive.

### O3 Replay every transaction

- Started by: other operations.
- Given: the loan's instalments, its active charges and its transactions that are not reversed, plus a new one where the caller has one.
- Steps for a progressive loan:
  1. If there are no transactions, returns with nothing changed.
  2. Sets the paid amount of every active charge not due at disbursement back to zero, with that of each share in the charge's own collection.
  3. Takes out all instalments flagged re-aged, then all flagged additional.
  4. Sets the balances of the rest to zero.
  5. Starts a new interest schedule from what remains.
  6. Puts term changes, charges and transactions into one order. A charge stands at its submitted date, or at its due date where that is earlier. A transaction stands at its date. On the same day disbursements come first, then the order of submission and creation.
  7. Goes through that order: a term change alters the interest schedule and the instalments. A charge is applied once (O4), and after a charge that is still unpaid, earlier transactions that ended overpaid are allocated again. A transaction is applied (O5), or if it is a re-aging, by O6, O7 or O8.
  8. Reverses the transactions that were replaced and links the new ones to them.
  9. Brings interest up to the target day.
  10. Takes out a last additional instalment on which nothing is due and sets the settled flags.
- Afterwards, for the forms that save: adds the new transactions to the loan, updates totals, works the accrual activity again and stores the interest schedule (O10). Then it writes each new transaction to the database at once, which also writes what else is pending, posts accounting entries and sends events. If a linked fee refund is now due that did not exist, replays once more.
- Ends: with schedule, charges and transactions rebuilt; or with an error raised by one of the steps, which passes to the caller.

### O4 Apply a charge to the schedule

- Started by: O3, and by operations that add or waive a charge.
- Steps:
  1. A charge on a given due date that falls after the last instalment (down payments left out): if the last one is additional, moves its due date out to the charge's; if not, adds an additional instalment, numbered one above the count, from the last due date to the charge's.
  2. Adds the charge's amount, waived and written-off amounts to the fees or penalties of the instalment whose period holds the due date. The first period includes its first day. An instalment fee is added to every regular instalment. A down payment fee is added to its down payment.
  3. On an additional instalment, restores the accrued amount from earlier accruals and writes the instalment's number on their links.
- No share is made for a charge on a given due date.

### O5 Apply one transaction to the schedule

- Started by: O3, O9.
- Steps:
  1. A transaction already saved is worked on as a copy. If the result has the same amounts, the old one stays and only its links are renewed. Otherwise the copy is to replace it.
  2. Allocates a payment over instalments by the product's rules (past due, due, in advance).
  3. For fees and penalties paid on an instalment, picks the charges that belong to it: instalment fees with a share for its number; on a re-aged instalment, also any charge with a share for its number; and any charge due in its period. All active charges are considered, whether or not O3 has reached them. Shares are looked up in the charge's own collection.
  4. Pays the picked charges, earliest unpaid first, until the amount is used up, and writes a link to each (H8) with the instalment number. A charge that takes nothing is passed over. For instalment fees the share with that number is paid too.
- What is left over becomes overpaid.

### O6 Re-aging step: equal shares, on a loan whose interest is recalculated

- Started by: O3 when it reaches a re-age transaction with equal amortization of payable interest, or of the full interest, on an interest-bearing loan with interest recalculation.
- Given: the instalments as rebuilt so far, the interest schedule, active charges, the re-age agreement.
- Steps:
  1. Works out outstanding principal and interest from the interest schedule. With payable interest, interest runs to the re-age date; with full interest, to maturity.
  2. Finds principal and interest that sit only on additional instalments and lifts them off. An additional instalment left with nothing due and nothing paid is taken out.
  3. Goes through all instalments, down payments included. From each it lifts the outstanding principal, interest, fees and penalties, and notes each charge that belongs to it (as in O5 step 3) with something outstanding. The notes form one list, joined instalment by instalment. The accrued parts kept are those of the last instalment that had any.
  4. Sets the re-age transaction's portions. Reverses it if they come to zero, and goes on.
  5. Divides fees, penalties, accrued amounts and the outstanding amount of each noted charge into as many shares as the agreement has instalments. Each share is the rounded quotient and the last takes the rounding difference. If the rounded shares would exceed the total, the total runs out earlier and later shares are zero.
  6. Lifts what was paid on regular instalments due on or after the re-age date, with the links to the transactions that paid it.
  7. Re-shapes the interest schedule: closes the periods before the re-age date at what was paid; if the original maturity is not before the re-age date, ends a period on that date to hold what was paid early; drops the later ones; adds as many new periods as the agreement has instalments, due at the first due date and then at the agreed frequency; sets interest to zero from then on.
  8. Takes out instalments due on or after the re-age date, except down payments and additional ones. Takes out additional instalments due not after the new maturity unless something was paid, waived or written off on them. An additional instalment due after the new maturity stays, starting there.
  9. For each period of the interest schedule due before the re-age date, finds the instalment with the same dates and cuts it to what was paid. Raises an error if there is none.
  10. For each other period, adds an instalment flagged re-aged. The one holding early payments gets those and no shares. Each of the others gets its part of fees, penalties and accruals, and a new share for every noted charge.
  11. Takes out regular instalments that matched no period. Numbers all from one in date order and joins their dates.
- The new shares are added to the instalment's collection. The charge's own collection is not changed.
- Ends: with the new instalments, or with the error of step 9.

### O7 Re-aging step: equal shares, without interest recalculation

- Started by: O3 or O9 for equal amortization of payable or full interest on an interest-bearing loan without interest recalculation, and for every handling except waive interest on a loan without interest.
- Steps:
  1. Lifts outstanding amounts and notes charges as in O6 step 3. With payable interest on an interest-bearing loan, interest is taken from the interest schedule up to the re-age date; without that schedule at hand it raises an error.
  2. Sets the re-age transaction's portions. If they come to zero, reverses it and stops.
  3. Divides principal, interest, fees, penalties, accruals and each noted charge into as many shares as agreed.
  4. The first new number is one above the last instalment (down payments left out) due before the earlier of the first due date and the re-age date.
  5. Strips what was paid from regular instalments due on or after the re-age date. If the re-age date is not after the original maturity, adds an instalment flagged re-aged, due on the re-age date, holding what was paid early, and moves later numbers up by one.
  6. Places each new instalment by number: where none has the number, adds it. Where a regular one has it, the two are merged into a re-aged one. Where an additional one has it, they are merged if the additional one is due no later than the new one; otherwise numbers from there move up by one and the new one is added.
  7. Adds a new share for every noted charge to the instalment that resulted. The charge's own collection is not changed.
  8. Takes out regular and re-aged instalments numbered above the last new one on which nothing was paid. Numbers all from one in date order.
- With the default handling on a loan without interest, fees, penalties and charges are not divided. Charges are moved to instalments by number.

### O8 Re-aging step: default handling with interest recalculation

- Started by: O3 or O9 for a re-age with default interest handling on an interest-bearing loan.
- Steps: works out new equal repayments with interest over the agreed number of periods in the interest schedule, takes amounts off additional instalments, notes the charges of instalments due on or after the re-age date, removes those instalments, adds re-aged ones from the interest schedule, puts each charge by its due date, and renumbers.
- Ends with an error if the loan does not recalculate interest. Waive interest also ends with an error on every loan.

### O9 Apply only the latest transaction

- Started by: other operations when the new transaction is the last one.
- Steps: reads the stored interest schedule and brings it forward (O10); applies the one transaction (O5 to O8) over the instalments as they stand, re-aged ones included; adds replaced transactions; updates totals; writes and posts as in O3.
- Ends with an error if a progressive loan has no stored interest schedule.

### O10 Store or refresh the interest schedule

- Started by: O3, O9, and operations that need interest up to today.
- Store: finds the loan's one record or makes it, and writes text, format version, business date and time.
- Refresh: reads the record; if it was worked out for an earlier day than asked, works interest out to that day and changes the interest on the loan's instalments in memory. The text itself is written only by a store.

### O11 Recalculate one charge

- Started by: O1, O2, adding or changing a charge.
- Steps: works out a percentage charge again from its base; keeps a flat amount; works out what is outstanding. For an instalment fee, makes new shares for the instalments that are not additional, down payment or re-aged, and takes the old ones out of the charge's own collection and out of their instalments. While the loan is submitted or approved, it first empties the shares of the charge and of every instalment. The fee's amount becomes the sum of its shares. For other charges no share is made or removed.

### O12 Rebuild the interest schedule of an outdated loan

- Started by: any change request to a loan, before it, where the stored interest schedule is missing or in an older format; and daily processing for the same reason.
- Steps:
  1. Reads which of the named loans need it, for loans that are active, overpaid or closed.
  2. In a transaction of its own that keeps no changes, rebuilds the schedule (O1 or O2) and replays (O3).
  3. Stores the resulting interest schedule. For a request this is a transaction of its own that is committed before the request starts; in daily processing it is part of that loan's work.
- Instalments, charges and shares stay as stored. If it fails, the request does not run.

### O13 Undo a repayment

- Started by: a person or program sending a transaction change with amount zero for a repayment.
- Given: loan, transaction, date, amount zero, optional reversal external id and note.
- Steps:
  1. Before the request: O12 where needed; daily processing for the loan where it is behind (O77); refusal where daily processing holds the loan.
  2. Finds the transaction by its id and the loan's, then the loan.
  3. Refuses if: there is no such transaction; the loan is closed as foreclosed; the client or group is not active; the transaction is part of an account transfer; the loan is written off; the transaction has a chargeback; it is an interest refund or fee refund.
  4. Refuses if the date given is a holiday or a non-working day and that is not allowed; if the transaction is dated before the client's or group's transfer; if it is already reversed, as only kinds that are not reversed are accepted; if a later charge refund depends on it.
  5. Marks the transaction reversed and adjusted by a person.
  6. Rebuilds the schedule from the terms (O1). This form is used also where interest is recalculated.
  7. Replays (O3) the loan's transactions that are not reversed. A re-aging dated after the undone repayment is worked again here, by O6, O7 or O8.
  8. Sets the loan's status. On a multi-tranche loan, refuses if more principal is repaid than was paid out.
  9. Works existing accruals again and, with interest recalculation, posts income.
  10. Writes the instalments, then the loan with everything it holds.
  11. Saves the note, sets the status again, works accruals and the delinquency tag, posts accounting entries, sends events.
- Ends: done; refused; or failed. A clash of external ids at step 10 is reported as a refusal and any other database error is passed on.
- What it holds between steps 6 and 10: the shares read from the database are still in the charges' own collections, while the instalments' collections hold only what step 7 put there. The code does nothing between 6 and 10 to the charges' own collections of a charge on a given due date, except setting paid amounts to zero.

### O14 Change a repayment to another amount or date

- Started by: the same request as O13 with an amount above zero.
- Steps: as O13, and also refuses for kinds that may not be edited and for merchant or payout refunds with linked refunds. A new transaction is added before the replay at step 7, and saved and posted before step 10.
- Ends as O13, with the new transaction in place of the old.
- Changing the amount to another value is open to every kind marked editable, not only to repayments.

### O15 Undo a merchant-issued or payout refund

- As O13. At step 5 it also reverses the interest refunds and fee refunds linked to it, posting and announcing each.

### O16 Undo a goodwill credit

- As O13.

### O17 Undo a down payment

- As O13. The down payment instalment stays part of the terms and is rebuilt at step 6.

### O18 Undo a charge adjustment

- As O13.

### O19 Undo a charge refund

- As O13. The refund transaction's own link to its charge is reversed with it.

### O20 Undo an interest waiver

- As O13.

### O21 Undo a charge waiver through a transaction change

- As O13, and before it puts the waived amount back on the charge and, for an instalment fee, on the share with the instalment number written in the link.

### O22 Undo a chargeback

- Steps: as O13 up to step 5, only on a progressive loan. Then removes its relation to the repayment, rebuilds from the terms (O1) and replays (O3). Goes on from step 8.

### O23 Undo a credit balance refund

- Steps: as O13 up to step 5. The schedule is not rebuilt and nothing is replayed for this kind in this path. Then as O13 from step 9.

### O24 Undo a capitalized income

- Steps: refuses if part of it was adjusted; marks its balance deleted and writes that; reverses; rebuilds (O2 or O1) and replays (O3).

### O25 Undo a capitalized income adjustment

- Steps: gives the amount back to the capitalized income balance and reverses, then as O13.

### O26 Undo a buy down fee

- Steps: refuses if adjusted; marks its balance deleted; reverses. The schedule is not rebuilt for this kind. Then as O13 from step 9.

### O27 Undo a buy down fee adjustment

- Steps: gives the amount back to the buy down fee balance; reverses. The schedule is not rebuilt. Then as O13 from step 9.

### O28 Re-age a loan

- Started by: a person or program, with first due date, frequency, number of instalments, interest handling, optional amount, reason and note.
- Steps:
  1. As O13 step 1. Reads the loan.
  2. Refuses unless the loan is progressive with advanced allocation and active, not charged off, contract terminated or withdrawn, the first due date is not before disbursement, the numbers are positive, no re-aging that is not reversed was made on this business day, and principal is outstanding (this last one is not asked of a back-dated one).
  3. Makes the re-age transaction, dated today or on the first due date if that is earlier.
  4. If it is back-dated, is one of the two equal amortizations, or a term change applies later: rebuilds from the terms (O1) and replays (O3) with it. The transactions replayed are read from the database here. Otherwise applies it alone (O9).
  5. Refuses if an amount was given and differs from the result.
  6. Writes the re-age transaction to the database, with the rest that is pending.
  7. Saves the note and sends events; the delinquency tag follows from one.
- Ends: re-aged, or as before.

### O29 Preview a re-aging

- Steps: as O28 steps 2 to 4 without saving, in a transaction of its own that keeps no changes. Returns the schedule.

### O30 Undo a re-aging

- Steps: takes the latest re-age transaction that is not reversed; refuses if there is none; rebuilds from the terms (O1); refuses if a later charge refund depends on it; marks it reversed and writes that; replays (O3); saves note, sends events.
- Ends: with the schedule without that re-aging. Earlier re-agings are worked again.

### O31 Re-amortize a loan

- Steps: checks; makes a re-amortize transaction; with interest recalculation rebuilds and replays with it (O3), otherwise applies it alone (O9); saves; events.

### O32 Undo a re-amortization

- Steps: takes the latest one; rebuilds from the terms; marks it reversed; replays; writes the loan; events.

### O33 Preview a re-amortization

- As O31 without keeping changes.

### O34 Record a repayment

- Started by: a person, program, imported file, standing instruction, account transfer or batch.
- Steps: as O13 step 1; checks status, date, holiday, amount; makes the transaction. If it is the latest, no charge is affected by an earlier date and the loan allows it, applies it alone (O9). Otherwise rebuilds from the terms (O1) and replays (O3). Then status, accruals, writes instalments and loan, delinquency tag, entries, events.

### O35 Record a goodwill credit

- As O34 with its own kind and allocation rule.

### O36 Record a recovery payment on a written-off loan

- As O34, with a refusal if more than was written off. Replays or applies alone; totals are updated, the status change is that of a recovery.

### O37 Record a down payment

- As O34. Also made by the system itself at disbursement where the product says so.

### O38 Record an interest payment waiver

- As O34 with its own kind.

### O39 Record one repayment for a group's linked loans

- Steps: for each child loan, O34 in turn, in one transaction.

### O40 Record repayments from a collection sheet

- Steps: for each loan on the sheet, O34. The sheet may also hold disbursals (O62).

### O41 Record a merchant-issued refund

- Steps: makes the refund and, where the product says so, an interest refund and a fee refund linked to it. Each is applied alone (O9) where possible, otherwise the schedule is rebuilt and replayed with them.

### O42 Record a payout refund

- As O41.

### O43 Record a manual interest refund

- Steps: finds the refund it belongs to; makes the interest refund; applies it alone or rebuilds and replays.

### O44 Record a cash refund on an active loan

- Steps: refuses a date not after the last repayment; makes a refund transaction that takes money back from what was paid and applies it alone, with no rebuild and no replay; writes the transaction; accruals, entries, events.

### O45 Refund a credit balance

- Steps: refuses a date in the future or not after the last repayment, and more than is overpaid; adds the refund to the loan and sets the status; writes the transaction; accruals, entries, events. The schedule is not rebuilt and nothing is replayed at this time. A later replay applies the refund like any other transaction, and may put its amount on an additional instalment.

### O46 Charge back a repayment

- Steps: finds the repayment by id; refuses more than its amount less earlier chargebacks; makes the chargeback and relation; applies it alone or rebuilds and replays. After maturity the amount is put on an additional instalment.

### O47 Waive interest

- Steps: refuses more than is outstanding; as O34 with the waiver kind.

### O48 Recover from guarantors

- Steps: sends transfers from guarantors' savings, each becoming a repayment (O34).

### O49 Add a charge

- Steps: refuses on a charged-off loan, before disbursement or with zero amount; adds the charge and writes it. On a progressive loan: if it stands after the last payment, applies it (O4) and refreshes interest (O10) with no replay; otherwise rebuilds and replays. Status, accruals, tag, writes, events.
- A charge due after the last instalment makes or moves out the additional one.

### O50 Change a charge

- Steps: only before approval. Changes amount or due date, recalculates (O11), rebuilds the schedule, saves.

### O51 Delete a charge

- Steps: only before approval. Takes it out of the loan, which deletes it with its shares.

### O52 Waive a charge

- Steps: refuses unless active, unpaid and not waived; for an instalment fee picks one share by due date, else by number, else the first unpaid. Marks the amount waived and makes a waiver transaction. On a progressive loan rebuilds from the terms (O1). Then, if the charge is not due at disbursement and partly or fully paid, replays (O3); otherwise applies charges to the schedule without replaying transactions. Saves transaction and loan.

### O53 Undo a charge waiver

- Steps: only for a charge on a due date or an instalment fee; refuses if reversed already, paid, not active, or on or before a charge-off. Reverses the waiver, puts the amount back on the charge and on the first instalment whose period holds the due date. No rebuild and no replay; refreshes interest (O10). Saves.

### O54 Pay a charge from savings

- Steps: finds the charge and, for an instalment fee, the share by number; transfers from the linked savings account; makes a charge payment and applies it to that charge and to the one instalment with the number, or whose period holds the due date; saves. No rebuild and no replay. Also run by a scheduled job for charges due.

### O55 Adjust a charge

- Steps: refuses more than is available; makes a charge adjustment linked to the charge; with interest recalculation rebuilds and replays, otherwise applies it alone; writes the loan.

### O56 Refund a charge

- Steps: finds paid instalments of the charge; makes a charge refund as O34 and writes a link to the charge.

### O57 Apply penalties for overdue instalments

- Started by: daily processing and a scheduled job.
- Steps: skips a charged-off loan. For each overdue instalment, found by number, adds the penalties not yet added, each linked to it; may add an instalment after the last. On a progressive loan rebuilds from the terms (O1) and replays. Where interest recalculation compounds fees and a penalty reaches back in time, it instead rebuilds by O2 and replays, or does neither on a charged-off loan. Writes the loan.

### O58 Deactivate overdue penalties

- Steps: finds the loan's overdue penalties from a date; makes each inactive, which empties its shares, and writes it; takes accrued penalties off instalments from the date; reverses the accruals (O98); writes the loan.

### O59 Disburse a loan

- Steps: checks; records the disbursement; rebuilds (O2 or O1, by the loan's settings); replays; may make a down payment; saves. Later tranches go the same way.

### O60 Disburse to savings

- As O59, with a transfer to the savings account.

### O61 Disburse without the automatic down payment

- As O59 without the down payment.

### O62 Disburse many loans from a collection sheet

- O59 for each loan, in turn.

### O63 Undo all disbursements

- Steps: reverses all transactions; sets charges, with the shares in their own collections, back to the original; makes overdue penalties inactive; sets instalments back or rebuilds them; no replay; reverses transfers; saves.

### O64 Undo the last tranche

- Steps: refuses if a repayment, waiver or charge payment came later; reverses the disbursement; drops later term changes; rebuilds (O2 or O1) and replays; saves.

### O65 Add or delete planned tranches

- Steps: refuses on a charged-off, unapproved, overpaid or closed loan, and once all is paid out; replaces the planned tranches; rebuilds from the terms (O1) and replays; accruals; writes instalments and loan.

### O66 Add capitalized income

- Steps: makes the transaction and its balance; with interest recalculation or an earlier date rebuilds and replays with it, otherwise applies it alone.

### O67 Add a buy down fee

- Steps: saves the transaction and its balance. The schedule is not changed.

### O68 Add an interest pause

- Steps: adds the term change; rebuilds (O2 or O1); replays.

### O69 Approve a rescheduling

- Steps: makes the request's term changes active; rebuilds the schedule by number; works accruals; recalculates all charges (O11); replays; writes new instalments and the loan.

### O70 Write off a loan

- Steps: not before the last transaction; makes a write-off; with interest recalculation or an earlier date rebuilds and replays, otherwise applies it alone. Every instalment's rest becomes written off.

### O71 Undo a write-off

- Steps: reverses the write-off; rebuilds; replays; saves.

### O72 Close a loan

- Steps: writes off a small rest where there is one, applied alone; sets the status.

### O73 Foreclose a loan

- Steps: works out the payoff at the date; takes out the instalments due on or after it and puts one in their place, due on that date; makes the closing payment and applies it; writes transactions and loan; the loan is closed as foreclosed.

### O74 Charge off a loan

- Steps: not before the last transaction; reverses later accruals; makes a charge-off; with interest recalculation rebuilds (O2) and replays, otherwise applies it alone; saves.

### O75 Undo a charge-off

- Steps: only if it is the last transaction made by a person; reverses it and writes that; rebuilds (O2 or O1); replays; saves.

### O76 Terminate a contract

- Steps: progressive loans only. Makes the transaction; with interest recalculation rebuilds and replays with it, otherwise applies it alone; writes the loan.

### O77 Daily processing of a loan

- Started by: a schedule, a catch-up run, a request naming loans, or a change request to a loan that is behind.
- Steps:
  1. Places the lock (H11). On-demand runs take over a lock that holds an error and stop at one that does not.
  2. For each business day due, reads the loan, rebuilds an outdated interest schedule (O12) and runs the configured steps: overdue penalties (O57), interest recalculation (O78), accruals (O79), accrual activity (O80), delinquency tag, arrears, notices for due and overdue instalments, amortization of capitalized income and buy down fees, change of loan owner.
  3. Writes the loan, notes the day as closed and takes the lock off, together.
- Ends: a failing loan is left as before the run with the error on its lock. Others in the same group are done one by one.

### O78 Recalculate interest to today

- Started by: daily processing, a scheduled job and calendar changes.
- Steps: on a progressive loan refreshes interest on the instalments (O10) and writes them. No replay. Three tries on a clash with another writer.

### O79 Add accruals

- Started by: daily processing, scheduled jobs, a person, and many operations above after a replay.
- Steps: finds instalments by number; raises their accrued amounts; saves an accrual transaction with links to charges. Where the charge data carries a share, makes a further share record holding the accrued portion and adds it to the collections of both charge and instalment.

### O80 Post accrual activity for a due instalment

- Steps: finds instalments due on the day; makes or replaces the activity transaction. Schedule amounts stay.

### O81 Recalculate a loan from its terms on request

- Started by: a person with the recalculation command.
- Steps: skips O12 and the catch-up of daily processing. Refuses a loan that daily processing holds without an error, and one that is not active, overpaid or closed. Rebuilds (O2 or O1), replays, works accruals, writes instalments and loan, sets status and tag.

### O82 Change a meeting calendar

- Steps: for group and jointly liable loans linked to it. Refuses if charged off. With interest recalculation refreshes; otherwise rewrites the dates of the instalments.

### O83 Apply holidays

- Started by: a scheduled job.
- Steps: for every loan of an office with a new holiday, moves due dates in place, or all later ones, and joins the from dates. Shares, charges and amounts stay. Writes all the loans together.

### O84 Add variations to the planned schedule

- Steps: takes the changes given, works out the schedule with them in place, and saves. No replay. Whether a disbursed loan is refused I read only as far as the shared helper and did not follow it further.

### O85 Create an application

- Started by: a person, a program or an imported file.
- Steps: makes the loan with its charges and first schedule.

### O86 Approve an application

- Steps: sets approved amounts and dates and may rebuild the schedule for them. Not open to a disbursed loan.

### O87 Start the transfer of a client's loans to another office

- Steps: adds a marker transaction, sets the status to transfer in progress and writes. Schedule and charges stay. While in that status the loan is not active.

### O88 Transfer money into or out of a loan

- Started by: a person, a program or a standing instruction.
- Steps: into a loan, O34 or O54; out of an overpaid loan, a refund.

### O89 Change the loan officer

- Changes only that detail and its history. No instalment, charge or share changes.

### O90 Mark non-performing loans

- Started by: a scheduled job.
- Steps: writes the flag directly to the loans, in one statement for clearing and one for setting. The loan's version number is not raised.

### O91 Show a loan as it stood on a day

- Steps: takes later transactions and charges off in memory, rebuilds and replays if any were taken, and returns the result. Always ends without keeping changes.

### O92 Work out an interest refund

- Steps: rebuilds and replays in memory without the refunded part to find the interest saved. Keeps only the amount.

### O93 Read a loan, its schedule, charges or shares

- Reads only. The shares of a charge are listed by joining to instalments in order of number.

### O94 Internal test commands

- Where the test profile is on: rebuild and replay a loan, or store its interest schedule.

### O95 Run several requests as one batch

- With an enclosing transaction, all requests share one transaction and one failure undoes all; the whole batch is tried again on a clash with another writer. Without it, each request stands alone.

### O96 Upgrade the database at start-up

- Steps: runs schema and data changes before the application serves requests. I found none that rewrites shares of re-aged loans.

### O97 Undo a refund in the older form

- Started by: the same request as O13 for a transaction of the plain refund kind.
- Steps: as O13 up to step 5. The schedule is not rebuilt and nothing is replayed for this kind. Then as O13 from step 9.

### O98 Undo an accrual

- Started by: the same request as O13 for an accrual, accrual adjustment or accrual activity, and O58.
- Steps: as O13 up to step 5. The schedule is not rebuilt and nothing is replayed for this kind. Then as O13 from step 9, where existing accruals are worked again.

### O99 Adjust capitalized income

- Steps: refuses more than is left; lowers the balance and makes the adjustment; with interest recalculation or an earlier date rebuilds and replays with it, otherwise applies it alone.

### O100 Adjust a buy down fee

- Steps: saves the adjustment and lowers its balance. The schedule is not changed.

### O101 Change an interest pause

- Steps: changes the dates of the term change; rebuilds (O2 or O1); replays.

### O102 Remove an interest pause

- Steps: takes the term change off; rebuilds (O2 or O1); replays.

### O103 Ask for a rescheduling

- Steps: saves the request and its inactive term changes. The schedule stays.

### O104 Reject a rescheduling

- Steps: changes the state of the request only.

### O105 Close a loan as rescheduled

- Steps: changes the status only.

### O106 Mark a loan as fraud

- Steps: changes a flag only.

### O107 Undo a contract termination

- Steps: reverses it and writes that; rebuilds; replays.

### O108 Withdraw a disbursed loan

- Steps: progressive loans only. As O76 with its own kind.

### O109 Undo the withdrawal of a disbursed loan

- Steps: as O107.

### O110 Disburse a group's linked loans

- O59 for each child loan, in turn.

### O111 Change the date or amount of one tranche

- Steps: refuses on a charged-off loan; changes the tranche; rebuilds and replays; writes instalments and loan.

### O112 Delete the variations of the planned schedule

- Steps: takes off all term changes; rebuilds from the terms (O1); works accruals; saves. No replay, and no check of the loan's status in this step itself.

### O113 Change an application

- Steps: before approval; replaces terms and charges, makes charges left out inactive, rebuilds the schedule and saves.

### O114 Undo an approval

- Steps: sets the status back and may rebuild the schedule. Not open to a disbursed loan.

### O115 Reject an application

- Changes the status only.

### O116 Withdraw an application

- Changes the status only.

### O117 Delete an application

- Steps: before approval; removes the loan with all it holds.

### O118 Accept the transfer of a client's loans

- Steps: adds a marker transaction, changes office and officer, sets the status again and writes. Schedule and charges stay.

### O119 Reject the transfer of a client's loans

- Changes the status to transfer on hold.

### O120 Withdraw the transfer of a client's loans

- Steps: adds a marker transaction and sets the status again. Schedule and charges stay.

### O121 Undo account transfers

- Started by: undoing disbursements.
- Steps: marks the loan transaction reversed and writes it at once, with neither rebuild nor replay; undoes the savings side; marks the transfer reversed. Refuses a loan transaction dated before a charge-off or before a dependent charge refund.

### O122 Change delinquency settings or tags

- Changes only its own records. No instalment, charge or share changes.

### O123 Change the approved amount

- Changes the approved amount and its history. No instalment, charge or share changes.

### O124 Sell a loan to another owner or buy it back

- Changes ownership records only.

### O125 Update arrears

- Started by: a scheduled job and daily processing.
- Writes the arrears figures to their own records, worked out from the instalments as stored.

## Identification

### I1 The transaction to undo (O13 to O27, O97, O98)

- By its generated id together with the loan's id. None or one. None is refused.

### I2 The loan (all)

- By generated id, or by external id turned into it. None or one.

### I3 The instalment to overwrite in a rebuild (O1, O2, O69)

- By number, among those the loan holds in memory. None, one or several. Takes the first in the loan's order; with none, adds a new one.

### I4 Instalments to take out in a rebuild (O1, O2, O69)

- By number not in the new schedule. Any number of them; takes all. A second one with a number that is in the schedule stays.

### I5 A charge's share for an instalment (O5, O6, O7, O8, O52, O54)

- By instalment number, among the shares in the charge's own collection. The number is the one the share's instalment holds in memory at that moment, also where that instalment is no longer in the loan. None, one or several. Takes the first met; the collection has no fixed order.

### I6 The charges of an instalment (O5, O6, O7, O8)

- By: a share for its number, on an instalment fee or on a re-aged instalment; or a due date after its from date and up to its due date, the first including its from date. None, one or several. Takes all, each once per instalment. The same charge can be found for more than one instalment.

### I7 The instalment that takes a charge on a due date (O4)

- By due date within the period, periods being joined end to end. One, or an additional one is made for it.

### I8 The additional instalment to move out (O4)

- By being last in the list and flagged additional. None or one.

### I9 The instalment for a closed period in a re-aging (O6)

- By from date and due date both equal. None, one or several. Takes the first; none is an error.

### I10 The instalment to merge a new one into (O7)

- By number, down payments left out. None, one or several. Takes the first; none means the new one is added.

### I11 The charge a payment settles (O5)

- By earliest due among the unpaid charges found by I6. One at a time until the amount is used.

### I12 The re-age agreement (O6 to O8)

- By its re-age transaction. One.

### I13 The re-aging to undo (O30)

- By being a re-age, not reversed, with the latest date. None, one or several with the same date; takes one of them. None is refused.

### I14 The stored interest schedule (O9, O10, O12)

- By loan. None or one. None is an error in O9, a new record in a store, and no refresh in a refresh.

### I15 The instalment for an accrual or link (O79, O21)

- By number. The first found.

### I16 The instalment for a charge waiver put back (O53)

- By the due date in its period, the from date never included. None, one or several. Takes the first.

### I17 Overdue penalties and their instalments (O57, O58)

- Penalties by loan and from date, several, takes all that are overdue and active. Instalments by number.

### I18 The earlier request (all commands)

- By action, entity and idempotency key. None or one. Without a key from the caller a new one is made, so a repeat matches none.

### I19 The daily processing lock (O77, requests)

- By loan. None or one.

## Together

### T1 Two change requests on the same loan

- Names: O13 to O28, O30 to O32, O34 to O76, O79 on request, O82, O84 to O89, O97 to O124, each with any other and with a second run of itself.
- Both can be in progress at once. No lock is taken on the loan. Each reads the loan as committed when it began and works in memory.
- They meet when they write the loan's row. The first to commit wins. The later one finds the version number changed, or the database reports a clash, and fails with nothing kept. It is then run again from the start, up to three times in all with growing waits, reading the loan as the first left it. After that the caller gets the error.
- A second undo of the same repayment, run again after the first, finds a transaction that is already reversed and is refused at step 4 of O13.
- If a request does not change the loan's own row, only the version of the transactions it changes stands between them (R3).

### T2 A repeated request with the same idempotency key

- Names: every command with a second run of itself.
- Not both. The first saves its request record before it starts, and the database allows one record per action, entity and key. The later one is refused while the first is under processing; it tries again as in R4, and gets the first one's answer once that is done.

### T3 A change request and daily processing of the same loan

- Names: O13 to O76, O79, O84 to O89, O97 to O124 with O77 and the steps in it (O57, O78, O79, O80).
- A request that arrives while the lock is held is refused. One that began before the lock was placed goes on, and both can then be in progress; T1 applies when they write. If daily processing loses, the loan is left as it was, the error goes on the lock and it can be taken over later.
- Users with the bypass permission and batch requests that refer to a loan by an earlier answer are not checked against the lock.

### T4 Recalculation from the terms with others

- Names: O81 with T1's requests, with O77 and with itself.
- As T1. It checks the lock itself.

### T5 Two daily processing runs on the same loan

- Names: O77 with itself.
- Kept apart by the lock, one per loan. The later one stops, or, where the lock holds an error, takes it over.

### T6 Scheduled jobs outside daily processing with change requests

- Names: O54, O57, O78, O79, O83, O88 as jobs, O90, O125, with T1's requests, O77, O81, and each other.
- Both can be in progress. They do not look at the daily processing lock. Where they write the loan's row through its version number, T1's clash applies, without the command's repeat; O78 repeats three times. The direct write of O90 does not raise the version.
- The same job does not run twice at once: the job's own record is locked and marked as running, across servers. If that marking itself keeps failing after its repeats, the job goes on without it.

### T7 Rebuilding an outdated interest schedule with others

- Names: O12 with every changing operation and with itself.
- Both can be in progress. The rebuild before a request is committed before that request begins. The stored interest schedule has its own version number, so a later writer of the same record fails; on a first record the one-per-loan limit stops the second.

### T8 Reads and previews with others

- Names: O29, O33, O91, O92, O93 with every operation and with themselves.
- Both can be in progress. They see what was committed when they began and keep no changes.

### T9 The parts of an operation

- Names: O1 to O11 with anything.
- They run only inside another operation, one after the other, and share its answer above. Inside one undo, each step sees what the step before left in memory.

### T10 Requests inside one batch

- Names: O95 with all commands.
- Requests that depend on each other run in order. With an enclosing transaction the lock and version checks stand at the end for all together. Two batches on the same loan meet as in T1.

### T11 Database upgrade with others

- Names: O96 with everything.
- Not at once on one server: serving starts afterwards. Another server still running an older version during an upgrade is not kept away by anything I found in the code.

### T12 Internal test commands with others

- Names: O94 with every operation and with itself.
- As T1, without the command's repeat.

## Relied on

### R1 One database transaction per command

- Source: Spring's declarative transactions, applied in `fineract-core/src/main/java/org/apache/fineract/commands/service/CommandSourceService.java` and on the loan services; storage engines of PostgreSQL, MySQL and MariaDB. The databases' own documentation is not in the project.
- Configurations: PostgreSQL (default), MySQL, MariaDB. All-or-nothing commit is the same in each.
- Promise: all writes of a command are kept together or not at all. Applied to all steps of O13 to O76, O81, O84 to O89 and O97 to O124.
- Not covered: O12 before a request and the request record are committed apart. Events and outside notices follow their own path. The loan in memory is not put back by a rollback; a new run reads it again.

### R2 Isolation between transactions

- Source: `spring.datasource.hikari.transactionIsolation` in `fineract-provider/src/main/resources/application.properties`.
- Configurations: repeatable read by default and can be changed by an environment setting. A comment in `SchedulerWritePlatformServiceJpaRepositoryImpl.java` says PostgreSQL ends the later transaction with a serialization failure at this level. I found nothing in the project on what MySQL and MariaDB do in that case.
- Promise: repeated reads in one transaction see the same data. Applied to all reads of O13 and the others.
- Not covered: two transactions that read the same loan and write different rows of it.

### R3 Version numbers on loan, transaction and stored interest schedule

- Source: `@Version` in `fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/Loan.java`, `LoanTransaction.java`, and `fineract-progressive-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/ProgressiveLoanModel.java`; the persistence standard and EclipseLink 5.0.2 (version in `build.gradle`).
- Configurations: the same on every database.
- Promise: a write to such a row fails if the row was changed since it was read. Applied to the writing steps of O13 to O89 and O97 to O124.
- Not covered: instalments, charges, shares and links have no version number, and I found nothing that raises the loan's when only those change. The direct writes of O90 and of the last closed day in clearing failed locks go around it.

### R4 Repeating a command after a clash

- Source: `fineract.retry.instances.executeCommand` in `fineract-provider/src/main/resources/application.properties`; `RetryConfigurationAssembler.java`; Resilience4j.
- Configurations: three tries, one second, doubling, for clashes with other writers and requests under processing. All can be changed by environment settings.
- Promise: the whole command is run again from its first read. Applied to every command, and to a batch with an enclosing transaction as a whole.
- Not covered: other errors; jobs and daily processing, which have their own rules.

### R5 Writing the shares held by an instalment and by a charge

- Source: the mappings in `fineract-loan/src/main/java/org/apache/fineract/portfolio/loanaccount/domain/LoanRepaymentScheduleInstallment.java`, `LoanCharge.java`, `LoanInstallmentCharge.java` and `Loan.java`; the persistence standard and EclipseLink 5.0.2. Their documentation is not in the project.
- Configurations: the same on every database. Classes are prepared at build time (`static-weaving.gradle`, `STATIC_WEAVING.md`); the shared cache is off (`JPAConfig.java`).
- Promise, as the mappings state it: both the instalment and the charge pass saving and deletion on to the shares in their collections, and a share taken out of either collection is deleted. The share's own two references decide what is stored.
- Applied to: O1 step 2 and 3, O3 step 3, O6 and O7 where shares are added, and the write in O13 step 10 and in each write of a new transaction in O3.
- Not covered: the standard leaves keeping the two collections in step to the program. I found no source in the project for what is written for a share, or for an instalment, that was taken out on the instalment's side while a charge's own collection still holds the share. A comment at the save in `LoanAdjustmentServiceImpl.java` says that EclipseLink "in some situations" saves newly created associations such as new instalments inconsistently.

### R6 Links the database insists on

- Source: `fineract-provider/src/main/resources/db/changelog/tenant/parts/0001_initial_schema.xml`, change sets 96, 715 and 719.
- Configurations: the same on every database; checked at each statement, not at the end.
- Promise: a share must name a charge and an instalment that exist, and neither can be deleted while a share names it. Applied to every write.
- Not covered: there is no limit of one share per charge and instalment and none of one instalment per number and loan.

### R7 One stored interest schedule per loan

- Source: `fineract-progressive-loan/src/main/resources/db/changelog/tenant/module/progressiveloan/parts/5001_create_progressive_loan_model.xml`.
- Promise: a second record for a loan is refused. Applied to O10 and O12. The same on every database.
- Not covered: whether the text agrees with the instalments.

### R8 Generated ids

- Source: `AbstractPersistableCustom.java`; auto-increment columns in the change sets.
- Promise: each saved record gets a new id. Applied to all new instalments, shares and transactions.
- Not covered: before it is written a record has no id. Records without ids are told apart only by being different objects in memory, as no equality is defined.

### R9 The daily processing lock

- Source: `COBApiFilter.java`, `LoanCOBFilterHelperImpl.java`, `AbstractLockingService.java`, `InlineCommonLockableCOBExecutorService.java`, `AbstractCOBItemWriter.java`.
- Configurations: works where daily processing is enabled for the tenant. The filters act on requests for loans.
- Promise: a change request to a loan under daily processing is refused, and one to a loan that is behind first brings it up to date. Applied before O13 to O76, O84 to O89 and O97 to O124.
- Not covered: requests already running when the lock is placed; users with the bypass permission; batch requests naming a loan through an earlier answer; the recalculation command, which checks for itself; scheduled jobs outside daily processing; requests that reach a loan by another address, such as transfers or collection sheets.

### R10 Request records and idempotency keys

- Source: `SynchronousCommandProcessingService.java` and `CommandSourceService.java` in `fineract-core`.
- Promise: a key is worked on once. Applied to every command.
- Not covered: the same undo sent twice without a key or with different keys (T1 then applies); jobs.

### R11 Business date

- Source: the tenant's business date, or the tenant's clock and time zone where business dates are off; `DateUtils.java`, `ThreadLocalContextUtil.java`.
- Promise: one day for the whole of an operation. Applied to the re-age date in O28, to the target day of interest in O3 and to today's checks.
- Not covered: a replay uses the stored date of the re-age transaction but works interest out to the business date of the day it runs.

### R12 The loan's terms as the base of every rebuild

- Source: the code of O1 and O3; no document in the project states it as a promise beyond comments.
- Promise: the terms, disbursements and term changes give the regular schedule again, with numbers from one. Applied to O13 step 6 and all other rebuilds.
- Not covered: dates moved in place by O82 and O83 are not themselves transactions; whether the terms give them again I could not follow for every calendar and holiday setting.

### R13 Order of transactions and charges

- Source: the ordering described in O3, `ChangeOperation.java`; the stored submitted dates and creation times.
- Promise: the same records give the same order. Applied to every replay.
- Not covered: two records of one day with the same submitted date and creation time.

### R14 One writer of the database

- Source: none found.
- Relied on in: all entries. The code takes the tables to be written only through the application. Direct changes to the database, and reports or tools with write access, go around every check above.
