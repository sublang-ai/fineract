# Savings interest accruals

## savings-accruals-2

The boundary is the account's stored transactions after each call returns.
One Java process, `SavingsAccrualsDriver`, serves a whole run. `binding.mjs`
starts it on first use, sends one line per event and reads one line back
before sending the next, so calls are serial. `start` sends `reset`, which
drops the account, the services, the ids and the business date. `open` then
builds a fresh account and fresh services. Nothing else outlives a sequence.

Line numbers below are at `bced63bb6f`.

### Who performs each event

- **open** is the setup a bank does before the rule applies: a client of the
  head office, a savings product with periodic accrual accounting (rule 3),
  and an account created by the real
  `SavingsAccount.createNewApplicationForSubmittal` with the product's terms:
  USD with 2 decimals, 36.5 % nominal, 365 days, daily compounding, monthly
  posting, `DAILY_BALANCE` or (with `average`) `AVERAGE_DAILY_BALANCE`, no
  overdraft, minimum balance, charges, tax or lock-in. Approval and activation
  on day 1 (2026-01-12) are set as fields (`status` 300, `approvedOnDate`,
  `activatedOnDate`), as the approve and activate commands leave them. The
  REST commands themselves do not run. 500 earns exactly 0.50 a day.
  The business date is day 1, tenant `default` in UTC, rounding HALF_EVEN.
- **deposit** and **withdraw** are a teller's entries. The driver calls the
  public `SavingsAccountDomainServiceJpa.handleDeposit` overload with
  `isAccountTransfer` false and `isRegularTransaction` true, and
  `handleWithdrawal` with `SavingsTransactionBooleanValues(false, true, true,
  false, false)`. These are the values that
  `SavingsAccountWritePlatformServiceJpaRepositoryImpl.deposit` and
  `.withdrawal` pass (:395 and :474). `restricted` is passed as
  `backdatedTxnsAllowedTill`. The write service reads it from
  `getPivotConfigStatus()` (:371, :456). The amount is `units` × 500.00 and
  the date is day `effective`. With `nextDay` the business date moves one day
  forward first.
- **accrue** is the accrual job or the close-of-business step. Both pass the
  business date as `tillDate` (AddAccrualTransactionForSavingsTasklet.java:40
  and AddAccrualForSavingsBusinessStep.java:41). The driver calls the
  single-account overload
  `SavingsAccrualWritePlatformServiceImpl.addAccrualEntries(account, tillDate)`.
  That overload runs `processAccrualData` and `addAccrualEntriesFor` in the
  caller's transaction, with no `TransactionTemplate`.

Real, unmodified and built from the copy: the two services above,
`SavingsAccountInterestCalculationServiceImpl`, `SavingsAccountInterestCalculator`,
`SavingsHelper`, `SavingsAccount`, `SavingsAccountTransaction`,
`SavingsAccountSummary`, `PostingPeriod`, `SavingsInterestCalculationUtil`,
the compounding periods, `EndOfDayBalance`, `Money` and `MoneyHelper`. Also real
are the business events, `deriveAccountingBridgeData` and the domain
service's own private `postJournalEntries`.

### Stand-ins and what the model takes from them

Every stand-in is a Mockito mock (the subclass mock maker, so no agent is
attached). The ones marked *strict* throw on any call that is not stubbed, so
a path this binding does not drive fails loudly. Constructors are filled by
parameter type (`wireConstructor`). A parameter type with no prepared part
gets a passive mock. In `SavingsAccountDomainServiceJpa` these are
`PlatformSecurityContext`, `JournalEntryWritePlatformService`,
`DepositAccountOnHoldTransactionRepository` (reached only when funds are on
hold), `BusinessEventNotifierService` and `SavingsAccountTransfersService`.
In the accrual service they are `PlatformTransactionManager` and, on trees
that have it, `GLClosureRepository` (it returns no closure). The module
itself names neither type, so one driver serves trees with and without the
GL-closure parameter.

| Stand-in | Behavior | What the model takes from it |
| --- | --- | --- |
| `ConfigurationDomainService` (strict) | The values of a seeded tenant: financial year starts in month 1, posting at the current period end off, relaxing days 0 and disabled, post-reversal transactions off, force withdrawal off with limit 0 | One fixed product and bank setting. Only `restricted` varies |
| `SavingsAccountRepositoryWrapper` (strict) | `save` and `saveAndFlush` of the account persist it (below) | Nothing. It only makes the save a round trip |
| `SavingsAccountTransactionRepository` (strict) | `save`, `saveAndFlush` and `saveAllAndFlush` persist each row and remember it as saved apart from the account | Rows saved this way are part of the account on its next load |
| `AccountTransfersReadPlatformService` (strict), behind the real `SavingsHelper` | `fetchPostInterestTransactionIds` returns none | No interest transferred in |
| `SavingsAccountPostInterestService` (strict) | Never called: `isBeforeLastPostingPeriod` is false while no interest was posted (SavingsAccount.java:1214-1234) | No interest posting ever happens |
| `SavingsAccountReadPlatformService` (strict) | `retrievePeriodicAccrualData` returns what `SavingsAccountRepository.findAccrualData` (:92-112) selects for the one account: active status, a positive rate and stored `accrued_till_date` on or before `tillDate`, as `SavingsAccrualData(id, accountNo, accruedTillDate, false, false, 100)`. The accounting rule is fixed by the product. No overdraft means the interest-receivable mapping does not matter (SavingsAccrualWritePlatformServiceImpl.java:100-103) | The job always sees the account, from its stored accrued-till date |
| `SavingsAccountAssembler` (strict) | `assembleFrom(id, false)` returns the account as just loaded (below) | The job reads the full stored history (:119) |
| `SavingsAccountDomainService` in the accrual service (strict) | `postJournalEntries` does nothing | Journal entries are outside the rule |
| `Client` | A mock that answers id 1, office 1 (a real `Office.headOffice`), active, activated a year before day 1, no office transfer | Only the office on each transaction. Accounts always belong to a client or group |

### The persistence emulation

The production code expects a JPA persistence context between requests.
The driver keeps one in-memory `SavingsAccount` and gives each request what a
reload from the database would give.

1. **Insert.** A save gives a row without an id the next identity id, as
   `@GeneratedValue(IDENTITY)` does (AbstractPersistableCustom.java:55-58).
   It sets the auditing fields from a synthetic clock that advances one second
   per insert, starting 2026-01-12T09:00Z, and runs the `@PrePersist` callback
   (:65-69). Saving the account cascades to every transaction in
   `transactions` (`CascadeType.ALL`, SavingsAccount.java:307-309). So the
   order of ids and creation times follows the order of saves.
   `handleDeposit` saves the new transaction first
   (SavingsAccountDomainServiceJpa.java:243), then in restricted mode the
   transient list (:245-248), then the account (:250). `handleWithdrawal`
   does the same at :158-163. The accrual service saves the account (:214).
2. **Rows saved apart.** In restricted mode the new deposit or withdrawal
   goes only into the transient list (`addTransactionToExisting`,
   SavingsAccount.java:2638) and is saved through the transaction repository.
   After each request the driver adds every row saved apart to `transactions`,
   unless the same object is already there. It then sorts `transactions` by
   `dateOf, createdDate, id`, the `@OrderBy` a reload applies
   (SavingsAccount.java:307). A transaction left in `transactions` without an
   id fails the run.
3. **Load.** Before each request the driver resets every `@Transient` field
   of the account, its embedded summary and each transaction to the value a
   new instance has. Examples are `savingsAccountTransactions`,
   `transactionReplacements` and `runningBalanceOnInterestPostingTillDate`
   (SavingsAccount.java:317-322, SavingsAccountSummary.java:66-86). It sets
   each `BigDecimal` column that declares a scale to that scale, as a
   `DECIMAL(19,6)` read returns it. It then runs the `@PostLoad` callback.
   Every other field keeps its value, as the row stores it. The objects stay
   the same: within one persistence context a query returns the managed
   instances, so the rows in the transient list and in `transactions` are the
   same objects. Changes to either, such as reversal flags or running
   balances, reach the database at flush. In the emulation they reach the
   one object.
4. **Restricted load.** With `restricted` the write service loads the account
   through `assembleFromInUserScope(id, true)`, and then
   `SavingsAccountAssembler.loadTransactionsToSavingsAccount` (:354-394) runs.
   Its pivot is `summary.interestPostedTillDate` (:357). Interest is never
   posted here, so the pivot is null. The assembler then takes
   `findAllTransactions` (:388), which is `findBySavingsAccount`: every row
   of the account of every type, reversed rows included
   (SavingsAccountTransactionRepository.java:55). It puts them into the
   transient list with the real `setSavingsAccountTransactions` (:389). The
   driver does exactly that, in id order, because the derived query names no
   order. The code under test sorts the list itself
   (`retrieveSortedTransactions`). If interest had been posted, the driver
   fails rather than emulate the after-pivot query.
   `runningBalanceOnPivotDate` stays at its transient default of 0, as on the
   assembler's null-pivot branch.
5. **Unrestricted and accrual loads.** `findSavingsWithNotFoundDetection(id,
   false)` (SavingsAccountRepositoryWrapper.java:106) loads the entity and its
   lazy collections and leaves the transient list empty. The driver resets
   transients and adds nothing.
6. **A refused call.** It is not rolled back. The driver answers `error` with
   the exception and its globalisation code, the module throws, and the
   sequence ends there. Spex reports it as a failing binding. The next
   sequence starts from `reset`.

The driver never creates, reverses or prices a transaction. It only assigns
ids and times, merges saved rows and resets transient state.

### What the effect reads, and when

After a call returns and the request is "committed" (step 2), `effect()` walks
the account's `transactions`, which are all stored rows. Live accruals are
type `ACCRUAL` (10) with `reversed` false. For days 1, 2 and 3 it sums the
live amounts and divides by 0.50, rounding down. `odd` is true if any live
accrual is not a whole multiple of 0.50. `extra` counts the live accruals
beyond the first on each of the three days, plus every live accrual on any
other day. A value outside the declared range fails the call with the
accrual list, never clamped. `open` returns nothing.

A stale accrual left live by a deposit, a second accrual for a day, a lump
dated on the run's date, or a missing day each changes a day's units or
`extra`. These are the kinds of breach the cases name.

### Untested paths

- Interest posting and any history with `interestPostedTillDate` set: the
  pivot query `findTransactionsAfterPivotDate`, relaxing days and
  `runningBalanceOnPivotDate`. The driver refuses to emulate them.
- Undo and reverse of a transaction (`undoTransaction`,
  `handleReversal`), adjustments, transfers, fixed and recurring deposits,
  dividends, withdrawal and overdraft fees, holds, charges, tax and overdraft
  products.
- The multi-account `addAccrualEntries(tillDate)` with its `REQUIRES_NEW`
  transaction per account.
- More than one account, and the COB per-account overload's use of a query
  that ignores `savingsId`.

### Paths the observation cannot see

- The REST layer: command parsing, `validateTransactionWithPivotDate`,
  payment details, notes, the write service's second save of a withdrawal,
  and the activation commands.
- A real database and JPA provider: flush order, dirty checking, a lazy
  collection read in restricted mode, column types other than scale, the
  database's own row order for `findBySavingsAccount`, and rollback of a
  refused request.
- The real assembler and repositories. The pivot loader is emulated above,
  not run.
- Locking (`findOneLocked`, `PESSIMISTIC_WRITE`) and concurrent requests or
  job runs.
- Journal entries: their posting and reversal of accruals, GL closures.
- The batch job's account selection query (`findAccrualData`). It is
  emulated from the stored fields, so a defect in the JPQL is not seen.

## The build

`build.mjs` runs in the copy. It fetches the jars of `jars.sha256` into the
cache outside the copy (`$XDG_CACHE_HOME/fineract-guards/maven`, else
`~/.cache/...`), or takes them from `~/.m2` or `SAVINGS_ACCRUALS_JARS`, and
checks each digest. The versions are those Gradle resolves at `bced63bb6f`
for `:fineract-provider:compileClasspath`, keeping only the jars javac and
the driver load. Mockito 5.23.0 is the project's BOM version, with byte-buddy
1.18.11, objenesis 3.3 and slf4j-nop.

javac compiles the driver with `-sourcepath` over the seven copied module
source roots, with Lombok as the processor. javac runs processors only on
files named on its command line. So the build names every file the previous
round pulled in through the source path, and compiles again until no new file
is pulled in. That takes two rounds and about 344 files. Every production
class comes from the copy's sources, with no generated sources and no stub
types. A source the closure needs outside the listed roots fails the build.
The build takes about 11 s on 4 cores, and about the same with a warm cache.
