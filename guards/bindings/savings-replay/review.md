# Savings replay binding

## savings-replay-2

Each `replay` is a complete independent domain replay and summary refresh.
The Java process starts with a new account, so no state survives into the next observation.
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

### Limits

This exercises the entity fields immediately after domain methods return, before any database round trip.
It checks two posted credits together, without concurrent writers, transaction isolation, optimistic locking or retries.
It supplies the correction history and checks its treatment during replay.
It does not exercise selection or creation of a replacement by a service, interest-driven copying of paid-by links, pivot discovery, overdraft, rounding, same-day live ordering, withdrawals under minimum-balance rules, other hold types, or the alternate scheduled interest writer.
The fixture drives the calculator and domain methods directly, so service orchestration, DTO projections, API responses, ORM mappings and persistence failures remain outside this observation.

### Translation coverage

Three independent drafts agreed on all 112 steps in TLC, including both permitted cases and all four forbidden cases.
TLAPM 3d9a552 rejected the recursive operators in draft c with `Expr.Anon: Recursive` before proof checking.
That draft was retained separately in full.
The guard uses drafts a and b with the same declaration, cases and faults.
