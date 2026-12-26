# Reviewing the guards against accounts of the code

Each of the ten guards now has an account: a description of the behavior around its rule, written from the code by one reader. A lead then compared the account with the guard. The lead wrote down in the binding's `review.md` what is outstanding, the gaps in the evidence and the questions for a person. The method is Spex DR-275.

Nine of the ten reviews changed nothing a guard checks. The tenth, of interest, was done earlier on the same day. It did revise its guard, from interest-3 to interest-4. Its open points are in [its own report](interest-findings.md), and no history from it was run for this record.

For every history in which a review said the code appears to break its rule, one worker tried to show it by running the real code in a scratch folder. A second, separate worker then tried to knock each result down. The second worker's verdicts are final for this record.

| | Count |
| --- | ---: |
| Guards reviewed | 10 |
| Guards with claims run and challenged | 9 |
| Claims run and challenged | 34 |
| Stand: the real program does this and the rule as written forbids it | 11 |
| Stand under a reading: it does this, and whether the rule forbids it depends on how the rule is read | 13 |
| Weaker than claimed | 9 |
| Do not stand | 1 |

The first worker also listed four histories that could not be built or did not show the outcome. They make no claim and are not counted.

GPT-6.3 Astra at Medium effort did the reading, comparing, running and challenging, with these exceptions. Claude Opus did the first runs for command-retries-2 and transfer-undo-2. The commit that added the interest account credits Claude Opus 5.6.

## The ten guards

An entry is one numbered heading of the account: something the program holds, an operation, a way of finding a record, a way things meet in time, or something relied on.

| Guard | Rule it checks | Entries | Main thing left outstanding | Stand | Under a reading | Weaker | Do not stand |
| --- | --- | ---: | --- | ---: | ---: | ---: | ---: |
| [command-retries-2](../../guards/bindings/command-retries/review.md) | A repeated command does not run its handler or commit its write again | [75](../../guards/bindings/command-retries/account.md) | Attempts that overlap each other or the cleanup of old receipts, and retries after a second failure | 0 | 1 | 1 | 1 |
| [daily-close-2](../../guards/bindings/daily-close/review.md) | When a scheduled close reports success, every healthy loan assigned to it is done, dated and unlocked | [107](../../guards/bindings/daily-close/account.md) | Loans already locked by another process, other mixes of failing loans, and restarts | 0 | 1 | 0 | 0 |
| [interest-4](../../guards/bindings/interest/review.md) | Each due period keeps exactly one live interest posting per component | [141](../../guards/bindings/interest/account.md) | Postings by hand and at close of business where credit and overdraft interest are posted apart, and other settings and products | No claim run | | | |
| [loan-dates-2](../../guards/bindings/recalculation/review.md) | A partial rebuild keeps the borrower's contractual dates after advance payments | [102](../../guards/bindings/recalculation/account.md) | Several advances, date changes already in the kept rows, month ends, and which rebuilds the rule covers | 0 | 0 | 4 | 0 |
| [loan-repayment-links-3](../../guards/bindings/repayment-links/review.md) | A repayment's links agree with its receipt and with what each installment was paid | [81](../../guards/bindings/repayment-links/account.md) | Refunds, charges and other payments in the same history, and several payments surviving an undo | 0 | 1 | 0 | 0 |
| [maker-checker-2](../../guards/bindings/maker-checker-approval/review.md) | A change that needs approval takes effect only when an allowed release lets it | [597](../../guards/bindings/maker-checker-approval/account.md) | Changes that do not follow the one submission the guard drives, and which change and moment an approval covers | 1 | 2 | 0 | 0 |
| [savings-journal-4](../../guards/bindings/savings-journal/review.md) | A payout or interest update books one complete set of journal rows per movement | [81](../../guards/bindings/savings-journal/account.md) | Corrections booked together with their replacements, missing account mappings, and failed or overlapping updates | 0 | 0 | 3 | 0 |
| [savings-journal-routing-3](../../guards/bindings/savings-journal-routing/review.md) | Each part of a savings movement goes to its prescribed account | [101](../../guards/bindings/savings-journal-routing/account.md) | Overdraft interest that was accrued partly or not at all, and where the transfer mark on a movement comes from | 7 | 3 | 0 | 0 |
| [savings-replay-2](../../guards/bindings/savings-replay/review.md) | Rows and totals agree with the same history after a replay | [108](../../guards/bindings/savings-replay/account.md) | Automatic fees and which list they reach, undone holds, and accounts loaded twice | 1 | 3 | 1 | 0 |
| [transfer-undo-2](../../guards/bindings/transfer-undo/review.md) | Undoing one transfer reverses its two movements only and keeps all links | [84](../../guards/bindings/transfer-undo/account.md) | Recalculation during the undo that replaces another transfer's movement or an interest posting | 2 | 2 | 0 | 0 |

## Results that stand

The order is this record's reading of the circumstances in the verdicts, most likely first. No verdict gives a frequency. None of these verdicts names two things happening at nearly the same moment, and none names deliberate construction. One names an unusual setup, and it says so below.

**How to repeat them.** Run the commands from the repository root with JDK 25, Python 3 and curl on `PATH`. Each script works in a temporary folder and removes it. The scripts for savings-journal-routing-3 and transfer-undo-2 fetch checksum-pinned jars from Maven Central, unless `ROUTING_JARS` or `TRANSFER_JARS` names a folder laid out as a Maven repository. The runs recorded here used such a folder; the fetching itself was not tried. The scripts read the production sources of this checkout. The two savings scripts take some statements by line number, so a later change to those files can break them. The saved output is `run.out` beside each script, for all of its histories in one run.

**What ran.** Every run used the production methods or statements unmodified, with no inserted pause. Stand-ins took the place of storage and other collaborators.

### Overdraft interest on an accrual product

Results 1 to 6 concern a savings product with accrual accounting that charges overdraft interest. Each example charges 7. The rule is [savings-journal-routing-2](../../specs/packages/savings-journal-routing.md#savings-journal-routing-2). The scripts supply the interest amounts and dates and skip the eligibility checks. The second worker read the production callers and found that they do not require accrual to be finished before posting.

1. **Scheduled charge with nothing accrued.** The job credits interest receivable with 7, although no receivable exists. No income is recorded.
   - How a person gets there: interest posting runs before the accrual job.
   - Words broken: "Overdraft interest charge recognized for the first time" must "Credit income from interest".
   - Repeat: `sh docs/guard-selection/account-reviews/savings-journal-routing-3/run.sh s0`

2. **Scheduled charge with part accrued.** With 3 accrued, the job credits interest receivable with 7. The outstanding receivable is 3.
   - How a person gets there: posting runs while periodic accrual is behind.
   - Words broken: "the part settling an outstanding receivable credits that receivable. If only part was accrued, the two credits together must equal the charge."
   - Repeat: `sh docs/guard-selection/account-reviews/savings-journal-routing-3/run.sh s3`

3. **Scheduled charge after an earlier one used up the receivable.** A first charge settles the accrued 7. A second, separate charge again credits interest receivable with 7. This does not show one period posted twice.
   - How a person gets there: one period is settled, then another is posted before its accrual.
   - Words broken: as in result 1.
   - Repeat: `sh docs/guard-selection/account-reviews/savings-journal-routing-3/run.sh used`

4. **Direct charge with all of it accrued.** The accrual already credited income with 7. Posting directly credits income with 7 again and leaves the receivable of 7 in place.
   - How a person gets there: someone posts interest manually after periodic accrual.
   - Words broken: "An overdraft interest charge credits income only to the extent that the interest has not already been recognized."
   - Repeat: `sh docs/guard-selection/account-reviews/savings-journal-routing-3/run.sh d7`

5. **Direct charge with part accrued.** With 3 accrued, posting directly credits income with 7. The rule asks for 4 to income and 3 to the receivable.
   - How a person gets there: someone posts manually after accrual covered only part of the period.
   - Words broken: as in result 4, and "the part settling an outstanding receivable credits that receivable."
   - Repeat: `sh docs/guard-selection/account-reviews/savings-journal-routing-3/run.sh d3`

6. **Scheduled charge after the accrual was undone.** The accrual of 7 is reversed, so nothing is outstanding. The job still credits interest receivable with 7.
   - How a person gets there: someone undoes an accrual, and posting runs before it is accrued again.
   - Words broken: as in result 1.
   - Repeat: `sh docs/guard-selection/account-reviews/savings-journal-routing-3/run.sh reverse`

### Movements replaced by a later recalculation

7. **Undoing one transfer replaces another transfer's withdrawal.** The first of two transfers is undone. The recalculation also reverses the second transfer's withdrawal, 417, and creates a new one, 421, for the same amount. The second transfer now points to 421.
   - How a person gets there: a paying account that bears interest and allows overdraft holds 100, sends two transfers of 60, and the first is undone.
   - Words broken, in [transfer-undo-1](../../specs/packages/transfer-undo.md#transfer-undo-1): "reverse exactly those two savings movements, and preserve both executions’ links to their instructions and movements".
   - Repeat: `sh docs/guard-selection/account-reviews/transfer-undo-2/run.sh overdraft-source first`

8. **Undoing one transfer replaces another transfer's deposit.** The same happens on the receiving side. The recalculation reverses the second transfer's deposit, 421, and links that transfer to a new deposit, 423.
   - How a person gets there: a receiving account that bears interest is overdrawn by 100, receives two transfers of 60, and the first is undone.
   - Words broken: as in result 7.
   - Repeat: `sh docs/guard-selection/account-reviews/transfer-undo-2/run.sh overdraft-destination first`

   In results 7 and 8 the script makes both transfers on one day, which the job refuses for one and the same standing instruction. Separate transfers can fall on one day, and the second worker got the same results with transfers on consecutive days. The first worker compiled with the Eclipse compiler. The kept script uses `javac` and gives the same output.

9. **A backdated transfer changes how an ordinary withdrawal is booked.** An ordinary withdrawal of 7 is replaced because an earlier-dated incoming transfer of 3 changes its overdrawn part from 5 to 2. The replacement is booked as if it were a transfer, crediting the liability transfer account with 7.
   - How a person gets there: on an interest-bearing account, someone backdates an incoming transfer to before a withdrawal that overdrew the account.
   - Words broken, in [savings-journal-routing-2](../../specs/packages/savings-journal-routing.md#savings-journal-routing-2): "Any other withdrawal" must "Credit savings reference".
   - Repeat: `sh docs/guard-selection/account-reviews/savings-journal-routing-3/run.sh mixed`
   - The script starts the replay at a balance of 2, while the program ordinarily starts at zero. The second worker repeated it with an earlier deposit of 2 and got the same result.

### A fee missing from the balance

10. **A paid withdrawal fee is not subtracted.** A withdrawal of 30 carries a fee of 5. The fee is marked paid, but the row and the account balance show 80 instead of 75.
    - How a person gets there: **unusual setup**. Replay from a saved balance (pivot processing) must be enabled and the allowance of free withdrawals used up.
    - Words broken, in [savings-replay-1](../../specs/packages/savings-replay.md#savings-replay-1): "subtracting withdrawals and fees through each row".
    - Repeat: `sh docs/guard-selection/account-reviews/savings-replay-2/run.sh`
    - The script sets the saved balance date and the used-up allowance itself. The second worker also got 80 instead of 75 starting from zero, with a deposit of 120 and withdrawals of 10 and 30.

### Held back

11. **maker-checker-2.** A typed command took effect without the approval that [maker-checker-1](../../specs/packages/maker-checker.md#maker-checker-1) requires. It was run in memory only, with production code unmodified and no inserted pause. Its steps and script are held back until the project decides how to report it, so it has no command here and no place in the order above.

## Results that depend on a reading of the rule

| Guard | What happens | Question for a person |
| --- | --- | --- |
| command-retries-2 | A retry starts, cleanup deletes the old receipt, and the retry then runs the command again. This needs **two things at nearly the same moment** | Is protection fixed when the attempt starts, or does it end once cleanup commits, even for an attempt already under way? |
| daily-close-2 | A healthy loan still locked after an earlier failed inline close is skipped, and both parts of the scheduled close report success | Is a loan "eligible" while another process holds its lock? |
| loan-repayment-links-3 | After a refund of 1 and the undo of one early payment, the installment shows 0 principal paid, but the surviving repayment's link says 1 | Do refund links count, and are they subtracted? If they are, everything agrees |
| maker-checker-2 | A user's change to their own first name takes effect without waiting, with approval enabled for user updates | Does the rule cover changes to one's own details? A comment in the code says it does not |
| maker-checker-2 | A user's change to their own password takes effect without waiting, with approval enabled for password changes | Does the rule cover one's own password? |
| savings-journal-routing-3 | A withdrawal that repays a loan from savings is booked through the liability transfer account | Is "an account transfer moves money between two savings accounts" the full definition, or do transfers to a loan count too? |
| savings-journal-routing-3 | A refund of an overpaid loan into savings is booked through the liability transfer account | The same question, for money coming from a loan |
| savings-journal-routing-3 | A withdrawal that pays a client charge is booked through the liability transfer account | The same question, where no savings account receives the money |
| savings-replay-2 | After a hold of 10 is undone, 90 of 100 is still all that is available | Does undoing a hold end its reservation? |
| savings-replay-2 | After a hold of 10 is reversed with a reversal record, 90 of 100 is still all that is available | Does a reversal record end the reservation too? |
| savings-replay-2 | Releasing a deposit as if it were a hold, then recalculating, shows 190 available instead of 90. This takes **deliberate construction**: someone supplies a deposit's ID to the release command | Does the rule cover a release that the program accepts but that names no hold? |
| transfer-undo-2 | Undoing the first transfer after monthly interest was posted also reverses and replaces the interest postings on both accounts | Is an interest posting a "savings movement" in "exactly those two savings movements"? |
| transfer-undo-2 | Undoing the second transfer does the same | The same question |

## Weaker than claimed or not standing

| Guard | Claim | Verdict | Reason |
| --- | --- | --- | --- |
| command-retries-2 | A client creation and a client update share one receipt, so a repeat of the update runs again | Weaker | It takes **deliberate construction**. No production caller was found that reuses one request's attributes this way, and the simulated update has no client ID |
| loan-dates-2 | Two advances remove the February and March installments | Weaker | The script supplies the interest-bearing advance rows that decide the outcome |
| loan-dates-2 | A kept move to February 4 makes the next rebuild fail | Weaker | The payment history it needs is unproven, and the rule must be read as requiring the rebuild to succeed |
| loan-dates-2 | A quote in January loses the February date change | Weaker | The script supplies the cutoff and payment results, and the rule must be read as covering a projection that is not installed |
| loan-dates-2 | Moving January 31 once shifts March 31 to April 1 | Weaker | The script builds the earlier schedule without showing that the program would create it |
| savings-journal-4 | Interest is stored without journal rows when the savings control account is not mapped | Weaker | **Unusual setup**: product data must be incomplete, as after a faulty migration. Product validation requires the account |
| savings-journal-4 | The same when the interest expense account is not mapped | Weaker | **Unusual setup**, for the same reason |
| savings-journal-4 | Interest is booked under another transaction's ID | Weaker | It takes **deliberate construction**, or an extraordinarily unlikely collision of random references. The stand-in database makes the duplicate |
| savings-replay-2 | Loading one deposit twice counts it twice | Weaker | It takes **deliberate construction**. The script itself loads the same account object twice |
| command-retries-2 | A client creation and a group creation share one receipt, so a repeat of the group creation runs again | Does not stand | Group creation uses another dispatcher, which the package excludes. The real handler registry would reject the command the script accepts |

## Limits

- The workers who ran the histories were handed the claims, so they did not form them independently.
- Each verdict is one worker's judgment. The verdicts were spot-checked.
- Every run was in memory. It compiled the production classes involved, or methods and statements taken from them, with stand-ins for storage and other collaborators. None shows what the running application does with a real database.
- No comparison was made with a review done without an account. This record does not show how many of these results a plain review would also have found.
