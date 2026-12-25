# What the code around loan-reage-undo-1 trusts

Items are those of `specs/packages/component.md`.
"Not in the project" marks a promise taken from the general definition of the named product, which the project uses but does not restate.

## 1. The database's transaction

- **Covers**: component-63, and by it every operation that changes a loan (component-12 to component-15, component-17 to component-39): all writes of one operation, including those sent to the database partway (component-17 step 6, component-18 step 5, component-26). The refresh of the saved interest calculation in component-40 is a transaction of its own.
- **Promises**: all writes become visible together at commit, or none do. Source: `@Transactional` on the services; definition of the transaction manager and database (not in the project).
- **Variants**: the same for PostgreSQL, MariaDB and MySQL with their transactional tables (not in the project).
- **Does not cover**:
  - the request record of component-11, saved before the operation, and its failure result, saved after it;
  - close-of-business marks and their errors (component-10, component-50), placed in transactions of their own;
  - the check of the mark and the catch-up run in component-50, both finished before the operation's transaction starts;
  - the refresh of the saved interest calculation in component-40, committed before the requested change starts;
  - several requests of a batch, unless the batch is asked to run as one transaction.

## 2. The isolation level

- **Covers**: every read and write in component-12 to component-40; the reads in component-51.
- **Promises**: the level is repeatable read unless configured otherwise (`application.properties:532`, `FINERACT_HIKARI_TRANSACTION_ISOLATION`). The transaction manager refuses a level chosen for one operation (`ExtendedJpaTransactionManager`). Nobody sees unsaved changes of another.

| Database | What repeatable read gives (not in the project, unless noted) |
| --- | --- |
| PostgreSQL | One snapshot for the whole transaction; changing or deleting a row that another transaction changed and committed after the snapshot fails with a serialization error |
| MySQL | Plain reads from one snapshot; a change or delete acts on the latest committed row and does not fail because it changed since the snapshot |
| MariaDB | As MySQL while `innodb_snapshot_isolation` is off, which the project's container configuration sets (`config/docker/mariadb/conf.d/mariadb_compat.cnf`); with it on, such a change fails |

- **Does not cover**:
  - rows added by another transaction: two operations that each add instalments, allocations or transactions to one loan do not collide on those rows;
  - decisions taken on rows that are read and not written;
  - any other level an installation configures.

## 3. The change counts

- **Covers**: component-1 (loan), component-5 (transaction), component-9 (saved interest calculation), and through them component-49.
- **Promises**: when a changed record is written, the write is made only if its count is still the one read; otherwise it fails with an optimistic lock error. Source: `@Version` on `Loan` (`Loan.java:114`), `LoanTransaction` (`:65`), `ProgressiveLoanModel` (`:39`); Jakarta Persistence definition (not in the project). The same for all databases.
- **Does not cover**:
  - instalments, charges, allocations, re-age terms and transaction portions, which have no count (component-2, component-3, component-4, component-6, component-7);
  - an operation that changes only those and writes neither the loan's own record nor a changed transaction; whether the persistence library then raises the loan's count is not told by the project;
  - records that are read and not written.
- No operation on a loan asks for a lock while reading it; a row written by one transaction is held by the database until that transaction ends (not in the project).

## 4. Uniqueness kept by the database

- **Covers**: component-1, component-3, component-5 (external IDs), component-9 (one calculation for a loan), component-10 (one mark for a loan), component-11 (one request for action, subject and key).
- **Promises**: a second row with the same value is refused at the write or at commit. Source: table definitions in `0001_initial_schema.xml` (loan, loan transaction), `0008_loan_charge_add_external_id.xml` and `LoanCharge.java:66`, `5001_create_progressive_loan_model.xml:48`, `0039_add_loan_account_locks.xml`, `0061_add_idempotency_key_to_command_source.xml`. Several empty external IDs are allowed by all three databases (not in the project).
- **Does not cover**, there being no such constraint:
  - the instalment number within a loan (component-2, relied on by number in component-43, component-45 and component-46);
  - the pair of charge and instalment of an allocation (component-4, component-46);
  - the re-age terms of a transaction (component-7);
  - term changes of one kind and date (component-8).

## 5. Required links between records

- **Covers**: component-4 and component-6: an allocation has a charge and an instalment that exist.
- **Promises**: the database refuses a row whose charge or instalment does not exist and refuses to delete one still referred to. Source: foreign keys in `0001_initial_schema.xml`.
- **Does not cover**: that the charge and the instalment belong to the same loan, or that amounts agree.

## 6. The persistence library's handling of lists

- **Covers**: component-52 (steps 2 and 3), component-53, component-54 (step 3), component-56 (steps 7, 9 and 10), component-57, component-58, component-63: instalments and allocations are made and dropped by changing lists in memory, without a direct delete or insert.
- **Promises** (Jakarta Persistence and EclipseLink definitions, not in the project; mappings in `Loan.java:308-310`, `LoanRepaymentScheduleInstallment.java:170-174`, `LoanCharge.java:136`):
  - what is added to a loan's instalments, or to an instalment's or a charge's allocations, is saved with its owner;
  - what is taken out of such a list is deleted;
  - within one operation, one row is one object, wherever it is reached from;
  - a list read once is not read again, and the other end of a two-sided link is not changed by the library.
- **Does not cover**:
  - a two-sided link changed on one side alone: an allocation taken off its instalment but still in its charge's list (component-52), and a new allocation put on its instalment but not in its charge's list (component-56 step 9). What the library then writes is not told by the project;
  - the order of the deletes, inserts and updates sent to the database;
  - saving of new links in every case: a comment in `LoanAccountServiceImpl` says that new instalments are in some situations saved inconsistently, and the undo (component-12 step 13), chargeback, recalculation, tranche changes and some others therefore save every instalment before the loan. Re-aging, undoing a re-aging, charge operations, repayments and foreclosure save the loan or transaction alone.
- The project sets static weaving, no shared cache and closing at commit (`JPAConfig.java:98-100`).

## 7. The moment changes are written

- **Covers**: component-54: during a replay and transaction processing, changes in memory are not written before a query runs.
- **Promises**: with the flush mode set to commit, queries do not force a write; the earlier mode is put back afterwards. Source: `@WithFlushMode` on `ReprocessLoanTransactionsServiceImpl` and `LoanTransactionProcessingServiceImpl`, `FlushModeAspect`, `FlushModeHandler`.
- **Does not cover**:
  - explicit save-and-flush calls, which write at once, also within the replay for replacements;
  - queries in the same operation outside these two services, before which the library writes pending changes;
  - queries within them, which answer from the database without the pending changes.

## 8. The order and the choice within lists

- **Covers**: component-43, component-46, component-47 ("first" instalment or allocation), component-54 (step 5), component-56 (step 3).
- **Promises**: the loan's instalments are read ordered by instalment number, transactions by date, creation time and number (`Loan.java:308`, `:312`); sorting keeps the order of equal entries (Java definition, not in the project).
- **Does not cover**:
  - the order among instalments with the same number;
  - any order of a loan's charges or a charge's allocations, held as unordered sets;
  - instalments added after the list was read, which stand where they were added until the list is sorted.

## 9. The close-of-business mark

- **Covers**: component-10, component-38, component-50.
- **Promises**: a request that changes a loan by the loan, reschedule or batch interface is refused while the mark of a run stands without an error, and a loan behind is first brought up to date. Source: `LoanCOBFilterHelperImpl`, `COBApiFilter`, `LoanRecalculationService`. At most one mark for a loan, by its key.
- **Does not cover**:
  - the time after the check: the operation neither places a mark nor looks again, and the run does not look for operations in progress;
  - jobs outside the run, transfers from a savings account, standing instructions (component-20, component-25, component-28, component-39);
  - a user marked to bypass it, and a batch step that names its loan by an earlier result;
  - installations with `fineract.job.loan-cob-enabled` off; it is on by default (`application.properties:100`).

## 10. Running a failed request again

- **Covers**: component-49: an operation that loses to another on the same loan.
- **Promises**: up to 3 attempts in all, 1 second apart and doubling, for concurrency failures and optimistic lock errors, each attempt a new transaction with new reads. Source: `application.properties:588-592`, `SynchronousCommandProcessingService.executeWithRetry`. The catch-up run of component-50 is tried up to 3 times on any failure (`application.properties:596-599`).
- **Does not cover**:
  - requests in a batch run as one transaction;
  - jobs and calls that do not come as a request;
  - errors not in the configured list, and an installation that changes the list or the count.

## 11. One request, one effect

- **Covers**: component-11, component-49 (two requests with the same key).
- **Promises**: a second request with the same action, subject and key is not carried out again. Source: the unique key in `0061_add_idempotency_key_to_command_source.xml`, `CommandSourceService`.
- **Does not cover**:
  - a caller that sends no key, for which one is generated for each request;
  - a request that failed in a way marked as recoverable, whose key is freed;
  - the same change asked for under another key.

## 12. The business date and the clock

- **Covers**: component-5 (dates, reversal date), component-12 (step 8), component-15 (steps 3 and 4), component-25, component-28, component-39, component-54 (steps 5 and 8).
- **Promises**: one business date for a whole request, set when the request starts, from the configured business date or else the tenant's present day; close-of-business steps use the date being closed (`ThreadLocalContextUtil`, `ActionContext`, `BusinessDateReadPlatformServiceImpl`). Creation times come from the server's clock.
- **Does not cover**:
  - that the date never goes back or that two servers agree;
  - that two creation times differ; creation time is the last thing that orders two changes of one date (component-54 step 5).

## 13. Generated numbers

- **Covers**: the identity of every record in component-1 to component-8; the order of transactions with equal date and time.
- **Promises**: the database gives each new row of a table a number no other row has. Source: `autoIncrement` keys in `0001_initial_schema.xml`.
- **Does not cover**: gaps, order of commit, or records not yet saved, which have no number.

## 14. Money arithmetic

- **Covers**: component-53, component-56, component-57, component-61.
- **Promises**: amounts are decimal, rounded to the currency's digits with the tenant's configured rounding mode and a fixed precision. Source: `MoneyHelper`.
- **Does not cover**: a change of the rounding mode between two replays of one loan.

## 15. The content of the saved interest calculation

- **Covers**: component-9, component-39 (interest recalculation), component-48, component-60.
- **Promises**: the content matches the schedule it was saved with; the format version tells whether the present application can read it. Source: `InterestScheduleModelRepositoryWrapperImpl`, `ProgressiveLoanModelCheckerFilter`.
- **Does not cover**:
  - an operation that changes instalments without a replay (component-24, component-26, component-37 before its payment);
  - a rebuild and replay, which make a new calculation and do not read the saved one (component-52, component-54);
  - loans changed by paths that the check before a request does not see, such as jobs outside the close-of-business run.

## 16. Callers inside the application

- **Covers**: component-52 and component-54.
- **Promises**: none is checked. The replay takes the list of instalments, charges and transactions of one loan as handed over; it relies on its caller to have rebuilt the schedule first, to hold the only copy of the loan in this transaction, and to save afterwards. Source: the services named in items component-12 to component-39.
- **Does not cover**: a caller that replays without a rebuild; for a charge-off of a non-performing loan the rebuild is left out (component-35).

## 17. The person's rights

- **Covers**: component-12, component-15, component-17 to component-38, component-42.
- **Promises**: the request's sender is who the sign-in says and may do the action; the loan is within that person's offices. With maker-checker on, a request can be kept for approval and carried out later on what is then held. Source: command processing and `LoanAssembler.assembleFromInUserScope`.
- **Does not cover**: jobs, previews and point-in-time views, which read the loan without the office check, and interest pauses, which check the office hierarchy by themselves.

## 18. No other writers

- **Covers**: component-1 to component-11.
- **Promises**: none is made or checked. The code takes it that only this application, its servers all on the same version, writes these tables. No direct update of instalments, charges or allocations was found in the main code; close-of-business marks and arrears figures are written directly.
- **Does not cover**: scripts, database upgrades, custom modules, or data tables and reports an installation adds.
