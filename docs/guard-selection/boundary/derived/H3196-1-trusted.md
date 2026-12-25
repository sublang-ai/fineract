# What the savings balances rely on

Items are those of the spec package `component`.
"Pivot replay" is a load and replay from the pivot (component-15), chosen when entries before the last interest posting are refused.
"Full replay" is component-14.
The supported databases are PostgreSQL, MySQL and MariaDB.

## 1. Database transactions: all or nothing

- **Covers**: every operation that changes an account (component-23), each payment of the due-charge run by itself (component-33), each group of the interest posting run (component-45), each group of standing instructions (component-53), and the annual fee and inactivity runs as one each (component-34, component-47).
- **Promises**: all writes of one transaction are kept at commit or none is, also after a crash.
  Source: the definition of a transaction in the three databases and, for MySQL and MariaDB, in their InnoDB storage; the transaction service's default rule, which undoes on an unchecked error, and the interest posting's explicit rule, which undoes on any error.
  When an inner step that joined a transaction fails, the service marks the whole transaction to be undone, also where the caller catches the error.
  Source: the transaction service's documentation.
- **Does not cover**:
  - Undo, adjustment, reversal, closing, charge payment by request, making a charge inactive, blocks and the inactivity steps open no transaction themselves; they are in one only because their caller has opened it (entry 14).
  - The record of the request, written in its own transaction before the operation; the failure entry of a standing instruction and the claim of a scheduled run, each written in a transaction of its own.
  - A MySQL or MariaDB table that is not kept in InnoDB.
  - Messages to other systems that listeners send while the operation runs, as far as they do not write in the same transaction; these were not read.

## 2. Database isolation between transactions

- **Covers**: every load of the account, its rows and its charges (component-14, component-15), the lists of the scheduled runs, and all plain reads (component-61).
- **Promises**: the application sets no level on the connections to an institution's database and refuses a level asked for on its main transaction service, so the database's default or the institution's connection parameters hold.

| Database | Default | What a plain read sees | What a read that locks sees |
| --- | --- | --- | --- |
| PostgreSQL | read committed | the last kept state at the start of each statement | the last kept state after any wait |
| MySQL, MariaDB (InnoDB) | repeatable read | the state at the first plain read of the transaction | the last kept state, whatever the earlier plain reads saw |

  Source: the databases' documentation; the application's code for connection pools and transactions.
- **Does not cover**:
  - The project's configuration names a "repeatable read" level, but it is set on the pool for the list of institutions, not on the pools made for each institution.
  - On PostgreSQL the account, its rows and its charges are read by separate statements and can come from different moments.
  - On MySQL and MariaDB a plain read made after a wait, in a transaction that has read before, still shows the earlier state.
  - The writes of the interest posting run ask for "read uncommitted": PostgreSQL treats that as read committed, MySQL and MariaDB do show changes not yet kept. The accounts and rows of that run are read outside that transaction.
  - What an institution's connection parameters say; they are data of the installation.

## 3. Row locks taken on load

- **Covers**: the account and its loaded rows in a pivot replay (component-15); both accounts of a transfer between two savings accounts, in rising order of number (component-50); the rows, not the account, in a waiver with pivot replay (component-35); the row of a standing instruction through its conditional update (component-53); the record of a scheduled run (component-86).
- **Promises**: a second transaction that asks for the same lock, or that writes the row, waits until the first ends.
  Source: "select for update" in the three databases; the persistence standard's pessimistic write lock.
  The locks end with the transaction.
- **Does not cover**:
  - Plain reads, which do not wait. Every full replay loads by plain reads; so do interoperation, guarantor holds, charge payments, undo and adjustment under either setting, and the interest posting run.
  - The hold row that a release reads before it loads the account, and the row that an adjustment reads first.
  - New rows. On PostgreSQL a lock on existing rows does not keep another transaction from adding one; on MySQL and MariaDB under repeatable read a locking range read also locks the gaps it scanned.
  - The rows' own order of locking: only transfers between two savings accounts fix an order for accounts.
  - The time a wait may last: MySQL and MariaDB end it after 50 seconds by default, PostgreSQL has no limit by default. No limit set by the project was found. A deadlock ends one of the transactions in all three.

## 4. Change number on the account

- **Covers**: the conflict check when an account is saved (component-23, component-77, component-78, component-79) and the interest posting run's own comparison (component-45).
- **Promises**: the account is written only where the stored number is the one that was read, and the number then rises by one; otherwise the save fails and the transaction is undone.
  Source: the persistence standard's version attribute; for the run, its own statement and the count of changed records that the database returns.
- **Does not cover**:
  - An operation that changes no value of the account record itself. The persistence layer then neither compares nor raises the number, whatever rows or charges changed.
  - Transaction rows, charges, charge payments, the group saving parent and guarantor hold records, which have no such number.
  - Rows written by the interest posting run, which are found by their number alone once the account's number has been accepted.
  - The time between a check on data read before the account was loaded and that load.

## 5. Uniqueness kept by the database

- **Covers**: internal numbers of accounts and rows, account numbers, external identifiers of accounts and rows (component-1, component-2, component-63, component-64), the request key together with action and target kind (component-87).
- **Promises**: a second record with the same value is refused, also between transactions in progress at once.
  Source: the project's schema definitions.
- **Does not cover**:
  - Absent values, of which all three databases allow many.
  - Reference numbers, on which an earlier uniqueness rule was removed by a later schema change.
  - Transfer codes, release links, original numbers of reversal records and the number of outstanding holds, on which there is no rule.

## 6. Internal numbers and their order

- **Covers**: the last part of the order of rows (component-24); the row with the highest number for the pivot balance (component-73) and for a charge payment (component-74); the latest payment of a repeating charge (component-40); the fee row of an old withdrawal at the next number (component-72); pages by account number (component-45); the order of locks (component-50).
- **Promises**: each new record gets a number not used before, rising as numbers are handed out.
  Source: the auto-increment and identity columns of the databases.
- **Does not cover**:
  - Numbers without gaps, and numbers in the order in which transactions are kept.
  - The order in which rows of one operation get their numbers when they are saved together.
  - On clustered MariaDB or MySQL with several writing servers, numbers that rise across the servers.

## 7. Clocks and dates

- **Covers**: "today" in releases, waivers, due-charge payments, status steps and future-date refusals; the entry date; the creation time used to order rows of one date (component-24); the last change time.
- **Promises**:
  - "Today" is the business date that the application holds for the institution, fixed when the request or run begins; where the business-date feature is off it is the calendar date in the institution's time zone.
  - The creation time is the server's clock in universal time at the moment of saving.
  Source: the application's own date service; the runtime's system clock.
- **Does not cover**:
  - A clock that never goes back or that agrees between servers.
  - Different creation times for rows saved in the same instant or in one group; the internal number then decides.
  - Precision beyond what the database column keeps.
  - A row not saved yet, which has no creation time and is placed last within its date.
  - Rows of the interest posting run, which share the time taken for their account.

## 8. Settings

- **Covers**: the choice of replay (component-13), tolerance days, reversal records, forced withdrawals, back-dated, holiday and working-day refusals (component-12).
- **Promises**: the value is read from the institution's database when asked for.
  The first installation sets: entries before the last posting allowed; tolerance off with 0 days; reversal records off; forced withdrawals off with limit 0.
  Source: the project's initial data and its settings service.
- **Does not cover**:
  - One value for the whole of an operation: a deposit reads the replay setting once to load and again to check the date.
  - A run of the interest posting reads the replay setting once at its start.
  - A change of the setting while operations are in progress, and any adaptation of what is stored after a change.

## 9. Running a request again after a conflict

- **Covers**: single requests that change an account (component-23) and each group of the interest posting run (component-45).
- **Promises**: up to three runs, after one second and then two, for these causes: a conflict on the change number, a lock that could not be had, a deadlock or serialization failure, and, for requests, an equal request still under way. Each run is a new transaction from the start.
  Source: the project's configuration, where every value can be overridden.
- **Does not cover**:
  - Requests inside a batch that is kept as one, where the enclosing transaction is already marked to be undone.
  - The runs for due charges, annual fees, inactivity, dividends, interest transfers and loan charges, which call the operations directly.
  - Any other cause, such as a refused external identifier.
  - In the interest posting run, the accounts in hand: the same accounts as first read are used again.

## 10. The persistence layer

- **Covers**: every load, change and save except the interest posting run and the lists of scheduled runs.
- **Promises**:
  - Within one transaction one stored record is one object in hand, and a change to it is written before the transaction ends even where no step saves it.
  - Rows added to an account are saved with it.
  - No record is taken from a cache shared between transactions.
  - A read that locks refreshes the object in hand from the database.
  Source: the persistence standard; the project's configuration, which turns the shared cache off and drops the objects at commit; for the last point, the persistence library's documentation.
- **Does not cover**:
  - Writes by direct statements in the same transaction, which objects in hand do not show.
  - A plain read of a record already in hand, which gives the object as it stands, not the stored state.
  - The order in which new rows are written.

## 11. Numbers and rounding

- **Covers**: amounts, running balances, totals and hold totals (component-2, component-6, component-16, component-18, component-20).
- **Promises**: decimal arithmetic without binary error; each amount is rounded to the currency's decimals with the institution's rounding mode; the database keeps six decimals.
  Source: the runtime's decimal numbers; the application's own money type; the schema.
- **Does not cover**:
  - A currency without decimals that has a rounding multiple: each step of an addition is then rounded to that multiple.
  - The savings hold total and the withdrawable amount, which are computed from the plain numbers without that rounding.
  - Amounts written into the database by the interest posting run, which works on its own copies.

## 12. Random reference numbers

- **Covers**: the link between a withdrawal and its fees (component-72), the rows of a bulk reversal (component-71), the lookup of new rows in the interest posting run (component-45).
- **Promises**: two numbers made at different times differ, with a chance of failure too small to count.
  Source: the runtime's random identifiers of version 4.
- **Does not cover**: old rows, hold rows and the rows of requested and due charge payments, which have none; copies made as replacements, reversal records and releases, which repeat the number of their original.

## 13. The scheduler

- **Covers**: that one run of a kind is under way at a time (component-86); the runs of component-30, component-33, component-34, component-45, component-46, component-47, component-53 and component-54.
- **Promises**: before a run starts, its record is locked, and the run is refused where it is marked as running or, by schedule, not yet due. The mark is taken away when the run ends.
  The scheduling library does not start a job on one server while the same job runs there.
  Source: the application's own claim step; the library's setting against concurrent execution.
- **Does not cover**:
  - Where the claim step itself fails three times, the application lets the run start.
  - The mark of a run under way is taken away whenever a server schedules the runs, as at start-up, whether or not a run is under way elsewhere.
  - Two different runs, which are under way together.
  - The lists of due accounts and charges, which are read once at the start and can be out of date when an entry is reached; the due-charge payment reads its charge again.
  - The order in which groups of the interest posting run are worked; they run on several threads.
  - Runs of one kind started by a route that does not pass the claim step; no such route for savings was found, but the search was not complete.

## 14. Callers

- **Covers**: the replay, refresh and balance checks (component-16 to component-22) and every operation made as part of another.
- **Promises**: the code assumes, and does not check, that
  - its caller has a transaction open for undo, adjustment, reversal, closing and the other steps named in entry 1; the request handling opens one;
  - account and rows given to a withdrawal or deposit were loaded for the same replay that the caller names;
  - in a pivot replay the loaded rows and the pivot balance belong together;
  - a transfer that belongs to an existing transfer record supplies the accounts through that record.
  Source: the code of the callers that were read; there is no written contract.
- **Does not cover**:
  - Interoperation, client transfers, loan operations and transfers made by runs, which hand over accounts loaded by plain reads.
  - A part payment of a standing instruction, whose paying account is loaded before both accounts are locked.
  - The loan approval refresh (component-60), which refreshes totals from a chosen part of the rows without a replay.

## 15. No other writer

- **Covers**: the savings hold total, the running balances, the totals and the release links, which no operation rebuilds from other records except a replay and refresh for running balances and totals.
- **Promises**: nothing enforces it. The code takes stored values as left by its own operations: the pivot balance is the stored running balance of one row, and the savings hold total is changed by addition and subtraction only.
- **Does not cover**:
  - The interest posting run, which writes accounts and rows by direct statements beside the persistence layer.
  - Operators, reports, migrations and add-ons that write to the database directly; in the project's own schema changes no such change of savings balances was found.
  - Older data, such as rows without a reference number or creation time, which the code accepts by special rules.

## 16. Accounting

- **Covers**: the accounting entries made at the end of each movement (component-23).
- **Promises**: entries are written in the same transaction, and a refusal there, such as a date in a closed accounting period, undoes the movement.
  Source: the application's accounting service.
- **Does not cover**: holds, releases, blocks and the loan approval refresh, which make no accounting entry; whether the entries agree with the totals, which nothing compares.

## 17. The institution in hand

- **Covers**: every read and write.
- **Promises**: the current institution, and with it its database, business date and time zone, is kept for the thread that serves the request; runs that use several threads copy it to each.
  Source: the application's own thread context.
- **Does not cover**: a thread that was started without the copy.
