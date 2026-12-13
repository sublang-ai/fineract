# Savings interest posting

## interest-4

The boundary is the returned transaction list of
`SavingsAccountInterestPostingServiceImpl.postInterest`, the DTO posting engine
used by the scheduler. One driver process owns one account per sequence.
It reads a line, finishes the call, then writes the observation before the
module sends another line. This establishes serialization in the test alone.
March starts on activation. No earlier transactions, taxes, pivot, transfers
or other writers participate.

- **manual** calls this engine with the exclusive March 25 boundary and
  March 25 upper limit. The second generated period is still in the future.
  This exercises creation of the manual marker in the DTO engine. The REST
  command's separate entity implementation and the JDBC reader's rehydration
  of the marker are outside the check.
- **monthly** supplies no new manual date and runs through March 31 on the
  same ordinary account, or starts a fresh one. `getManualPostingDates`
  reads the live rows. `calculateInterestUsing` normalizes period-end dates.
  `SavingsInterestCalculationUtil.determineInterestPostingPeriods` cuts the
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
separate evidence. In particular, losing a manual flag in the batch reader
before this engine starts would bypass this observation.
