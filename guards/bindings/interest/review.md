# Savings interest posting

## interest-4

The boundary is the returned transaction list of
`SavingsAccountInterestPostingServiceImpl.postInterest`, the DTO posting engine
used by the scheduler. The module starts a fresh driver process per sequence.
It reads a line, finishes the call, then writes the observation before the
module sends another line. This establishes serialization in the test alone.
March starts on activation. No earlier transactions, taxes, pivot, transfers
or other writers participate.

- **manual** calls this engine with the exclusive March 25 boundary and
  March 25 upper limit. The second generated period is still in the future.
  This exercises creation of the manual marker in the DTO engine. The REST
  command's separate entity implementation is outside the check.
- **monthly** supplies no new manual date and runs through March 31 on the
  same ordinary account, or starts a fresh one. Like every job event it first
  reloads the account through the batch reader (see below).
  `getManualPostingDates` reads the reloaded rows.
  `calculateInterestUsing` normalizes period-end dates.
  `SavingsHelper.determineInterestPostingPeriods` cuts the
  monthly intervals. Missing the marker can add a full month over an earlier
  credit. The extra rerun in the case checks the actual ledger again.
- **net** supplies the signed March earnings at the beginning of each job
  through `negative`. The single period has its overdraft flag unset even
  when its earnings are negative. The untyped search in
  `findInterestPostingTransactionFor` can find either kind. A switch in sign
  exercises reversal and replacement, including reuse of the posting date.
- **split** selects the receivable mapping. Positive activity followed by
  negative activity feeds the two balance filters and
  `appendPostingPeriodIfAny`. The fixture supplies each period's earnings
  through `earns` and `owes` at job entry. Each split period must receive
  one activity row. The sign of that row's running balance selects earnings
  independently of the component flag set by production code. The typed search in
  `findInterestPostingTransactionForInterest` distinguishes the rows.
  `hasInterestToPost` suppresses zero even during correction. A date-only
  match can erase the first component. A zero entry can add a second credit.

The first call fixes the product. Later calls reuse the actual transaction
list, including reversals. For the ordinary account a prior manual boundary
determines future coverage. For the other products the current earnings
determine the outstanding components after reconciliation. No previous
signed amount is needed to prescribe the final ledger. Different histories
that reach the same abstract state can exercise different code. The cases
therefore also drive repeat and correction histories explicitly.

## Returning to a previous amount

The driver matched 74 records across all 31 steps. None made a lookup
after reversing a debit. `InterestCorrectionTest` runs the copied engine
four times per account. `InterestProbe` supplies each job's earnings flags,
passes the returned DTO to the next job unchanged except for those flags,
and records `observe` at each return. Both sequences were whole and TLC
matched all eight records. Each new fault escaped every driver sequence.

| Test | Clean signed totals in order | First forbidden observation |
| --- | --- | --- |
| `restoreNetDebit` | −5, 7, −5, −5 | `stale-net` finds the reversed debit on run three and leaves only the credit of 7 |
| `restoreSplitAfterZero` | 2, 0, 2, 2 | `stale-split` matches the old overdraft by type on run three. Only the credit of 7 returns |

`SavingsAccountOverdraftInterestSplitTest` checks earnings before posting.
`SavingsInterestPostingJobIntegrationTest` counts persisted postings after
unchanged reruns on a server. Neither supplies these corrections and
the after-call interval and amount observations, so the focused tests
run against classes built in the copy. They share the driver's DTO and
money substitutes and cannot detect a defect in the persistence round trip.

## What is measured

The rule applies at every successful return. Interest-1 determines the
intervals and interest-2 determines the components. Interest-3 requires their
live multiplicities, dates and signed value. `observe` counts the returned
rows by interval and transaction kind, omitting reversed entries and input
activity. Amounts retain the source interval as test metadata across
negation and insertion. Fineract does not store these interval tags.
A date inconsistent with the interval or an unexpected interval contributes
to `other`. A full month over a paid prefix, missing tail, duplicate debit,
lost credit or obsolete row changes a count. `balance` sums all live signed
interest, including unclassified rows. `amountChanged` compares each signed amount on a live row with
the signed earnings supplied at period creation, carried as separate test
metadata through arithmetic and sign conversion. It exposes offsetting
changes to the two components even with unchanged counts and net balance.
An obsolete row retaining its original value can pass this comparison in
isolation, so the counts and balance remain essential. The offsetting
fault raises both magnitudes by one, posting 8 and 6 in place of 7 and 5. This checks
the balance contribution, excluding the principal and persisted summary.

## Copy and collaborators

The JDK 25 compiler parses the two declared sources in the Spex copy.
`Build.java` inserts complete method text by source position into
`Fixture.java.in`, compiles with the copy as classpath and fails if a method
is missing. The Java child loads only those classes and the JDK.
Neither the compiler nor the driver loads a checkout build.

The fixture supplies whole-unit money and calendar comparisons, fixed
settings, ordered activity balances, and external earnings for each
interval. Its posting date follows the period-end branch of
`PostingPeriod`. Its transaction factories preserve date, kind, amount and
manual flag as in `SavingsAccountTransactionData`. Reversal sets the flag,
amount comparison uses magnitude, and `SavingsAccountData.updateTransactions`
appends. No reversal transaction is supplied. The helper returns no transfers,
withholding is off, and summary and running balance callbacks do nothing.
The fixture sets earnings independently of rates and activity, including
when recalculation changes sign. Rate calculation, compounding, business-day
scheduling, database writes, stale-version handling and concurrency require
separate evidence.

## The batch reader

Before each `monthly`, `net` and `split` call, as the scheduler job does, the
fixture reloads the account the way `SavingAccountMapperForInterestPosting`
rebuilds it: every stored row, reversed ones included, ordered by date and
then insertion, passes through the reader's factory
`SavingsAccountTransactionData.create` (the overload taking
`cumulativeBalance`) and the `createData` overloads it delegates to, copied
from the source. The manual argument is the mapper's own expression for it,
copied from the call in the mapper, evaluated on a row whose only column is
`tr.is_manual` under the query's alias, holding the marker the row was stored
with. The copied factory ends in a constructor substitute that keeps type,
date, amount, reversal and the manual marker. `Build.java` fails if the
mapper has no single such call or no single `tr.is_manual` alias. The SQL
filter, paging, other columns, charges and the persistence of a posting's
marker by the job's writer are assumed, not checked.
The driver always calls the engine with `isSavingsInterestPostingAtCurrentPeriodEnd`
set, so only period-end dating runs; Fineract's default configuration, where
manual postings are dated the day after their period, is not exercised.

## The receivable mapping

The fixture supplies the GL account as the job's row mapper reads it: 0 for a
product without the mapping, an id for `split`. The service decides from it
through `SavingsAccountData.hasInterestReceivableMapping`, copied from the
source, which joins `files` and `code`. `Build.java` copies that method and
`newPostingTransaction` where the source has them, so that the tree without
the FINERACT-2855 fix, which reads the GL account with `MathUtil.isZero`,
still builds as a kept fault.

The driver never supplies a null GL account. `InterestCorrectionTest` does:
`repeatNetDebitWithNullGlAccount` runs the job twice with negative earnings
on an overdraft product whose GL account is null, and one debit of 5 must
remain. The fault `null-gl-account-mapped` reads null as a mapping, as
`!MathUtil.isZero(null)` did before the fix. It escapes every driver
sequence and leaves two debits in that test. The reader itself never
gives null, so the test supplies a value the job's query does not.
