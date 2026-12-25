# What the savings interest code trusts

What the code relies on, for savings transactions and savings accounts, and does not itself establish.
Items are those of `specs/packages/component.md`; a step is a numbered step of an item.
"Definition" is the published meaning of the thing relied on, stated from general knowledge of it and not looked up; "project" is a setting or text in the project folder.
Supported databases: PostgreSQL, and MySQL and MariaDB (InnoDB), which the project's README calls deprecated.

## 1. A database transaction is all or nothing

- **Covers**: component-12, component-13, component-19 to component-31 (one transaction around the operation, its ledger entries and the stored answer of the request); component-14 (its own short transaction); component-17 (one transaction per share, on a separate transaction manager over the same database); component-34 steps 3 and 4 (two separate transactions).
- **Promises**: all changes of the transaction are stored at commit or none is, also when the server or the database stops. Definition of a transaction, the same on PostgreSQL, MySQL and MariaDB with InnoDB. The code marks where one begins and that any exception, or for component-12 to component-31 an unchecked one, undoes it.
- **Does not cover**:
  - Several shares of the scheduled run, or a share and the run's reading: each is its own transaction (component-15, component-17).
  - The time between the scheduled run's reading of an account and the share that stores it: the reading is over before that transaction begins.
  - The stored record of the request as under way or failed, which is written outside the operation's transaction.
  - Requests sent together as one change and the daily runs for charges, inactivity, maturity and accrual, where the unit is the whole batch and not the single account.
  - Notices to other systems, other than those written in the same database.

## 2. What a read sees of others' changes (isolation)

- **Covers**: every read in component-12, component-13 and component-19 to component-31; component-15 (each page is one statement); component-16, in which posted interest numbers are read again; component-17 step 6.
- **Promises**: the code sets no level for a customer database's connections, so the database's default holds.

| Database | On-request operations and the page reading | Storing by the scheduled run ("read uncommitted" asked for) |
| --- | --- | --- |
| PostgreSQL | read committed: each statement sees what was committed when that statement began | treated as read committed |
| MySQL | repeatable read: plain reads see one picture, taken at the first plain read of the transaction; locking reads and updates act on the newest committed row | plain reads may see changes not yet committed |
| MariaDB | as MySQL; the project's container files turn `innodb_snapshot_isolation` off, so an update of a row changed since the picture was taken is not refused for that reason | as MySQL |

  Source: definitions of the databases; project: the connection factory for customer databases, the transaction annotation on the scheduled run's storing, `config/docker/mariadb`, `kubernetes`.
- **Does not cover**:
  - No level listed keeps another operation from adding or changing a transaction between a plain read and the write that follows from it.
  - On PostgreSQL, the account and its transactions are read by separate statements in on-request operations and can come from different moments; in the scheduled run they come from one statement.
  - A database whose default level was changed by its operator, or a MariaDB run without the project's setting. The project setting "repeatable read" applies to the connections of the list of customers and is not copied to customer databases, although comments in the code speak of it as the default there.

## 3. The version number of an account

- **Covers**: component-45, component-47, component-48; storing in component-12, component-13, component-19 to component-32; component-17 step 3.
- **Promises**:
  - For on-request operations, the persistence layer writes a changed account only where the stored version is the one read, raises it by one, and otherwise fails with an optimistic-lock error (definition of the version field in Jakarta Persistence; EclipseLink).
  - For the scheduled run, the code writes the same condition and increase itself, and the database reports how many rows matched. A conditional update of one row is atomic, and waits for another transaction that has changed that row and not ended (definition, all three databases). After the wait, the condition is checked against the row as then committed.
- **Does not cover**:
  - Changes to savings transactions: they carry no version, and storing them alone neither checks nor raises the account's.
  - An operation that ends with none of the account's own parts changed: no check is made at all, although it may add or change transactions.
  - The scheduled run's write-back of the transactions it had read (component-17 step 5), which names each by number only.
  - Settings, ledger mappings, charges, tax groups and the client's status, whose change does not raise the version.
  - A share with nothing new to store, where no comparison is made (component-17 step 2).
  - Updates counted by the database driver: with batch rewriting switched on, as the project's connection settings do for MySQL and MariaDB drivers, the driver may report "success, count unknown" instead of a number; the code compares the count with zero only.

## 4. Exclusive reading of rows

- **Covers**: component-36 second row and component-46 (account, then its transactions); component-24 step 1 for a waiver (transactions only); component-14 step 1 (the scheduled run's record).
- **Promises**: once one transaction holds a row exclusively, another that asks to read it exclusively or to change it waits until the first ends (definition of `SELECT ... FOR UPDATE`, all three databases). A plain read does not wait.
- **Does not cover**:
  - All operations while recent-only reading is off, which is how the system is installed.
  - With it on: posting on deposits, undo, correction, charge payment, activation, closing, maturity, office transfer, accrual, inactivity and account-only changes, and every reading by the scheduled run.
  - Transactions that do not exist yet: the code relies on the account row, not on the transaction rows, to hold back a second exclusive reader. On MySQL and MariaDB under repeatable read a locking range read also holds back inserts into the range; on PostgreSQL it does not.
  - How long a wait lasts: the project sets no limit. Definition: no limit on PostgreSQL by default, about 50 seconds on MySQL and MariaDB. Each database ends one of two transactions that wait for each other, with an error.

## 5. Uniqueness and links kept by the database

- **Covers**: component-1, component-36, component-37, component-41, component-44.
- **Promises**: no two savings transactions with the same number or the same external number, no two accounts with the same number or external number, no two requests with the same action, target kind and key; a transaction belongs to an existing account. Source: the project's schema files; definition of unique, primary and foreign keys, all three databases. Several absent external numbers are allowed.
- **Does not cover**:
  - Account, kind, date and reversed mark of a savings transaction: no constraint names them.
  - The shared reference: its constraint was removed in a later schema file, so it may repeat.
  - The amounts and totals of an account against its transactions.

## 6. Generated numbers and references

- **Covers**: component-1, component-17 steps 4 and 6, component-37 (withdrawal fee), component-38 (order in the list), component-34 step 1.
- **Promises**: the database gives each new transaction a number not used before (definition of identity and auto-increment columns). A random reference (UUID version 4) is not repeated in practice (definition: 122 random bits; the Java runtime's secure generator).
- **Does not cover**:
  - That the numbers follow without gaps, or that a fee stored with a withdrawal gets the very next number: with other transactions stored at the same time, other numbers can come between. The code checks that the next number is a live withdrawal fee of the same account.
  - That number order is commit order.
  - References given by callers or by earlier versions, and the random reference shared on purpose by a withdrawal and its fee.

## 7. The mark that the scheduled run is running, and the scheduler

- **Covers**: component-14, component-43, component-49.
- **Promises**:
  - The mark, read and set under an exclusive reading in its own transaction, lets one starter at a time decide, on any server that shares the database (project's code, on entry 4).
  - The scheduler library (Quartz) does not run a job flagged as not concurrent twice at once within one scheduler instance (definition; the project sets that flag). Its timetables are held in memory by each server.
  - A run belongs to one server where its record names one; as installed it names server 1 (project's data files).
- **Does not cover**:
  - A start after the decision has failed on all tries: the project's fallback answers "go ahead".
  - A mark cleared while a run is under way, when a server starts up or a person changes the timetable.
  - A run started by hand whose job is not known to the regular scheduler: it uses a temporary scheduler, for which only the mark holds.
  - Two servers given the same server number, for which only the mark holds.
  - Any operation other than the scheduled run: no other operation reads the mark.
  - A server that stops partway: the end that clears the mark is then not reached.

## 8. The batch framework and the thread pool

- **Covers**: component-15, component-17, component-18, component-49 (last point).
- **Promises**: the framework (Spring Batch) runs the step once per start and records its end; the pool runs each submitted task once, and a task's failure is given to whoever waits for it (definitions of Spring Batch and the Java executor). The size comes from the job's stored parameters, 10 threads and 100 accounts as installed. Each task gets its own worker object (project's configuration).
- **Does not cover**:
  - Waiting for all tasks: after the first failure seen, the code goes on to the next page without waiting for the rest of that page.
  - A set of threads kept for one run: the run uses the pool given to this job, setting its size at each start.
  - Safe use of the plain queue that the page reader fills in one thread while another looks at it after waiting; the code relies on the wait to order the two.
  - A failed share: the framework is not told, and records the run as finished.

## 9. Which accounts a page holds

- **Covers**: component-15 steps 2 and 5.
- **Promises**: "at most N rows above a number" gives N or fewer matching rows (definition of a row limit). The outer result is in order of account number.
- **Does not cover**: which rows a limit without an order picks: the definition leaves it open on all three databases, while the code goes on from the highest number it got. No statement in the project says that they come in number order.

## 10. The retry mechanism

- **Covers**: component-34 step 5, component-14, component-17, component-45.
- **Promises**: the listed kinds of error lead to another call of the whole operation, up to three in all, after one second and then two (project's application settings; definition of Resilience4j Retry). Each call begins a new transaction and reads anew.
- **Does not cover**:
  - Errors not in the list, among them refusals and the general errors of a stopped database.
  - Requests carried out inside a batch that is one transaction, and operations started by a timetable.
  - The scheduled run's storing: its errors are wrapped in a job error before the retry sees them, and the list names no such error. The copies it works on and its list of results are those of the first call.
  - An account left out because of its version, which is not an error there.
  - An operator's other settings, which can change number, wait and list.

## 11. Request keys

- **Covers**: component-34, component-44, component-50.
- **Promises**: with a key sent by the caller, one held request per action, target kind and key (project's code, on the unique key of entry 5).
- **Does not cover**: requests without a key, each of which gets a new one; the same work asked for with another key or through the other form of the same request; the scheduled run and all other timetabled operations.

## 12. The business date and the clocks

- **Covers**: up-to date in component-11, component-12, component-16; the "future" and "as on" checks of component-12; the "before the business date" selection of component-15; entered-on dates; the start decision of component-14.
- **Promises**: with the business date switched on, the date held in the database, moved by a person or a daily job; otherwise the calendar day of the customer's time zone by the server's clock (project's code and settings). It is read once at the start of a request or a run and then carried along.
- **Does not cover**:
  - That it only moves forward, or by one day at a time.
  - That a request and a run that overlap have the same date.
  - That servers' clocks agree. Time of making, which orders transactions of one day, comes from the clock of the server that made them.

## 13. Settings, products, tax groups and ledger mappings

- **Covers**: component-4, component-5, and every step that names one of them.
- **Promises**: the value held in the database, or a remembered copy: an entry is forgotten on the server where it is changed, and after one minute elsewhere (project's cache settings).
- **Does not cover**:
  - One value during a whole operation or run: most are read when needed; the scheduled run reads recent-only reading once and the others for each account.
  - A value that stays the same between runs: dates of postings already held are not converted when period-end dating changes.
  - Ledger accounts under recent-only reading, which the scheduled run does not read; the ledger's own account column must be filled (project's schema).
  - The seeded description that recommends changing period-end dating only once at the start; nothing enforces it.

## 14. The copy the scheduled run works on

- **Covers**: component-15, component-16, component-17 step 5.
- **Promises**: the page statement gives each account with all transactions it asks for, in order of account, date, time of making and number (project's code; definition of an ordered result).
- **Does not cover**:
  - Parts not asked for: the manual mark, the reversal-entry mark, the interest start date and the tax rates. The code goes on with "no", "no", the activation date and none.
  - Transactions before the interest-posted-until date under recent-only reading, for which the code relies on the running balance and totals held.
  - Anything that changes after the statement, up to the comparison of versions (entry 3).

## 15. Derived values already held

- **Covers**: interest-posted-until date (component-15 step 3, component-36, component-40, back-date check of component-12), running balances and totals under recent-only reading (component-10, component-16), overdraft part (component-10 step 2, component-16 step 2), manual mark (component-9).
- **Promises**: the value the last operation that stored it worked out. No constraint or later check ties it to the transactions; with recent-only reading off, an on-request operation works all of them out again but the manual mark, which it takes as held.
- **Does not cover**: values from an import, an earlier version or a direct change of the database; an interest-posted-until date for an account whose last live posting was reversed, for which the earlier value is kept.

## 16. The persistence layer

- **Covers**: component-10 to component-13, component-19 to component-31.
- **Promises**: within a transaction, one object for each stored record, changes written at the latest at commit, new transactions of an account stored with it, and a list order as asked for when read (definition of Jakarta Persistence and EclipseLink; the project's mappings). The project switches the cache shared between transactions off, so each transaction reads from the database.
- **Does not cover**: records changed by the scheduled run's own statements or by other programs after they were read; the place in the list of transactions added during the operation, which the code sorts anew only in some steps.

## 17. Callers and permissions

- **Covers**: component-12, component-13, component-19 to component-34.
- **Promises**: the caller is signed in and allowed the action (project's request handling, before the operation), and the amounts, dates and external numbers are as the caller means them. Internal callers, such as money transfers, loans, guarantees, dividends and payment switches, pass an account read in the same transaction.
- **Does not cover**: how often or at what time a caller asks; whether an internal caller read the account exclusively, as each reads it in its own way; whether a caller tells the outcome of a request it gave up waiting for.

## 18. Absence of other writers

- **Covers**: all items.
- **Promises**: none stated. The code relies on savings transactions and accounts being changed only by the operations of `component.md`. Within the project folder, statements that write these records outside the persistence layer are those of the scheduled run and of schema upgrades.
- **Does not cover**: schema upgrades at start-up, which change columns and fill new ones while other servers may be running; custom modules, custom jobs and reports with their own statements; a person or program working on the database directly. Such changes raise no version unless they do so themselves.

## 19. Calculation library and rounding

- **Covers**: amounts in component-10, component-11, component-16 and component-27.
- **Promises**: decimal arithmetic without binary rounding, to a stated number of digits (definition of Java's decimal type). The code uses 10 digits for the on-request run, the scheduled run and a correction, and 15 for a reversal, an undo and a calculation, both with the configured rounding; it uses 16 digits, rounding halves to the even neighbour, for deposits, withdrawals, charges, office transfers and maturity.
- **Does not cover**: equal intermediate results between operations that use different numbers of digits; a rounding setting changed between two runs. Amounts are compared after rounding to the account's currency.
