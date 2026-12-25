# What is trusted for interest postings on savings accounts

Item numbers refer to `specs/packages/component.md`.
Sources marked "public definition" are the product's published documentation as known, not opened during this work; every other source is in the project.
The project names two supported databases: MariaDB 12.2 or later and PostgreSQL 18.0 or later.

## Storage

### T1. A unit of storage is all or nothing

- **Covers**: component-11 steps 1 to 5; component-16 as a whole, once per group; component-19 to component-32; the marking of the job in component-13.
- **Promises**: either every change made in the transaction is kept or none is, and kept changes survive a restart. Source: public definition of both databases for ordinary transactional tables (on MariaDB, InnoDB tables with its default flush setting).
- **Does not cover**: work across groups or pages of the job, each of which is its own transaction; the job's reading in component-14, done before the group's transaction; the first record of a request, a stored failure and the job's own run records, each stored in a transaction of its own; messages sent outside the database.

### T2. Isolation between transactions

- **Covers**: every reading and writing of accounts and entries in component-10 to component-32, and the pairs in component-40 to component-44.
- **Promises**, by variant:

| Work | PostgreSQL | MariaDB |
| --- | --- | --- |
| Account operations (no level is set on the tenant's connections, so the server's default holds) | read committed: each statement sees what was committed when it began | repeatable read: plain reads see one snapshot taken at the first read; locking reads and updates act on the latest committed row |
| Writing of a job group (asks for read uncommitted) | treated as read committed | plain reads may see uncommitted rows |
| All-or-nothing batch of requests (asks for repeatable read) | one snapshot; updating a row changed since then fails | as repeatable read above |
| Marking the job as running (asks for read committed) | read committed | read committed |

  Source: the project's tenant connection setup and transaction settings; the levels' meaning from the public definition of each database.
- **Does not cover**: two transactions that both read and then both write without a lock or a version check; none of these levels keeps one from acting on what the other has since changed. The repeatable-read setting in the project's configuration file is for the connection to the list of tenants, not for a tenant's data. A server whose default level was changed gives other promises.

### T3. MariaDB runs with snapshot checking off

- **Covers**: the version check and the job's updates on MariaDB in component-11, component-16, component-40 and component-41.
- **Promises**: an update of a row changed since the transaction's snapshot goes on against the latest row instead of failing. Source: the project's MariaDB container configuration, the README's start command and the Kubernetes file set the option off; public definition of the option.
- **Does not cover**: a MariaDB server set up otherwise, where the option is on by default and such an update fails with an error. PostgreSQL has no such option. The application does not check it.

### T4. A row being updated is held until its transaction ends

- **Covers**: component-40 and component-41, where both write at once; component-13; component-44, last bullet.
- **Promises**: a second update or locking read of the same row waits for the first transaction to end, up to the server's lock wait time; a deadlock ends one of the two with an error. Source: public definition of both databases. The wait is limited by default on MariaDB (50 seconds) and not on PostgreSQL.
- **Does not cover**: plain reads, which do not wait; the adding of new entries, which waits for no other new entry.

### T5. Row lock on the account and its entries

- **Covers**: in limited history only, step 1 of component-11, and calculation, deposit, withdrawal, yearly fee, reversal, hold and release (component-40). A charge waiver locks the entries it reads, not the account.
- **Promises**: from the locking read until the transaction ends, no other transaction can update, delete or lock those rows. Source: the write-lock mode on the account and entry readings; public definition of the mode and of select for update.
- **Does not cover**: the default mode, whole history, where nothing is locked; undoing, changing a movement, charge payment, activation, closing, client move, inactivity, accrual and all fixed and recurring deposit operations; the interest job's reading and writing; entries added later, since locked rows do not hold back new ones (on MariaDB at repeatable read, gaps in the index searched are held as well).

### T6. Version number of the account

- **Covers**: the storing of the account in component-11 step 4 and in component-19 to component-32.
- **Promises**: the account row is updated only where its version is the one read, and the version then rises by one; otherwise the store fails and the transaction is undone. Source: the version field of the account and the public definition of optimistic locking in Jakarta Persistence.
- **Does not cover**: the interest job, which overwrites the account by identifier and neither compares nor raises the version (component-16 step 1); entries, which have no version; an operation that changes no field of the account row; statements run directly on the database.

### T7. Constraints of the tables

- **Covers**: component-1, component-2, component-33, component-37, component-45.
- **Promises**: an identifier names one row; an account number and an external identifier each name at most one account; an entry always belongs to an existing account and branch and has a kind, date, amount and reversed mark. Source: the project's database change files.
- **Does not cover**: any uniqueness of account, date and kind among entries, or of an entry's reference: an earlier unique constraint on the reference is dropped by a later change file on both databases. No constraint ties a tax entry to its posting, a manual mark to a request, or the stored totals and posted-till date to the entries. No constraint limits a product and purpose to one accounting account.

### T8. Generated identifiers

- **Covers**: the last tie-break in component-34; the fee found one above its withdrawal in component-37; paging by identifier in component-14.
- **Promises**: each new row gets an identifier not used before in that table. Source: auto-increment columns in the change files; public definition of both databases.
- **Does not cover**: identifiers without gaps, or a withdrawal and its fee being next to each other when other entries are added at the same time; the order of identifiers matching the order in which transactions end.

### T9. Order and size of a page

- **Covers**: component-14 steps 1, 2 and 5.
- **Promises**: at most the asked number of active accounts above the given identifier, and the joined rows ordered by account, date, time made and identifier. Source: the job's reading statement.
- **Does not cover**: which accounts are taken: the inner selection has a limit and no order, and both databases leave the choice open in that case. A page whose accounts are all filtered out is empty in the same way as a page after the last account.

### T10. The mapping layer's view of an account

- **Covers**: component-10 and component-11, component-19 to component-32.
- **Promises**: within one transaction an account and its entries are the same objects wherever they are read, entries come in order of date, time made and identifier, and changed fields are written when the transaction is flushed. Source: the order declared on the account's entries; public definition of Jakarta Persistence.
- **Does not cover**: the job's reading and writing, which go to the database directly and past this layer. Whether objects are cached between transactions was not followed.

## Job control

### T11. The currently-running mark

- **Covers**: component-13, component-18, component-42.
- **Promises**: while the mark is set, a start through the scheduler, by schedule or by an operator, is not carried out; two starts at once are decided in turn by the row lock on the schedule record. Source: the check before each job, the locking reading of the record, and a scheduler set not to run one job twice at once within a process.
- **Does not cover**: the restart of unfinished runs at start-up, which calls the batch engine directly; the time after a node start-up or a rescheduling has cleared the mark; every operation other than this job, the accrual and maturity jobs and people's requests included.

### T12. The batch engine's run records

- **Covers**: component-18, component-42.
- **Promises**: each start gets a new run number and so a new run; a run recorded as started and never ended can be found and restarted. Source: the run-number rule in the job's definition, the project's search for unfinished runs, and the public definition of Spring Batch.
- **Does not cover**: whether an unfinished run is dead or still working on another node; how far it got: the job stores no position, so a restart begins from the first account.

### T13. The workers and the queue of pages

- **Covers**: component-14 steps 3 to 5, component-15, component-17.
- **Promises**: each group handed to the pool is run once and its result or error is given back to the one waiting. Source: public definition of the Java executor and of Spring's thread pool; worker count from the job's parameters.
- **Does not cover**: waiting for every group: waiting stops at the first failure while the other groups go on. The queue of pages is an unsynchronized in-memory queue used by the reading worker and the main thread; a page in it is lost when the process ends.

### T14. The scheduler and its nodes

- **Covers**: component-13.
- **Promises**: the job is started at its times in the tenant's time zone on the node whose number matches the record, or on any batch-manager node where the number is 0. Source: the seeded record (daily at midnight, node 1), the node setting and the public definition of Quartz.
- **Does not cover**: a start while no such node is up; two nodes given the same number.

## Time and calculation

### T15. Today's date

- **Covers**: component-5, component-11, component-12, component-14, component-15, component-19 to component-32.
- **Promises**: the stored business date where that feature is on, otherwise the server clock's date in the tenant's time zone, read once for a request or a job run. Source: the business date service and the seeded settings.
- **Does not cover**: a clock or business date that moves back or skips days; a request or run that goes on past midnight, which keeps its first date.

### T16. Time stamps of entries

- **Covers**: the second tie-break in component-34 and the order in component-10.
- **Promises**: the time an entry was made, taken from the clock of the node that made it. Source: the audit fields.
- **Does not cover**: clocks that differ between nodes; entries made in one operation, which can share a time.

### T17. Random references

- **Covers**: component-16 step 2 and component-38.
- **Promises**: a random 122-bit value, with a repeat so unlikely as to be left out of account. Source: public definition of random UUIDs in Java.
- **Does not cover**: a check that the reference is new: neither the code nor a constraint makes one.

### T18. Decimal amounts and rounding

- **Covers**: component-8, component-9 and the comparison of amounts in component-10.
- **Promises**: exact decimal amounts stored with six decimal places; interest rounded to the currency's places by the organization's rounding setting. Source: the column definitions and the money settings.
- **Does not cover**: the same intermediate precision in every operation: posting on request, posting by the job and changing a movement work with 10 digits, a deposit, withdrawal, charge or maturity with 16, calculating, undoing and reversing with 15.

### T19. Settings

- **Covers**: component-3, component-5, component-6, component-9, component-19, component-44.
- **Promises**: one current value for each named setting, as seeded: posting on the day after the period, limited history off, open days off, reversal records off. Source: the project's seed data.
- **Does not cover**: a setting staying the same between two runs, or during one: no operation locks or records the value it used.

## Callers and other writers

### T20. Retrying of requests

- **Covers**: the later operation in component-40; component-11 when refused by T6 or a deadlock.
- **Promises**: up to three tries in all, after 1 and then 2 seconds, each from the beginning with a new reading, for storage conflicts only. Source: the retry settings in the project's configuration file.
- **Does not cover**: a request inside an all-or-nothing batch, where only the batch is retried; the scheduled jobs, which do not go through it; the job's retry of a calculation, which repeats on the values already read and does not cover the storing of a group.

### T21. Request keys

- **Covers**: component-46.
- **Promises**: at most one stored request for each kind of request and key. Source: the request log and the check before each request.
- **Does not cover**: callers that send no key, for whom a new one is made each time; the same wish sent with another key; the interest job and other scheduled jobs; keys removed when old requests are purged.

### T22. Callers' rights and approval

- **Covers**: component-11, component-13, component-20 to component-32.
- **Promises**: the person or program is signed in and holds the permission for the action, and where the action needs a second person it is run only on approval. Source: the request handling and permission settings.
- **Does not cover**: the job's own work, which runs as a system user; that the state seen by the requester is still so at approval.

### T23. No other writer of accounts and entries

- **Covers**: every item, in particular component-15 to component-17, where stored values are replaced by values worked out from an earlier reading.
- **Promises**: nothing in the project promises this. Within the application, the savings, deposit, transfer and interest-job code are the only writers found.
- **Does not cover**: the operations in component-19 to component-32 beside the job; data repairs, reports and scripts run directly on the database, other programs with access to it, and restored backups.

### T24. Accounting

- **Covers**: component-11 step 5, component-16 step 5, component-39.
- **Promises**: for requests, the accounting lines are stored in the same transaction as the postings, by the product's accounting choice. Source: the accounting service called at the end of each operation.
- **Does not cover**: the job, which writes its own lines and only where two accounts are mapped; closed accounting periods and the detailed rules, which were not followed.
