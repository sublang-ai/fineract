# Savings replay binding

## savings-replay-2

Each `replay` is a complete independent domain replay and summary refresh.
Every view starts with a new account, including the views recorded in a single test process.
The module waits for that process to exit before returning its integer output.
No account is shared between invocations.

### Inputs and execution

Before replay, the module supplies all five parameters from the event.
The account has zero interest, no overdraft and no other restrictions.
The `pivot` flag selects the post-pivot transaction list and opening 10 or the full list and opening zero.
The Java fixture calls the deposit factory twice for 60 and, according to `extra`, 40 or 45.
It calls the withdrawal factory for 30.
With `corrected`, a charge of 15 is marked reversed using `reverse()` and accompanied by `reversal(old)`.
The subsequent live charge is five times `fee` with one non-penalty paid-by link, whether original or replacement.
The hold factory and the account's `holdAmount` supply a hold of 10.
The input list is reversed deliberately so that failure to sort can affect a prefix.

The Java build uses the JDK parser to copy complete methods from Spex's local file copies, including constructors, factories, transaction classification, sorting, replay and summary writers.
It includes the transaction enums, comparator, totals records and summary calculator.
It supplies Lombok display accessors and typed stand-ins for entity storage, dates, amount operations and external classes.
The monetary collaborator uses exact single-currency BigDecimal addition and subtraction, treating omitted totals as zero.
The charge collaborator identifies a non-penalty fee.
The date helper uses a fixed business day and natural date order.
Interest-driven insertion paths fail explicitly if called.
The build reads project inputs by relative path inside the copy, compiles with annotation processing disabled and uses only that directory as classpath.
The module runs the resulting Replay class in that copy.

### Reading the effect

The `view` input selects a single amount after both operations finish.
Each history is exercised for every view, with the five original live row references kept in date order independently of the comparator.
Before reading any balance, the driver checks that the account still contains exactly those five live rows by identity.
This fixture has no interest or other reason for replay to replace them.

| View | Observed source | Error it could reveal |
| --- | --- | --- |
| 1–5 | `SavingsAccount.recalculateDailyBalances` sorts the selected list, clears reversed and reversal rows, applies credits and debits, and calls `setRunningBalance`. The module reads the selected row through `getRunningBalance()`. | A stale withdrawal balance, a fee classified as neutral or a hold treated as spending |
| 6 | `SavingsAccountTransactionSummaryWrapper.calculateSummaryTotals` or `calculatePivotSummaryTotals` sums categories independently. The fixture reads `SavingsAccountSummary.getAccountBalance()` after `updateSavingsAccountSummary` or `updateSummaryWithPivotConfig`. | Missing charges, a lost credit, a discarded pivot or inclusion of the reversed fee |
| 7 | `SavingsAccount.getWithdrawableBalanceWithoutMinimumBalance` reads the refreshed summary and the two hold amounts. | Deducting the same restriction twice |

The translations' Effect branches represent those three observations.
After has no history to retain.
For savings-replay-1, When is completion of replay and refresh, While covers the stated account and transaction restrictions imposed by every fixture, and Shall compares the selected amount with the signed effective prefix, closing total or closing total less the hold.
No expected amount is computed in the module.

### Same-day order and saved balances

The driver's 127 records cover all 112 steps with distinct live dates, unsaved rows and a fresh summary.
`SavingsReplayTest` adds `correctedRowsFromZero` and `correctedRowsFromPivot`.

`savings-replay-1` requires date order and leaves same-day ties open.
For these saved rows, `SavingsAccount.transactions` uses `@OrderBy("dateOf, createdDate, id")` and `SavingsAccountTransactionRepository.findTransactionsAfterPivotDate` specifies the same order.
Those two loading paths establish the input history independently of the replay comparator.
Deposit 13 (60) was created first. Deposit 11 (45) and withdrawal 12 (30) share a creation time, so the lower ID comes first.
`SavingsReplayProbe` keeps those row references in that order for views 1–3 and passes the rows to replay in reverse order.

The fee changes from 15 to 10 while the hold row and summary still carry the prior closing balance.
TLC matched all 14 observations. The hold row and summary both showed 65 from zero and 75 from the pivot, leaving 55 and 65 available.

Three faults escaped every driver sequence. TLC rejected each in both tests.
Only the stale hold establishes a violation independent of the ordering convention.
The other two distinguish the supplied history under Fineract's persisted order.
We do not count them as violations of an explicit same-day tie-break in the rule.
`ignore-creation` changed the first credit's running balance, `ignore-id` changed the second's, and `stale-hold` left 60 or 70 on the hold despite a corrected summary.

`SavingsAccountWithdrawalFeeOrderTest` explains why running balances must agree with reload order for a withdrawal and its percentage fee (FINERACT-1957).
`SavingsAccountTransactionSummaryWrapperTest` uses mocked charges to check totals.
The backdated reversal in `ClientSavingsIntegrationTest` checks a server balance with interest.
None observes all seven amounts for this correction.

### Limits

This exercises the entity fields immediately after domain methods return, before any database round trip.
It checks two posted credits together, without concurrent writers, transaction isolation, optimistic locking or retries.
It supplies the correction history and checks its treatment during replay.
It does not exercise selection or creation of a replacement by a service, interest-driven copying of paid-by links, pivot discovery, overdraft, rounding, missing creation times, withdrawals under minimum-balance rules or other hold types.
`SavingsAccountInterestCalculationServiceImpl.calculateInterestUsing` calls these replay and summary methods even at zero interest.
The scheduled job's `SavingsAccountWritePlatformServiceJpaRepositoryImpl.postInterest(SavingsAccountData, …)` skips its separate replay when both rates are zero.
The fixture drives the calculator and domain methods directly, so service orchestration, DTO projections, API responses, ORM mappings and persistence failures remain outside this observation.

### Translation coverage

Three independent drafts agreed on all 112 steps in TLC, including both permitted cases and all four forbidden cases.
TLAPM 3d9a552 rejected the recursive operators in draft c with `Expr.Anon: Recursive` before proof checking.
That draft was retained separately in full.
Drafts a and b remain in use with the original event and cases.

### Account of savings replay

This revision adds [the account](account.md) and this comparison. It changes nothing the guard checks.
The six cases use two histories. Each view still starts over, so even the correct summary and wrong withdrawal in the hidden running error case come from separate calls.

#### Outstanding

- Choosing the account, full list or pivot window, extending it, finding no preceding-day row and retaining a prior opening can change the starting balance and every row and total.
- Loading the same account twice can append rows again. Neither counting each movement once nor refreshing an unchanged history twice is checked on a reused account.
- Backdating, extra debits or credits, earlier holds, tied dates, missing creation times and saved alongside unsaved rows can change which balance belongs on each row.
- Automatic withdrawal, overdraft and annual charges, free allowances, payment links and repeated collections can change which fees reach each list. Their deduction from rows and book is unchecked.
- Prior totals and incremental pivot updates can survive refresh. No view reads the individual fee categories.
- Missing or multiple matches, undo, group reversal and repeated adjustments can change which originals, reversals, fees and replacements are present. Exclusion and counting a replacement once are checked only for the supplied fee correction.
- Multiple holds, liens, releases, undo, external reservations and guarantees can separate the dated history from the stored restriction. Neutral book balances through later movements and the remaining deduction from availability are unchecked.
- Zero and negative balances, overdraft limits, forced debits, currency precision and rounding can change which movements complete, their running and closing amounts and what can be withdrawn.
- Competing credits can leave a current account beside older rows. Neither every surviving credit in the prefixes and summary nor the effect of a version conflict and retry is checked.
- Request repeats, grouped failures, separate child writes, flush, rollback and reload can change whether replay completes and whether all rows and totals still agree on the same account.

#### Gaps in the evidence

The driver chooses the opening and list and calls both calculations itself. It substitutes storage, dates, money and charge classification. The probe supplies IDs and times and seeds stale balances only on the hold and summary.
The fixture's reversal has no paid-by link. Removing only the reversal-record check from the fee sum would still exclude it for lack of a link. The `reversed-fee` fault removes the reversed-original check instead.
Only the helper without a minimum is read. Spending, transfer and display readings, production service calls and a single persisted account across views have no observation here.
No real database shows the lock, snapshot or retry outcomes here. The six cases do not cover the outstanding histories above. They also do not specify the other combinations of opening, second credit, fee and correction that the driver varies, or the probe's tie order and stale starting fields.

#### Questions for the person (as read, no run has shown it)

- O13, O15, O17, O5 and O8. Once the free count is exhausted, the withdrawal goes to the pivot list but the fee goes to full history. Can replay and refresh then miss the fee row and show 80 instead of 75 after opening at 10, adding 100, withdrawing 30 and paying 5? See `SavingsAccount.java:1057-1071,1195-1205,2953-2965`, `SavingsAccountDomainServiceJpa.java:131-145` and `SavingsAccountInterestCalculationServiceImpl.java:59-79`.
- O24, O26, O28 and O65. Undo and reversal mark the hold reversed without reducing the stored reservation. After depositing 100 and holding 10, could replay leave 100 on book but only 90 available? What remains outstanding after either operation or after reversing a release?
- O25 checks the release link and active status without requiring an unreversed hold (`SavingsAccountTransactionDataValidator.java:326-349`). Which sources may be released? Could subtracting the source amount then leave the wrong reservation for the next replay?
- O44 calls deposit for each child. If a child repeats, does the provider return the same account and already loaded rows? Could O3's append then count a credit twice in both rows and summary? See `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:277-288,320-345,371-373` and `SavingsAccount.java:451-457`.
- Does date order require creation time and then ID on ties? What order applies when either is missing?
- If the exact preceding day has no live row, is there a saved pivot? Should replay start at zero, carry an earlier balance or use another opening?
- Must each category reconcile as well as book and availability? O9 can increase both a specific fee total and general fees for one debit, and O8 leaves those totals in place.
- Which withdrawal fees, annual fees, linked payments and penalties count as paid fees? How should a payment without a usable link be treated if its kind debits the row but neither linked total includes it?
- Does availability include overdraft capacity and deduct guarantee funds as well as savings holds? Which reading governs when display and spending differ?
- Does completion mean entity refresh, successful return, commit or the balance visible on reload? What if a refresh rolls back or a later read sees older rows?

#### In the model

The entry numbers refer to [account.md](account.md). Where only part is present, the rest is outstanding unless listed under Open. Outstanding work has not been waived.

- H1. One ordinary account with no interest, minimum, overdraft or other restriction. Eligibility, account selection and version changes are outstanding.
- H2, H4, R5. `pivot` supplies the list and opening, zero or 10. View 6 reads refreshed book. Discovery, retained state, caller settings and shared rows are outstanding.
- H3, I2, R4. Views 1–5 distinguish the two credits, withdrawal, fee and final hold in that order. The model fixes positions. The comparator puts missing times last and compares IDs only when both exist. The probe exercises one saved order without modeling how dates and IDs choose it.
- H5, I4. `fee` selects 5 or 10 for one linked general charge. `corrected` supplies the reversed 15, its unlinked reversal and the live replacement. Charge selection, affordability, other links and allowance state are outstanding.
- H6, O65. One hold of 10 leaves book unchanged and reduces view 7 once. Independent changes to either reservation, the floor and other readings are outstanding.
- O4–O5, O7–O8. `replay` computes the five prefixes and book separately for the selected list. Neither translation retains state after a view. Other row combinations and prior category totals are outstanding. No case replays before and after correction, reverses a credit or debit independently, or sees a reversal alone inside the window.
- R3. Whole units only. `balance` ranges from −30 to 160 and the fixture calls `intValueExact()`. Currency conversion, fractions and rounding to multiples are outstanding.

#### Still to model by path

Each path below shares at most the indicated part of `replay`. The work before and after it can change the outcome. None of these paths is established by supplying the resulting rows.

- H7, O1, I7, T7. Before any movement, a recovered or new request key, a dated instruction claim or a repeated request can admit, skip or repeat work. Rollback can undo a claim. A saved command alone supplies no movement.
- O2–O3, I1, T2. Both loads feed O4 or O5. Account keys, missing results, access, ordinary reads and pivot account and row locks precede selection. Only the extended window looks up the exact preceding day. An empty lookup leaves the transient opening alone (`SavingsAccountAssembler.java:354-390`).
- O9. Updating a pivot row before O8 can affect the next debit or charge and leave fee totals behind after book is replaced (`SavingsAccountSummary.java:118-128,148-179`).
- O10–O11. Explicit calculation and internal posting reach O4/O7 or O5/O8. Internal posting calculates before returning for empty periods. The zero-rate posting command skips calculation (`SavingsAccountPostInterestServiceImpl.java:53-59`, `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:703-704`).
- O12–O14. Deposit, withdrawal and forced withdrawal share the dated credit or debit. Keep admission, date, mode, earlier posting period, debit before fee and the force limit that can let the debit stand.
- O15, O17. Withdrawal and overdraft fees share payment with other charges. Payment type, free count, amount, link, kind and destination list decide what O4/O5 and O7/O8 see.
- O16, O19. Both retest spending against dated movements and guarantee changes. The withdrawal test also checks the final savings reservation. Only refusal or survival matters here.
- O18, O20–O23. On-demand and scheduled payments reach O17. The earlier affordable row, charge identity, business or due date, instalment amount and next iteration decide which payments stand. O20 starts a separate transaction. Close-of-business loops can stop after earlier payments.
- O24–O25. Hold and release each copy book without replay. Keep the source read before locking, lien, release link and separate reservation change. Full-mode release appends the row before a later O13 in the same batch. Pivot release saves the working list separately. No case releases one of two holds and checks the remaining deduction.
- O26–O29, I3. Undo reverses in place. O27 filters reference matches by account or tries the next ID. O29 takes the whole reference group, possibly across accounts. O28/O29 prepare reversals with the original links outside replay and can save them afterwards (`SavingsAccountDomainServiceJpa.java:339-375`). What reload returns is unobserved.
- O30–O31, O33. Adjustment reads the target before loading, undoes it and associated fees, refreshes and inserts a new credit or debit with applicable fees. Inactivation repeatedly selects the highest qualifying payment for undo. Later recurring activity can stop either undo path.
- O32. A waiver row is outside the listed kinds. Loading through the charge can still precede other work. Direct pivot loading skips O3's account lookup and lock (`SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1507-1516`, `SavingsAccountAssembler.java:344-356`).
- O34–O36, O74–O75. Application and charge changes fold into initial settings only for a fresh account. Later changes to eligibility, charge terms or version can affect the next payment.
- O37–O39. Activation reaches O12 and O17 with an opening deposit and activation charges. Closure can reach O13 without a fee. Inactivity prices charges from book before full replay and refresh.
- O40, O64. Dormancy and transfer rejection save status without replay. Later admission or a version conflict can depend on that save.
- O41. Nonpositive book reaches full replay without an added row. Positive book adds an escheat kind outside the rule (`SavingsAccount.java:3253-3265`).
- O43, O77. Imports submit deposits or withdrawals by row. Collection sheets save payment details and load by type before full deposit. Caught failures and any enclosing rollback decide which siblings survive.
- O44–O45, O76. Group deposit, closure and activation reach O12, O38 and O37 respectively. Keep child order, repeated loads, parent changes and where failure stops the group.
- O46–O49, O78. Savings transfers pair O13 and O12 after ordered locks, sometimes reusing supplied accounts. Loan transfers reach one savings leg without that pair lock. Refunds check overpayment before credit. Guarantor recovery rereads the loan and scales the debit before O47.
- O50–O52. Transfer undo selects savings legs for O26. Client funding reaches O13 or O26 after a separate caller lock. Undo resolves the funding account both before and after locking.
- O53–O56, I5. External requests match routing and receipt by kind. Reserve and cancel change holds. Debit can release before O13, credit goes to O12. Missing, repeated or already released matches change the result. Guarantee links select separate held funds.
- O57–O60. Assignment, approval, release and reversal change other held funds read by O65. Approval temporarily refreshes through the approval date before testing funds and restoring full totals.
- O71, T1, T5, R1. A full read and replay can overlap another writer. Cascading an account save, flushing a child and committing are separate. The parent's version check need not cover a direct child write. Retain conflicts, rollback and the rows visible afterwards.
- T6. Separate jobs, joined work and caught failures can leave different payments committed. O73's job runs per account. Its save can still affect O71.
- O79, T3–T4, R2. Standing instructions reach O46–O48 after earlier reads. For two credits to one destination the following order matters all the way through O12 and refresh.

#### Two credits to one account

Workers split by source, so different payers can share a destination. A worker can read a page of due instructions before locking even for a full transfer. For a partial transfer it can also read the source first (`StandingInstructionPartitioner.java:35-44`, `StandingInstructionItemReader.java:69-85`, `StandingInstructionItemWriter.java:69-80,96-102`).
In the [FINERACT-3196 history](../../../docs/guard-selection/boundary/rubrics/rubric-h3196.txt), start at 5. Suppose 4 is due but only 2 is available with no fee. Between that worker's first read and lock, another worker credits 3 and commits, raising book to 8 and advancing the version.
With the repeatable-read behavior described in `SavingsAccountRepositoryWrapper.java:72-102`, the lock can return the current account and version while an ordinary read still misses the 3.
Historically, using that older list gave 5 + 2 = 7 and the current version let the save pass. Both credits stood unreversed with no other change, so the closing amount was 10.
Today the ordered lock is followed by an ordinary version read and disagreement throws. A failed chunk can roll back, replay individually and skip a failure (`ExecuteStandingInstructionsWorkerConfig.java:43-46,78-86`). Only surviving credits count.
The guard does not exercise repeatable read on MySQL or on MariaDB without snapshot isolation, the PostgreSQL conflict path or the read-committed default. `StandingInstructionMixedOutcomeTest.java:67-135` uses separate destinations.

#### Left out

- O6. The backwards pass writes end dates, days and cumulative amounts. None feeds the zero-interest row, book or availability calculation (`SavingsAccountTransaction.java:680-689`). Failure before completion remains with T1.
- O42. Deletion requires a pending application and cannot delete an active movement history through this path (`SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java:387-403`).
- O61–O63. Initiating, withdrawing and accepting an office transfer each append a transfer-status kind before calculation, outside the listed history (`SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:1252-1261,1282-1291,1319-1331`).
- O66–O70, I6. At zero rates scheduled posting skips calculation. Stored rows have IDs and this history has no newly reversed interest, so the batch filter has no work (`SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:776-806`, `SavingsSchedularInterestPoster.java:246-255,339-346`).
- O72. With both rates off replay updates the overdraft portion in place (`SavingsAccount.java:744-749,781-818`). Interest-driven replacement and its transfer repair do not arise.
- O73. Accrual does not run this replay and only appends a nonzero accrual, a different kind (`SavingsAccrualWritePlatformServiceImpl.java:185-215`). The account save remains under O71 and T6.
- O80–O81. The quote and message consume O65 without reserving funds or fixing a later debit. Commit checks funds again (`InteropServiceImpl.java:330-353,423-436`, `SmsCampaignDomainServiceImpl.java:356-371`).
- O82 and the dividend lookup in I7. Dividend payout has its own kind even though deposit totals include it (`SavingsAccountDomainServiceJpa.java:266-274`, `SavingsAccountTransactionSummaryWrapper.java:121-129`).

#### Open

- H5, I4, R4. The first payment link decides classification. No producer of conflicting classifications on one valid payment was established. Whether the summary counts that payment consistently with its row is unchecked.
- R1–R2, R5. Provider flush order, deployed storage guarantees and writers outside the traced paths are unconfirmed. Completeness of the history and agreement after persistence remain unchecked where they depend on those facts.

The Reader's source ranges for H5 and I6 end one line beyond the files. Read `SavingsAccountChargePaidBy.java:34-95` and `SavingsAccountTransactionDataComparator.java:25-43`.

#### Histories and faults from the selection studies

[Candidate B](../../../docs/guard-selection/README.md) spends 30 and pays 5 out of 100. The first case splits the credit into 60 and 40 and adds a hold. It checks each prefix and 65 at close. `omit-fees` leaves 70 and `stale-withdrawal` changes a prefix despite the right summary.
The supplied replacement, `reversed-fee` and `double-hold` cover one correction and one final reservation. The [revalidation study](../../../docs/guard-selection/revalidation.md) records the probe-only detections of `ignore-creation`, `ignore-id` and `stale-hold` described above.
The [longer backdated and undo histories](../../../docs/guard-selection/implementations.md) and [reversed deposits](../../../docs/guard-selection/evidence.md) remain outstanding, as do the competing credits above.

From the [defect histories](../../../docs/guard-selection/history/cases.md) and [replay assessment](../../../docs/guard-selection/replay.md) these differences remain.

- FINERACT-753 lost the paid link on a replacement after reversing 500 against a charge of 300. O72 is outside this calculation. A missing link and a closing −300 are untested.
- FINERACT-1645 missed fee kinds on scheduled posting. The interest route is excluded. The corresponding entity fees before interest remain outstanding.
- FINERACT-1652 had two withdrawals of 500 ending at −1,000. Interest and withholding are outside the history. Repeated negative withdrawals and reconciliation with prior totals are outstanding.
- FINERACT-1938 saved a release of 10 before two withdrawals of 80 in one batch. O25 now appends in full mode. No case checks the later replay on that account.
- FINERACT-1931/2011 and FINERACT-2851. The guard never inserts a backdated deposit after release or holds 50 against 100 before spending 30 for book 70 and available 20. See `SavingsAccountRecalculateBalanceTest.java:76-164` for release, earlier holds and multiple holds.
- FINERACT-1957. The ordering probe does not create a withdrawal and its automatic fee together as `SavingsAccountWithdrawalFeeOrderTest.java:84-109` does.
- FINERACT-2952. Matching the right fee for undo is separate from replay. Whether replay counts the surviving fee when its ID precedes the withdrawal is unchecked.
