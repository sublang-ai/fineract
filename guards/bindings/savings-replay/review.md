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
