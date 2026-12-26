# Savings interest posting

## interest-4

This part follows [the account](account.md). References such as `O7` are its entries.
"As read" marks what the code says when read and no run has shown.

Files named below: `Scheduled` is `SavingsAccountInterestPostingServiceImpl.java`, `ByAccount` is `SavingsAccountPostInterestServiceImpl.java`, `Calculator` is `SavingsAccountInterestCalculator.java`, `Poster` is `SavingsSchedularInterestPoster.java`, `Reader` is `SavingsAccountInterestPostingReadServiceImpl.java`, `Mapper` is `SavingAccountMapperForInterestPosting.java`, `Commands` is `SavingsAccountWritePlatformServiceJpaRepositoryImpl.java`.

### Scope of this revision

The guard keeps its ten approved cases and the model behind them. It takes one thing more: the scheduled job's read and its store as separate steps, with a posting by hand between them.
Everything else the account shows that could change the rule's outcome is outstanding: named below, not modeled and not decided.
The coordinating agent of this work (Claude) chose on December 25, 2026 which difference to add first, on the cost shown for adding all of them at once: about 19,000 states in one guard, counted on a sketch, and hours of server runs.
Nobody has chosen to leave an outstanding difference unchecked. "Outstanding" below is no answer to any question about the rule, and this guard has work outstanding.

### Events

| Event | Who performs it | What the check runs |
| --- | --- | --- |
| `manual` | A person who posts as of March 25 | `Scheduled.postInterest` with that cutoff. In the product this request goes through `ByAccount`, which is not run for this event |
| `monthly`, `net`, `split` | The scheduled job on March 31, taken whole | `Scheduled.postInterest` on the rows of the call before |
| `jobRead` | The scheduled job on April 1 | `Reader.retrieveAllSavingsDataForInterestPosting` with its SQL and `Mapper`, over a database |
| `postByHand` | A person who posts as of April 1, in a request of its own | `ByAccount.postInterest`, `SavingsAccountInterestCalculationServiceImpl.calculateInterestUsing`, `Calculator.calculatePostingPeriods` and the methods of `SavingsAccount` they call. The save is the driver's own |
| `jobStore` | The same job | `Poster.postInterest` with its batches and SQL, which first has `Scheduled` work out the account as read. It runs in the isolation and propagation its own annotation declares |

`negative`, `earns` and `owes` are the test's choice of what the periods earn. They are set at the start of each call.

### Place of every entry

| Entry | Place |
| --- | --- |
| H1 | In the model: live interest postings of March with the days paid, kind and amount. The manual mark is kept as "March 1-24 was posted apart". Other marks and texts decide no step here |
| H2 | In the model: the version, as "something was stored since the job read", and overdraft allowed (`net`, `split`). Money that changes in March: outstanding |
| H3 | Relied on: the job stores it, and its next read compares it with the day before. April 1 is after every date used, so no read leaves the account out. A run left out for this date: outstanding |
| H4 | In the model: worked out at each run |
| H5, I6, I16 | Left out: tax is added and reversed beside a posting and never read when a posting is looked for |
| H6, O68 | In the model: `split` has the receivable mapping, `net` does not. Its change between runs, and I12: outstanding |
| H7 | Left out: journals are written after the postings and read by none of these steps. The savings-journal guards cover them |
| H8, O67, R14 | One setting only: period-end dating on, full history. Next-day dating, its change, short history and relaxing days: outstanding |
| H9, O69, R11 | Two days: March 31 and April 1. Other days, a posting for March 25 made later, and a date set back: outstanding |
| H10, O71, R6, T5 | Left out: the claim decides whether a job starts. Two jobs at work together: not exercised, below |
| H11, O10, O11, T8, R10 | Outstanding: close of business |
| H12, O70, R9 | Left out: a repeated key runs nothing. A request run again after a conflict starts from a fresh read |
| H13, O31, O32, O34 | Left out: a charge record is no transaction |
| H14, O73 to O81, I17, T13 | Outstanding: fixed and recurring deposits |
| H15 | Left out: it reaches the account only through O20, O22 or O28 |
| O1, O3 | `manual` and `postByHand` |
| O2, O4 | Outstanding: posting by hand without a chosen day |
| O5 | `jobRead` |
| O6, O9 | `jobStore`, and `monthly`, `net` and `split` for the calculation alone |
| O7, O8 | In the model inside `postByHand`. After a correction of money: outstanding |
| O12 | Folded: between runs it leaves postings as they are. During the job it is one of the other saves, below |
| O20 to O23, O27, O30, O33, O35 to O42, O58 to O62, O65, O66 | Outstanding: money entered, undone or changed for a past day. `net` and `split` change what a period earns on the job's side alone |
| O24, O25, O26, I11 | Outstanding: a posting undone |
| O28, O29, O63, O64, T17 | Other saves of the account during the job: not exercised, below |
| O43 to O49 | Left out: no posting exists before activation |
| O50, O51, I14 | Outstanding with the emptied account. A closed account gets no later run |
| O52 to O56 | Left out: they add no interest posting, and the job does not select an account that is not active |
| O57, T16 | Left out: accruals are neither interest postings nor money that earns |
| O72, R7 | A job started again is another `jobRead`. The second try inside one job: outstanding |
| O82, O83 | Left out: no interest posting is touched, and O83 exists in the test profile alone |
| I1, I3, I10, I13, I15 | Left out: each finds one record by its number or finds none and refuses |
| I2, I4, I5, R16 | In the model with full history: all transactions, by date and order of making |
| I7 | Outstanding: short history alone uses it |
| I8, I9 | In the model: the version read at `jobRead` against the stored one at `jobStore` |
| T1, T2, T7, T9, T10, T11, T12, T15 | Left out: each is a request that is refused by R1 or waits by R3, so it has the effect of running afterwards |
| T3 | In the model: `jobRead`, `postByHand`, `jobStore`. The other order of the overlap: not exercised, below |
| T4 | Left out: a job's workers never hold the same account |
| T6, R8 | Outstanding: the job's second try |
| T14 | Outstanding: a setting changed between two runs |
| R1 | Relied on: JPA refuses a save when the version moved and raises it on a change. The driver does the same by hand. Not shown |
| R2 | Relied on: 0 rows for a refused change. Shown on H2 on every check, and once on MariaDB, below |
| R3 | Relied on only for one request waiting for another |
| R4 | Relied on: a unit of work is kept whole or not at all. What the job's page read is shown while others write: outstanding |
| R5 | In the model: nothing refuses a second posting for one date |
| R12 | Left out: relied on for distinct references |
| R13 | In the model: a posting by hand can come at any time |
| R15 | Left out: nothing outside the program is in the rule's reach |

### Paths folded into another

| Folded | What is kept, or what shows that nothing is lost |
| --- | --- |
| `manual` into the scheduled calculation | Something is lost: the way used by hand is not run for March 25. `postByHand` runs it for April 1 |
| The read and save of a posting by hand into one event | Another save in between makes the request fail by R1. The job's store in between is not exercised, below |
| The job's many accounts into one | Each account is worked out and refused by itself. A page of four accounts, two of them refused, was run by hand, below |

### Outstanding

Each row leaves the named part of the rule unchecked. What the code does there, as read, and the questions on what the rule means are in the report this work gave the owner.

| Difference left out | Part of the rule left unchecked |
| --- | --- |
| Posting by hand and close of business on a split account | Exactly one posting for each component after such a run |
| Posting by hand without a chosen day, close of business, postings made by a correction | Everything the rule asks after such a run, on every product |
| The mapping added or removed between runs | No obsolete component after the next run |
| An overdraft that is undone on a split account | No charge without an overdraft |
| An account with nothing on it at both ends of the month | One posting for a period that earned interest |
| The job's second try after a failure at the end of its unit of work | The period is posted when the job ends successfully |
| A manual posting undone | The whole month is posted once afterwards |
| Operations that load recent transactions alone, relaxing days | Each day paid once, after every kind of run |
| Interest dated on the next day, and the change of that setting | Dated at period end, and one posting after the change |
| Posting as of an earlier day than today | The periods due through that cutoff and no others |
| An account the job leaves out | Whether the rule asks anything of that run |
| A net interest of zero on an unsplit account | Whether a posting is asked for |
| Fixed and recurring deposits, maturity, early closure | Everything the rule asks on those accounts |
| A change stored while the job reads its page | One credit when the read holds a new version with old transactions |
| A business date set back | One posting for each period after such a run |
| Reversing all transactions with one reference | No posting lost beside the one reversed |
| Several receivable mappings on one product | One charge where the read holds a transaction twice |
| Order after a posting is replaced for its overdraft part | Which of two postings on one date a posting by hand finds |
| Settings served from a cache | One posting where a run uses a value already changed |

### The job's read and store apart

`Overlap.java.in` holds the April events. `Build.java` puts the project's own methods into it whole. They run on Spring JDBC over an H2 database in memory. The digests of the libraries are in `libraries.sha256`.
The first April event writes the rows the March events left into the tables. From then on the tables are the ledger.
After each of `postByHand` and `jobStore` the driver reads the live interest rows of the account back, on a new connection after the transaction has ended. It counts them as the March events are counted.
The days a stored row pays and what its period earned are not in the tables. The driver keeps them by the row's `ref_no` when the row is made. A row with an unknown reference counts as `other`.

What each step would show:

| Step of the model | In the code | A wrong decision it exposes |
| --- | --- | --- |
| The job sees the manual mark | `Mapper`, `getManualPostingDates` | The whole month beside March 1-24: fault `mark-not-read` |
| Posting by hand finds what is there | `ByAccount`, `findInterestPostingTransactionFor` | A second credit: fault `blind-by-hand` |
| The job's change is refused after a posting by hand | `Poster`, the version in the update of the account | A second full credit: fault `unversioned-store` |
| The refused account gets no rows | `Poster`, the test for 0 changed rows | A second full credit: fault `unnoticed-conflict` |

`unversioned-store` changes two places, the condition and its value. The statement does not run with one of them, so no history shows either alone.

What stands in for the project here:

- The tables are written by hand with the columns the SQL names. The project's own schema, its keys and its types are not used.
- The save of a posting by hand. The product uses JPA, which writes a changed account only at the version read. The driver issues that condition itself.
- `Commands.postInterest` for the job, which calls `Scheduled` up to today and notes which rows existed before. It is written again in the driver.
- What a period earns, rounding, tax, journals, running balances and totals.
- The retry around the job's store, and the project's transaction manager. The isolation level is taken from the method's annotation. H2 may give a stronger one.

### Run once on MariaDB

On December 25, 2026 the same driver was run by hand against MariaDB 11.4.14 in Docker with MariaDB Connector/J 3.5.2 and the connection properties the project delivers, `rewriteBatchedStatements=true` among them.
The project names Connector/J 3.5.10 and a `mariadb:12.2` image. Those were not run.

- A change of one account at an old version: the driver reports 0 rows.
- A batch of four accounts, two at an old version: 0, 1, 0, 1. The job added its posting to the other two alone.
- The histories `jobRead, postByHand, jobStore`, the same after an earlier job, the same after `manual`, `manual, jobRead, jobStore` and `postByHand, jobRead, jobStore` gave the effects of the model.
- With `useBulkStmts=true`, which the project does not deliver, the driver reports -2 for each of the four accounts, which means "done, count not known". The two refused accounts then got a posting from the job, though their version did not match. An installation can set this property in its JDBC URL. Whether the rule has to hold there is for the owner.

`spex verify` does not repeat this run.

### Not exercised

- PostgreSQL, MySQL, other versions of MariaDB and its driver, and a running server.
- JPA's own check and raising of the version.
- The other order of the overlap: a person's request reads, the job stores, the request saves.
- A change between the job's update of the account and its new rows, and two jobs at work together.
- Other saves of the account during the job, such as a hold. By the same condition the job leaves the account out.
- `postByHand` and the job's parts on accounts with an overdraft.

### The sequence of the March events

The boundary is the returned transaction list of
`SavingsAccountInterestPostingServiceImpl.postInterest`, the DTO posting engine
used by the scheduler. The module starts a fresh driver process per sequence.
It reads a line, finishes the call, then writes the observation before the
module sends another line. This establishes serialization in the test alone.
March starts on activation. No earlier transactions, taxes, pivot, transfers
or other writers participate. The April events are described above.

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

### Returning to a previous amount

When these tests were written, the driver matched 74 records across all 31
steps of the model of that time. None made a lookup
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

### What is measured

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

### Copy and collaborators

The JDK 25 compiler parses the nine declared sources in the Spex copy.
`Build.java` inserts complete method text by source position into
`Fixture.java.in` and `Overlap.java.in`, compiles with the copy and the listed
libraries as classpath and fails if a method is missing. The Java child loads
only those classes, those libraries and the JDK.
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
scheduling and deposits require separate evidence. For the March events so do
database writes and the reading of the manual flag. The April events cover
those on the ordinary account, as described above.
