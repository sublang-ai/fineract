# What the code trusts for savings balances, history and holds

Item numbers refer to the spec package `component.md`.
"Whole history" and "recent history" are the two ways of replaying described there.
Supported databases are PostgreSQL (the default driver), MySQL and MariaDB.
Where a promise is a product's or framework's general definition rather than text found in the project, the source says "definition"; those definitions were not looked up for this statement.

## 1. The database keeps or drops a transaction as a whole

- **Covers**: every changing operation, component-20 to component-55, one transaction per request or per step named in the item. A due charge instalment (component-28) has a new transaction of its own; the annual-fee, accrual and inactivity runs (component-27, component-47, component-49) share the transaction of the scheduled step; the interest run (component-46) has one per worker batch.
- **Promises**: all writes of a committed transaction are kept and none of a rolled-back one; other sessions do not see uncommitted writes unless they read uncommitted. Source: definition of the three databases with transactional storage; the project's transaction annotations and transaction managers.
- **Does not cover**:
  - storage engines without transactions on MySQL or MariaDB; the engine is not set by the savings schema as read;
  - several transactions of one scheduled run, or a request and its later repeat, taken together;
  - messages sent outside the database after commit.

## 2. Unchecked failures roll the transaction back, also from a joined inner step

- **Covers**: refusals and failed checks after rows were changed in memory or written, in component-21 to component-55; the runs that log a refusal and go on inside one shared transaction (component-27).
- **Promises**: a runtime failure leaving a transactional method marks the transaction for rollback; a failure in an inner method that joined the outer transaction marks the outer one too, even when the caller catches it. Source: Spring transaction definition.
- **Does not cover**: checked failures, which commit unless told otherwise; methods called inside the same object, whose own annotation is not applied; inner steps with a new transaction (component-28).

## 3. Isolation of the organization's database connection

- **Covers**: the plain reads of account, rows, charges and settings in all operations, above all the separate reads of account and rows in component-71, and the reads for display in component-56.
- **Promises**:

| Variant | Isolation of plain reads |
| --- | --- |
| PostgreSQL | Read Committed: each statement sees what was committed when it began |
| MySQL, MariaDB | Repeatable Read: plain reads of a transaction see one snapshot from its first read; locking reads and updates see the latest committed values |

  Source: database defaults (definition). The connection pool of an organization is built without an isolation level. A setting for Repeatable Read exists only on the pool of the list of organizations, while comments in the transaction manager and the job runner speak of Repeatable Read as the base level.
- **Does not cover**: account and rows read by two statements on PostgreSQL as one moment; a server or connection string configured with another default; the interest run (entry 6).

## 4. The change counter on the account record

- **Covers**: the save of the account in component-20, and through it component-58, component-60, component-61, component-64 to component-66. The interest run does the same comparison in its own update (component-46, component-62).
- **Promises**: the update of an account record is made only when the stored counter equals the one read, and raises it by one; otherwise the operation fails with a conflict. Source: version field on the account; JPA definition of optimistic locking; the counter condition in the interest run's update statement.
- **Does not cover**:
  - operations that change no value of the account record (component-67);
  - history rows and charges, which carry no counter: updates of rows go by row number alone, and changes to a charge's terms or its inactive mark (component-30, component-31) save the charge alone;
  - values computed from rows that were read later than the account;
  - writers that do not use the counter (entry 21).

## 5. Row locks

- **Covers**:
  - the account record in recent-history operations: deposit, withdrawal, forced withdrawal, hold, release, reversal, interest calculation and posting (component-59, component-72);
  - the loaded rows in the same operations and in charge waiver (component-29), and the row that gives the opening balance (component-77);
  - both account records of a transfer between savings accounts, in ascending number (component-37, component-61).
- **Promises**: a second locking read or an update of a locked row waits until the first transaction ends. Taking two locks in one order avoids a deadlock between two such transfers. Source: "for update" locking of the three databases (definition); the lock queries of the savings repositories.

| Variant | Difference |
| --- | --- |
| PostgreSQL | locks only the rows returned; waits without limit by default; a new matching row can be inserted by another transaction |
| MySQL, MariaDB | under Repeatable Read also locks index ranges, so matching inserts can wait; the wait ends with an error after the server's lock timeout, 50 seconds by default |

- **Does not cover**:
  - every whole-history operation: they read without a lock and rely on entry 4;
  - transfers with a loan, transfers run from an existing transfer record, interbank transfers and undo of a transfer, which take no lock at their start;
  - an account object read before the lock in the same operation (a release reads the account through the hold row; a transfer can be given an account its caller already read);
  - a deadlock between a transfer and another operation that touches the same accounts in another order.

## 6. The interest run reads and writes on a connection of its own

- **Covers**: component-46, component-62.
- **Promises**: the write transaction runs at Read Uncommitted; row writes and the counter condition act on the current row, waiting for another transaction's lock on it. Source: the annotation on the interest poster and database definitions.

| Variant | Difference |
| --- | --- |
| PostgreSQL | Read Uncommitted behaves as Read Committed |
| MySQL, MariaDB | plain reads can see changes not yet committed |

- **Does not cover**: the page of accounts, counters and rows, which is read before that transaction; changes made between that read and the write, except through the counter.

## 7. The persistence layer writes what was changed in memory

- **Covers**: rows, charges and totals changed during a replay and never saved by name, in every whole-history operation (component-13 to component-15, component-20); new rows added to the account's list.
- **Promises**: changes to loaded records are written before commit; new rows in the account's list are saved with it and rows removed with it are deleted; within one transaction the same record is the same object; no copy is shared between transactions. Source: JPA definition; cascade settings on the account; shared cache turned off in the project's configuration.
- **Does not cover**: rows not in the account's list, which are saved by name (the hold row, reversal records, the loaded rows of recent history); refreshing an object already in memory when it is read again. Whether a locking read refreshes such an object was not established.

## 8. Row numbers

- **Covers**: identity of rows (component-2); order of rows of one day (component-13); the fee found one number above its withdrawal (component-76); the highest number in component-77 and component-78.
- **Promises**: a unique number for each inserted row, given at insert. Source: identity columns of the database; the generation setting of the records.
- **Does not cover**: numbers without gaps, numbers in commit order, or a fee numbered directly after its withdrawal. A comment in the undo step says the order of the two is not guaranteed. On clustered MySQL or MariaDB set-ups numbers may step by more than one.

## 9. The time a row was first saved

- **Covers**: order of rows of the same date (component-13, component-72).
- **Promises**: the application server's time at first save, in UTC, to microseconds where the column keeps them; rows not yet saved have none and are placed last. Source: auditing support of the framework and the comparison used for sorting.
- **Does not cover**: a clock set back; clocks of several servers that differ; older rows with only the former, less precise time; equal times, for which the row number decides. The time of day a user gives is not used for the order.

## 10. The business date and the organization's time zone

- **Covers**: "today" in all date checks, the end of a replay, dates of release rows, waivers, interbank rows, inactivity steps and due charges (component-13, component-22 to component-50).
- **Promises**: one calendar date per organization, either the date of its time zone or a separately kept business date when that is switched on. Source: the project's date helper and business-date setting.
- **Does not cover**: the date staying the same between two reads in one operation; the business date being moved on time.

## 11. Settings hold still while they matter

- **Covers**: the choice between whole and recent history, extra days, reversal records and forced withdrawal (component-11, component-12, component-70).
- **Promises**: a stored value for each name, with the installation values given in component-11. Source: seed data of the project; read through the settings service at each use.
- **Does not cover**: a change between two reads in one operation; what totals, rows and fees written under one choice mean when read under the other.

## 12. The stored balance used as an opening balance

- **Covers**: recent history with extra days (component-72, component-77) and the interest run over recent history (component-46).
- **Promises**: only that the value was written on that row by an earlier replay, hold, release, accrual or interest run. Source: the code that writes it.
- **Does not cover**: later changes to rows on or before that date; a day without a live row, for which zero is taken; the setting without extra days, for which zero is taken whenever interest was posted before.

## 13. Totals carried over without being worked out again

- **Covers**: fee and penalty totals after recent-history refreshes (component-16, component-17), the interest, overdraft-interest and tax totals in the interest run (component-46), both hold totals in every replay (component-6, component-7), and the stored book balance in hold, release, available-balance checks and reading (component-9, component-32, component-33, component-41, component-56).
- **Promises**: the value left by the last completed operation. Source: the summary and hold fields of the account.
- **Does not cover**: agreement with the rows; nothing in these steps compares them. Undoing or reversing a hold row does not change the hold total (component-34, component-35).

## 14. Unique external identifiers, account numbers and request keys

- **Covers**: component-1, component-2, component-68, and the interbank lookup by external identifier (component-73).
- **Promises**: a second record with the same value is refused at insert. Source: unique constraints in the schema.
- **Does not cover**: empty identifiers, which may repeat; the interbank transfer code, which is kept in payment details without a unique constraint and is checked only by looking (component-80).

## 15. Random group references

- **Covers**: component-34 to component-36, component-75, component-76.
- **Promises**: practically no two equal values. Source: definition of random UUIDs.
- **Does not cover**: enforced uniqueness, since the unique constraint was dropped on all three databases; rows without a reference; references brought in by other means. The group lookup is not limited to one account.

## 16. The caller opens the transaction

- **Covers**: undo, reversal, correction, close, charge payment, stopping a charge, block and unblock, and undo of a transfer, whose methods open none themselves (component-26, component-31, component-34 to component-36, component-39, component-48, component-51); inactivity steps (component-49); posting steps called from transfers and loans (component-37, component-38).
- **Promises**: the request handlers of savings operations and the scheduled step open one. Source: annotations on the handlers and the step configuration.
- **Does not cover**: a direct call from code that has none.

## 17. Repeating after a conflict

- **Covers**: component-57 for requests, including interbank ones, and requests sent as one unit; the interest batch.
- **Promises**: up to three attempts, one second apart and doubling, on conflict failures of the listed kinds; each starts a new transaction. Source: the retry settings in the application configuration, which can be changed at installation.
- **Does not cover**: annual-fee, due-charge, accrual and inactivity runs; other failures; requests inside a unit, which are not repeated singly.

## 18. The scheduler starts a run once

- **Covers**: component-27, component-28, component-40, component-46, component-47, component-49, component-63.
- **Promises**: the run's record is locked, and a run marked as running is not started again; standing instructions are also claimed per date. Source: the scheduler's start check; the claim record of standing instructions.
- **Does not cover**: a mark left or cleared by hand after a crash; a failure of the start check itself after its attempts, for which the code answers "go on"; two different runs at the same time.

## 19. Services called in the same transaction

- **Covers**: accounting entries, transfer links, notes and events in component-20; loan entries in component-38, component-39 and component-52.
- **Promises**: they write in the caller's transaction and fail it when they fail. Source: the calls as read; the inside of accounting and loan services was not followed.
- **Does not cover**: delivery of events to outside systems.

## 20. Amounts and rounding

- **Covers**: every sum in component-13 to component-19.
- **Promises**: exact decimal arithmetic; amounts of an account are rounded to its currency's decimal places and multiple by the organization's rounding rule; six decimals are stored. Source: the money type, the column definitions and the rounding setting.
- **Does not cover**: a change of the currency's places, multiple or rounding rule after rows were written.

## 21. No other writers

- **Covers**: everything held in component-1 to component-10.
- **Promises**: nothing states or enforces it. In the application only the persistence layer and the interest run were found to write savings accounts and rows; schema upgrades found add or rename columns and do not rewrite balances.
- **Does not cover**: direct database changes, restores, data moves from another system and reports or plug-ins with write access. None of these raise the counter unless they do so themselves.

## 22. No close-of-business lock

- **Covers**: nothing. Code for locking savings accounts during a close-of-business run is present.
- **Promises**: none in effect; no savings operation or run was found that takes or checks that lock.
- **Does not cover**: all operations of component-21 to component-55.

## 23. Callers' values and rights

- **Covers**: account, row, charge and transfer numbers, dates and amounts in component-21 to component-55.
- **Promises**: requests by users are checked for permission, form and, for most, that the account's office is within the user's. Source: request handlers, validators and the office check when an account is read.
- **Does not cover**: calls from loans, guarantees, transfers, dividends and scheduled runs, which read accounts without the office check; the exception from the balance walk that a caller asks for (component-18, component-38, component-48).
