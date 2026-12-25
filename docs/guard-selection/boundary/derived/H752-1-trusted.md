# What the code relies on for interest postings

Item numbers are those of `specs/packages/component.md`.
Sources marked "general definition" are the documented behavior of the product as generally known; the product's own documents were not opened, since only the project folder was read.
"Account operations" are those of component-49.

## 1. Database transactions (all or nothing)

- **Covers**: the one saved step of every account operation (component-15, 16, 21 to 34), of each group of the scheduled run (component-20) and of the claim of the job (component-17).
- **Promises**: all changes made in the step are kept together or none is, and a kept change survives a stop. Source: general definition of MariaDB and MySQL (InnoDB tables) and of PostgreSQL; the project marks the request handlers and the group's save as transactional, the group's save to be undone on any exception.
- **Does not cover**:
  - anything across steps: one group and the next, one account of a job and the next, the job's claim and the work of the job;
  - messages to other systems and hooks sent after a request;
  - the read of a page (component-18, 43), which is made outside the step that saves the group;
  - the accrual run where it ends by reporting failures: the step is marked transactional without naming that kind of failure as one that undoes it, and the framework's general definition is that such a declared failure does not undo it by itself.
- Two transaction managers are in use, one for account operations and one for the scheduled run's direct statements. Each covers only its own statements.

## 2. Isolation between transactions

- **Covers**: every read of component-38 to 48; the reads and conditional save of component-20; the pairs of component-49 to 53.
- **Promises**, by operation and database:

| Operation | Level asked for | MariaDB, MySQL | PostgreSQL |
| --- | --- | --- | --- |
| account operations | repeatable read, from the connection pool's default in the project's properties, which an environment variable can change | plain reads all show the state at the first read; locking reads and updates act on the newest saved state | reads show the state at the first statement; an update of or lock on a row changed since then fails with a conflict |
| page read of the scheduled run | the same default, one statement by itself | one statement shows one saved state | the same |
| save of a group in the scheduled run | read uncommitted, named in the code | plain reads can show changes not yet saved by others; updates wait for the row and act on its newest saved state | treated as read committed: each statement shows what was saved when it began; an update waits for the row and checks its condition again |

- Source: the project's properties and code for the level; general definition of each database for the meaning. On MariaDB, a server option decides whether a locking read or update after a snapshot fails instead of acting on the newest state; the project turns that option off for its test server only.
- **Does not cover**: two reads in different transactions, such as the page read and the later save; rows that did not exist at the read; the account-operation transaction manager refuses a level other than the default, so no account operation asks for another.

## 3. The account's change number

- **Covers**: the save of the account in every account operation (component-49) and step 3 of component-20.
- **Promises**: a save goes through only where the number held equals the one read, and raises it by one, checked and changed by one update of one row.
  - For account operations: from the persistence framework's version field, general definition; a mismatch is an error that undoes the step.
  - For the scheduled run: from the condition written in the project's own update; a mismatch updates no row, and the account is left out without error.
- **Does not cover**:
  - transactions, charges and ledger entries, which carry no number of their own: the scheduled run updates stored transactions by their number alone, after the account's own check;
  - an account operation that changes transactions but no field of the account itself: whether the framework then checks and raises the number depends on its settings, and the code read does not set it;
  - the read of cutoffs, settings and mappings.

## 4. The count returned by a batch update

- **Covers**: steps 3 and 4 of component-20.
- **Promises**: one count for each account in order, 0 where no row matched. Source: definition of the database connection interface; it also allows a driver to answer "done, count unknown" with a negative number. The code treats only exactly 0 as not saved.
- **Does not cover**: a driver or connection option that rewrites batches and answers "unknown". The project's properties turn on, by default, an option by that name for its connections; what the driver in use then answers for these updates is in the driver's definition, which was not read. The counts of the later updates and additions of the group are not looked at.

## 5. The lock on the account's row

- **Covers**: the first read of posting by request, recalculation, deposits and withdrawals, holds, releases and reversals, and of the transactions they load, only in last-posting mode (component-46, 50).
- **Promises**: from the read to the end of the transaction no other transaction can lock or change the row. Source: general definition of a write lock in each database; asked for in the project's queries. On PostgreSQL the later one, on getting the lock, fails with a conflict where the row was changed after its snapshot; on MariaDB and MySQL it reads the newest state.
- **Does not cover**:
  - every operation while last-posting mode is off;
  - undo, correction, charges, activation, closing, office moves, deposit accounts, dormancy and accruals, in either mode;
  - the scheduled run, whose page read takes no lock;
  - plain reads, which do not wait;
  - new transactions added by an operation that did not lock the account.

## 6. Row waits during a save

- **Covers**: component-49 and 51, where two saves meet on one account.
- **Promises**: the second update of a row waits until the first transaction ends. Source: general definition of all three databases.
- **Does not cover**: a wait that exceeds the server's limit, or a deadlock, which end with an error. Whether that error counts as a conflict to be tried again depends on how the framework translates it.

## 7. Automatic new attempts

- **Covers**: component-37 (requests), the group's save in component-20 and the claim in component-17.
- **Promises**: up to three attempts, with waits of one second and then two, on conflict errors only. Source: the project's properties and annotations.
- **Does not cover**:
  - requests inside an enclosing batch, and account operations run by jobs;
  - the group's save, where the error arises while working out an account or during its statements: these are collected and passed on as another kind of error, so only errors in beginning or completing the transaction are tried again;
  - a fresh read on a new attempt of the group: the attempt works on the accounts already in memory, as the first attempt left them;
  - the claim after three failures, where the fallback lets the run go ahead.

## 8. The job's running mark and the scheduler

- **Covers**: component-10, 17 and 52.
- **Promises**: the record is read under a lock and marked in a transaction of its own, so of two starts one finds the mark. The timetable starts jobs at their times in the installation's time zone, and catches up a missed time on start-up as the project configures. Source: the project's code and delivered data; general definition of the scheduler library.
- **Does not cover**:
  - a start whose claim failed three times;
  - a run still going when a server puts the job on its timetable, at start-up or after the timetable is changed: that clears the mark whether or not a run is going;
  - a server that stopped during a run: the mark stays until that happens;
  - other jobs, and account operations, which do not look at the mark;
  - two servers given the same server number, or a job whose record allows any server: each has its own timetable, and the mark alone keeps their runs apart.

## 9. The worker threads of the scheduled run

- **Covers**: component-18.
- **Promises**: each submitted group is run once, and waiting for all of them returns when they are done. Source: general definition of the platform's executor; sizes from the job's parameters.
- **Does not cover**: waiting stops at the first failed group in order, so groups after it may still be at work when the run goes on to the next page or ends. The queue of pages is shared between the reader and the main thread without a lock.

## 10. The page's selection and order

- **Covers**: component-43.
- **Promises**: accounts with a number above the given one and with active status, not more than the page size. The outer statement orders the result by account, date, entry time and number. Source: the project's query.
- **Does not cover**: which accounts are chosen when more match than fit, since the inner selection names no order; a database's usual order by key is not a promise of its definition. Accounts that become due or active behind the last number read are not taken in this run.

## 11. Order of an account's transactions

- **Covers**: component-12, 13, 14, 39, 40, 42 and 43.
- **Promises**: transactions loaded by date, entry time and number. Source: the order named on the account's list and in the page query.
- **Does not cover**: transactions added in memory, which come at the end of the list until it is read again. Entry times equal to the precision held are ordered by number.

## 12. Generated numbers

- **Covers**: the number of each transaction (component-2, 47).
- **Promises**: unique. Source: the database's identity column.
- **Does not cover**: numbers without gaps, or that the withdrawal fee gets the number one above its withdrawal when other accounts add transactions at the same time; undo and correction look for the fee at that number, and check that it is on the same account and a live withdrawal fee.

## 13. Random references

- **Covers**: component-44, and the reference shared by a request's transactions (component-24).
- **Promises**: a random identifier that is practically never repeated. Source: general definition of a random 128-bit identifier.
- **Does not cover**: uniqueness by the database: the project's change log drops the constraint. References that older data, imports or accruals left empty are not random.

## 14. Unique external identifiers

- **Covers**: component-2, 45.
- **Promises**: a second transaction with the same identifier is refused. Source: a unique constraint in the project's schema.
- **Does not cover**: transactions without one, and those of the scheduled run, which have none.

## 15. Absence of a rule on postings in the database

- **Covers**: component-3.
- **Promises**: nothing. The schema read has indexes but no unique constraint on account, date and kind.
- **Does not cover**: any operation; whether a posting is there already is known only from the transactions each operation has loaded.

## 16. Business date, clock and time zone

- **Covers**: what is due (component-11, 13, 15, 19, 43), the entry date (component-2) and "not in the future" (component-15).
- **Promises**: one business date for the whole of an operation, set from the installation's date record, or else from the clock in the installation's time zone; in a job it is set once at its start and handed to the worker threads. Source: the project's code.
- **Does not cover**: a business date moved back or skipped ahead, a change of the time zone, or clocks that differ between servers. A long run keeps the date it began with.

## 17. Settings, terms and ledger mappings

- **Covers**: component-7, 8, 11, 13, 19, 20, 35, 53.
- **Promises**: the value stored when read. Settings can be answered from a cache, which the server making a change clears for that setting. Source: the project's code.
- **Does not cover**:
  - caches of other servers, unless the cache is shared; its configuration was not read;
  - the same value during a whole run or from one run to the next;
  - postings already held when a dating setting, a rate, a mapping or the financial year changes;
  - the ledger accounts being valid for the use they are mapped to.

## 18. Callers of operations without a step of their own

- **Covers**: undo, reversal, correction, closing, office moves, paying and ending charges, changing withholding, deposit activation, undo, correction and closing, maturity and dormancy (component-23 to 32, 35).
- **Promises**: a transaction opened by the caller. Request handlers of savings operations open one. Source: the project's handlers.
- **Does not cover**: callers that open none. For the maturity and dormancy jobs the enclosing step is that of the job's own framework; how it bounds each account was not followed in full.

## 19. The persistence framework's saves

- **Covers**: all account operations.
- **Promises**: saving the account also saves its new and changed transactions, and loading it gives a list that belongs to this transaction. Source: the mapping in the project; general definition of the persistence standard.
- **Does not cover**: in last-posting mode, the separate list of loaded transactions, which the code saves itself; rows changed by the scheduled run's direct statements while an operation holds the account in memory.

## 20. Users, permissions and one installation at a time

- **Covers**: who can start component-15 to 35, and the user recorded on what is saved.
- **Promises**: an authenticated user with permission for requests, perhaps with approval by a second one, and the system user in jobs; each thread works on one installation's database. Source: the project's command processing and job start.
- **Does not cover**: whether the date or account asked for is the one meant. An approved request runs at approval with the business date of that time.

## 21. No other writers

- **Covers**: every record of component-1 to 10.
- **Promises**: nothing in the project's code or schema enforces it. In the project, accounts and transactions are changed only through the persistence framework and the three statements of the scheduled run's group save.
- **Does not cover**: scripts, reports with write access, data repairs, migrations of an upgrade, and other programs connected to the database. A change made by them that does not raise the change number is not seen by component-49 or component-51.
