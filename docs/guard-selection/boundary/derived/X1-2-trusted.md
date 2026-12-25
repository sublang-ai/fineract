# What the code around interest-3 trusts

Item numbers refer to `specs/packages/component.md`.
"Daily run" is the scheduled run that posts interest; "single-account operation" is any other operation, working on one account at a time.
Promises marked *(definition)* come from the published definition of the product or standard named, not from this project.

## Storage

### T1. A unit of work is kept whole or undone whole

- **Covers**: every single-account operation (component-14 to 16, 24 to 29), the storing of one group (component-20), the accrual and other scheduled runs, each as a whole (component-30, 31): a service call that fails inside such a run marks the whole transaction to be undone, also where the run catches the error and goes on.
- **Promises**: all changes of one database transaction become held together at commit; on an error or a lost connection none does. Source: transaction definition of InnoDB (MariaDB, MySQL) and PostgreSQL *(definition)*; the transaction marks on the services and the framework's rule that an unchecked error undoes the transaction, extended to every error for a group.
- **Does not cover**:
  - The daily run as a whole: each group is its own unit, and reading a page is outside it.
  - The request record, stored in units of its own before and, on failure, after the work.
  - The job record and run history, stored in separate units.
  - The working memory of the daily run: the read pages.
  - Tables on a MySQL or MariaDB engine without transactions; nothing in the code checks the engine.

### T2. What a unit of work sees of others' changes (isolation)

- **Covers**: all reads of accounts, entries, settings and ledger accounts.
- **Promises**: by the database in use, because the connection pool built for each organization does not pass on the isolation level named in the configuration (`REPEATABLE_READ`), so the server's own default applies:

| Work | MariaDB, MySQL (InnoDB) | PostgreSQL |
| --- | --- | --- |
| Single-account operation | Repeatable read: ordinary reads see the state at the first read; locking reads and writes act on the latest committed state | Read committed: each statement sees what was committed when it began |
| Requests sent together as one unit, which ask for repeatable read | As above | Repeatable read: one view for the whole unit; writing a row changed since then is refused |
| Storing a group of the daily run, which asks for read uncommitted | Reads may see changes not committed | Same as read committed |
| Reading a page | One statement, one view; inside the step's own transaction or on a worker without one | The same |

  Source: isolation chapters of the three products *(definition)*; `application.properties`; the pool construction; the class comment on the request records. The project's MariaDB container sets `innodb_snapshot_isolation=OFF`, so InnoDB there does not refuse a write to a row changed since the view was taken; that file covers only that container.
- **Does not cover**: anything between the read of a page and the storing of its groups, which are different transactions; on InnoDB and on PostgreSQL at read committed, a write computed from an earlier plain read; a server whose default was changed by its operator.

### T3. The change number of an account

- **Covers**: the save of the account record in single-account operations (component-41, 24 to 31).
- **Promises**: the update of an account applies only if its stored change number equals the one read, and raises it by one; otherwise the unit of work fails. Source: optimistic locking with a version attribute in Jakarta Persistence, as implemented by EclipseLink *(definition)*; the version field on the account.
- **Does not cover**:
  - The daily run: it neither reads, compares nor raises the number (component-18, 20).
  - A save in which no column of the account record changes: by the definition only a changed account record is compared. Entries belong to the account through their own reference to it, and adding or changing one is not in itself a change of the account record.
  - Entries: they have no change number of their own.
  - Settings, ledger accounts of products and job records: none has a change number.

### T4. Row locks

- **Covers**: with limited history on, the load of the account and of the used entries in manual runs, deposits, withdrawals, reversals, holds, releases and calculation at a person's request; entries only when a charge is waived (component-33, 41). The job record at the start of a job (component-17). All rows written by any operation, from the write to the end of the transaction.
- **Promises**: a row read for update is held until the transaction ends; another locking read or write of it waits, up to the database's lock wait limit, and a deadlock ends one of the two with an error. Source: `SELECT ... FOR UPDATE` in InnoDB and PostgreSQL *(definition)*; pessimistic write lock mode in Jakarta Persistence.
- **Does not cover**:
  - Full history, the value on installation: accounts are then loaded without a lock.
  - Undo, replacement, charge payment, payments between accounts, activation, closing, client moves, all term deposit operations, the accrual run and the other scheduled runs, under either setting.
  - The page reads of the daily run and its work before it stores a group.
  - Rows that do not exist yet: on PostgreSQL a locked read does not keep others from adding entries for the account; on InnoDB at repeatable read the locked range of the entries' index is also closed to additions, depending on the index used.

### T5. Constraints of the stored tables

- **Covers**: component-1 to 4, 9, 33, 34.
- **Promises**: entry and account numbers, account numbers shown to people, external identifiers of accounts and setting names are unique; an entry's account exists. Source: the project's database change log.
- **Does not cover**: the name and schedule key of a job, which no unique rule guards in the table's definition; any uniqueness of entries by account, date, kind, component, period, manual mark or reversed mark; none is declared. The unique rule on the entry reference existed and is removed by a later change set, so references are not unique by storage.

### T6. Order of rows

- **Covers**: component-10, 18, 36.
- **Promises**: rows come in the stated order only where the statement asks for one: entries by date, creation time and number; accounts of a page by number. Source: `ORDER BY` in SQL *(definition)*, the account's declared entry order and the page statement.
- **Does not cover**: the inner choice of the page: it takes a limited number of active accounts above the last number *without* an order, and SQL then does not say which ones. The next page starts above the highest number of the accounts kept. Entries added in memory stand after the stored ones until the account is read again.

### T7. Several statements in one batch

- **Covers**: component-20.
- **Promises**: the statements sent as a batch run in order in the same transaction. Source: JDBC batch updates *(definition)*.
- **Does not cover**: how many rows each statement changed: the result is not looked at, so an update that matches no row passes silently. The statement for entries is also sent for new zero entries, which have no number and match none.

## Generated identifiers

### T8. Numbers given by the database

- **Covers**: component-1, 10, 34, 36.
- **Promises**: a new number is unique in its table. Source: auto-increment in InnoDB, identity or sequence in PostgreSQL *(definition)*.
- **Does not cover**: gapless or commit-ordered numbers. The code takes the number after a withdrawal as that of its fee, checking only the account, the kind and that it is live; others adding entries at the same time can take the number between.

### T9. Random references

- **Covers**: the references of new entries in the daily run, by which their numbers are read back (component-20, 38), and those of deposits and withdrawals (component-35).
- **Promises**: a version 4 UUID of 122 random bits from the runtime's secure random source; a repeat is improbable, not impossible. Source: `java.util.UUID.randomUUID` *(definition)*.
- **Does not cover**: references are not checked for an existing equal one. Interest postings of single-account operations have none. A look-up with no reference is turned by the data library into "has no reference" (derived query rule of Spring Data JPA *(definition)*).

## Coordination

### T10. The job's running mark

- **Covers**: keeping a second daily run out (component-17, 43), and likewise each other scheduled job.
- **Promises**: a start reads the job record with a lock and goes on only where it is not marked running, and stores the mark before the run begins; a run that ends clears it. Source: the project's code; T4 for the lock.
- **Does not cover**:
  - A start whose check failed three times: the run then goes ahead without a mark.
  - A server's start, which clears the marks of the jobs that belong to it, or to it alone where a job names a server, without looking whether a run is going on elsewhere.
  - Runs taken up again at a server's start, which do not go through the check.
  - All single-account operations: none looks at the mark.

### T11. The timer of scheduled jobs

- **Covers**: component-17, 22, 46.
- **Promises**: a job fires at its cron times in the organization's time zone; two fires of one job definition do not overlap within one scheduler; a schedule group has one worker, so its jobs go one after the other. Source: Quartz *(definition)*; the project's scheduler set-up, which keeps timers in memory and gives a group one thread.
- **Does not cover**: other servers, since the timers are not shared; a start by a person, which uses another job definition; fires while the server was down.

### T12. The server number

- **Covers**: which server runs the daily run (component-9, 17, 23).
- **Promises**: nothing beyond a comparison: the job runs on the server whose configured number equals the job's, or on any where the job's number is zero. Source: server configuration (default 1) and the job record (1 on installation).
- **Does not cover**: two servers configured with the same number; the code does not detect them.

### T13. The batch run records

- **Covers**: component-23.
- **Promises**: each run is given a new sequence number and is recorded with its state; a run found interrupted at start-up can be restarted by its number, and a step not completed starts again. Source: Spring Batch *(definition)*; the project's look-up of interrupted runs.
- **Does not cover**: progress inside the daily run: it keeps no position, so it starts from the first page. A run that is still going on another server has the same recorded state as an interrupted one.

### T14. Repetition of failed work

- **Covers**: requests (component-14), the start check of a job (component-17).
- **Promises**: up to three attempts, one second apart and then doubling, for the errors named in the configuration: for requests, conflicts of locks and of change numbers. Each attempt runs in a new transaction and reads again. Source: Resilience4j retry *(definition)* and `application.properties`; the operator can change the numbers.
- **Does not cover**: scheduled runs and the groups of the daily run, whose failed saves are not repeated; a request that is part of a unit of several, which is repeated only as a whole. The interest calculation of the daily run carries a repetition of its own, set in the same configuration; it repeats the calculation on what was read, not the read or the store.

### T15. The daily run's workers and queue

- **Covers**: component-18, 19, 21, 44.
- **Promises**: each submitted task runs once, on up to the configured number of threads; waiting for a task makes its results visible to the waiting thread. Source: Java executors and futures *(definition)*; job parameters.
- **Does not cover**: the queue of pages is a plain structure without synchronization; the run relies on waiting for the reading task before it takes the next page. After a failed task the others are not waited for. An interruption ends the waiting only.

## Time

### T16. The business date

- **Covers**: today in component-5, 12, 13, 15 to 19, 24 to 31.
- **Promises**: one date per request or run, taken at its beginning: the organization's business date where that feature is on, otherwise the calendar date in its time zone. Source: business date records and configuration; the server's clock.
- **Does not cover**: agreement between a run and requests started after the date has moved on; that the date only moves forward; the server clock's correctness. A long daily run keeps its first date.

### T17. Creation time and submission date

- **Covers**: the order of entries on one day (component-10, 36).
- **Promises**: the creation time is taken from the server's clock when the entry is first stored; the submission date is the business date. Source: the audit fields of the entry; the project's code.
- **Does not cover**: clocks of several servers; entries stored in one unit may have equal times and are then ordered by number. The two calculations order by different fields (component-10).

## Configuration

### T18. Settings that shape periods and history

- **Covers**: component-5, 7, 15, 18, 32, 37.
- **Promises**: a value for each name, created on installation: dating at period end off, financial year from January, entries before the last posting allowed, extra days off, counter-entries off. Source: change log; the setting for dating at period end is described there as "Recommended to be changed only once".
- **Does not cover**: any hold on the value over time: it can be changed whenever a permitted person wishes, no record says under which value an existing posting was made, and no operation reworks postings on a change. Settings are read through a cache by organization and name, cleared by the server that changes one; whether another server's cache is cleared depends on the cache chosen.

### T19. Terms and ledger accounts

- **Covers**: component-6, 8, 11, 12, 20.
- **Promises**: rates, posting period and overdraft terms stay as they were at submission or approval. Source: the project's code offers no change of them after approval.
- **Does not cover**: the rate of a term deposit, which its calculations choose anew from its rate table; the product's ledger accounts, among them the interest receivable account, which can be added or removed at any time and are read anew by each daily run. A missing one is read as none.

### T20. Job parameters

- **Covers**: component-9, 18, 19.
- **Promises**: two texts that are whole numbers, 10 and 100 on installation. Source: change log.
- **Does not cover**: their validity: they are turned into numbers as they stand, and the run fails where they are missing or not numbers.

## What is held already

### T21. Derived figures held on the account and its entries

- **Covers**: component-10, 13, 18, 19, 37.
- **Promises**: nothing outside the application. The code uses the posted-through date as the date of the last live posting, and with limited history the held totals and the running balance of an entry as right for everything before. Source: the project's code, which writes them in the same unit as the entries.
- **Does not cover**: a check against the entries: with limited history the earlier ones are not read, and the daily run chooses and passes over accounts by the posted-through date alone.

### T22. The manual mark and the counter-entry mark

- **Covers**: component-2, 5, 12, 36.
- **Promises**: the marks are stored with the entry. Source: schema and code.
- **Does not cover**: the daily run, which does not read either, treats both as no, and stores no for the counter-entry mark on every entry it read.

### T23. No other writer

- **Covers**: everything held.
- **Promises**: none stated anywhere in the project. All writers found are those of component-14 to 32; only the daily run writes accounts and entries by statements of its own.
- **Does not cover**: direct changes in the database, data moved in by other means, other programs on the same database, and extensions placed in the project's folder for them (the ones there do not touch these records), against which the code has no guard.

## Callers and outside services

### T24. Callers and their rights

- **Covers**: component-14 to 17, 24 to 29, 32.
- **Promises**: the caller is identified and holds the permission of the operation; where a second approval is set, the approver holds that permission. Source: the security set-up and the request handling.
- **Does not cover**: scheduled runs, which act as the system user. The date given for a run as of a date is only checked as in component-16.

### T25. Request keys

- **Covers**: component-14.
- **Promises**: one record for each key, operation and entity. Source: unique rule in the change log.
- **Does not cover**: requests without a key, which get a new one each time; two requests of the same meaning with different keys; the daily run.

### T26. The organization in use

- **Covers**: every operation.
- **Promises**: the organization, user and dates set on the thread at the start are those of all its reads and writes; the daily run hands them to its workers. Source: the project's thread context.
- **Does not cover**: threads started by other means.

### T27. Bookkeeping and subscribers

- **Covers**: the last steps of component-15, 16, 20, 24 to 31.
- **Promises**: ledger bookings are made in the same unit of work as the entries, so they stand or fall together; subscribers are told within it. Source: the project's code and T1.
- **Does not cover**: the content of bookings: the daily run writes two for each new entry and none for a reversed one, while single-account operations hand new and newly reversed entries to the bookkeeping service. What a subscriber does with the message.

### T28. The object store of the persistence library

- **Covers**: component-41, 42.
- **Promises**: an object loaded in a unit of work is one and the same within it, changes are found by comparison with what was loaded, and only changed columns are written. Source: EclipseLink *(definition)*; the project's persistence set-up, which prepares the classes at build time and shares no objects between units.
- **Does not cover**: rows changed beneath it by direct statements: the unit does not see them until it reads again, and their columns are overwritten only where the object changed.

### T29. Arithmetic

- **Covers**: component-11, 12.
- **Promises**: exact decimal numbers with a stated precision, rounded by the organization's rounding mode (half even on installation). Source: `java.math.BigDecimal` *(definition)*; configuration.
- **Does not cover**: equal precision among operations: they use precisions of 10, 15 and 16 digits, before the amount is rounded to the currency.
