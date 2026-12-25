# What is trusted around the general ledger entries of savings movements

The items are those of `specs/packages/component.md`. No outside documentation was opened: a promise marked *(published definition)* states what the product or standard is known to define, from memory; every other source is in the project. "Request" is an operation sent through the interface; "run" is a scheduled job.

## 1. The database's units of work

**Covers**
- Every request (component-12), a batch sent as one (component-13), each group of the scheduled interest posting (component-32), and each other run as a whole (component-28, -34, -43, -48, -52): movements, account totals, entries, transfer records and mappings of one unit are kept or undone together.
- The booking joined to the unit of the movement it books (component-17).
- The record of a request, in units of its own before and after (component-12).

**Promises**
- All changes of one unit are kept or none; kept changes last. Source: transactions of MySQL/MariaDB (tables of the InnoDB kind) and PostgreSQL *(published definition)*; the unit is opened by the transaction declarations on the operations and on the handling of a request.
- An operation called within an open unit joins it, and a runtime failure that leaves it marks the whole unit to be undone, even if the caller goes on. Source: the default of the transaction declarations *(published definition of Spring)*; none on these paths asks for a unit of its own except the recording of requests.
- The body of a run executes within one unit opened by the job framework. Source: each job's step is built with the transaction manager; the framework's definition of such a step *(published definition of Spring Batch)*.

**Does not cover**
- The scheduled interest posting's threads: they are outside the run's unit; each group is alone, so a run may be kept in part.
- The pages the scheduled interest posting reads: read before, and outside, the unit that writes them.
- The rows of an imported sheet and the requests of a batch not sent as one: each is a unit alone.
- The record of a request after a stop: it stays as under processing.
- Operations with no transaction declaration of their own (undo, adjustment, reversal, closing, charge payment, office transfer, dormancy, financial-activity mappings): they rely on their caller's unit.
- Tables not of the transactional kind, if an installation has any: nothing read checks it.

## 2. What one unit of work sees of others (isolation)

**Covers**
- The reads of account and movements at the start of an operation (component-14), of mappings, activities, closures and transfer records during a booking (component-17 to -19, -69 to -75), of the latest closure when one is created (component-59), of due items by runs (component-76), and the reads of a group (component-32).

**Promises**

| Where | MySQL / MariaDB | PostgreSQL |
| --- | --- | --- |
| Units with no level given: every operation but those below | the server's default, repeatable read: plain reads show the state at the unit's first read; locking reads and updates act on the latest kept state *(published definition)* | the server's default, read committed: each statement shows what was kept when it began *(published definition)* |
| A group of the scheduled interest posting: read uncommitted | reads may show changes not yet kept | treated as read committed *(published definition)* |
| Recording a request: repeatable read | as named | as named |
| Deciding whether a job may start: read committed | as named | as named |

- That the two defaults differ is stated in the project's comment on the recording of requests.
- The configured level (repeatable read, changeable by an environment variable) belongs to the connection pool of the tenant list. The pool made for each tenant's own database copies address, user, sizes, driver, test query, autocommit and driver properties from the configuration, not the level, so the server's default or the tenant's connection parameters decide.

**Does not cover**
- Two units that each read and then write different records: neither level read here prevents it. Mappings, closures, entries and transfer records are read this way.
- Plain reads take no lock, so a mapping, method or closure may change between the read and the end of the unit.
- An installation whose server or connection parameters set another level.

## 3. The change number of an account

**Covers**
- Every operation that saves account data through the object mapping: component-25 to -30, -34 to -44, -46 to -53, -88, as in component-78.

**Promises**
- On saving a changed account, the change number is compared with the one read and raised; where it differs nothing is saved and the operation fails. Source: the version field on the account; the persistence standard's optimistic locking *(published definition)*, done by the object mapper in use.

**Does not cover**
- The scheduled interest posting (component-32): it writes totals and movements straight by id, neither comparing nor raising the number, before or after an operation that does.
- A unit that changes only movements and no data of the account itself.
- Movements, entries, mappings, activity mappings, closures, GL accounts and transfer records: none has such a number.

## 4. Locks on accounts and movements

**Covers**
- With the limit on backdated movements on: deposit, withdrawal, interest posting and calculation on request, reversal, hold and release lock the account and the movements they load; a charge waiver locks the movements only (component-14).

**Promises**
- Another unit asking for the same lock, or writing the record, waits until the first ends. Source: pessimistic write locks declared on the queries; select-for-update of MySQL/MariaDB and PostgreSQL *(published definition)*.
- Two units that wait for each other: storage ends one with an error *(published definition)*.

**Does not cover**
- Everything while the limit is off, which is the seeded state.
- With the limit on: activation, account transfers and the runs that make them, undo, adjustment, charge payments, closing, dormancy, office transfer, payment-network operations, fixed and recurring deposits, dividends: all read without a lock.
- The scheduled interest posting's read of its pages; its writes wait for a held lock and then write what was computed before.
- Movements dated before the ones loaded, and movements added by others.
- How long a unit waits before it fails: set in the database, not in what was read.

## 5. Uniqueness and references kept by storage

**Covers**
- One mapping for each financial activity (component-5, -58); one closure for an office and date (component-6, -59); one record for a request's action, kind and key (component-11, -87).
- References: entry to GL account, office and movement; mapping to payment type and charge; activity mapping, charge and tax component to GL account; payment detail to payment type; transfer record to movements (component-56, -60, -85, -86).

**Promises**
- A second record with the same unique values is refused, also between units in progress at once; a record still referred to is not deleted. Source: the constraints in the project's schema scripts, the same for both databases.

**Does not cover**
- Product mappings (component-4): the mapping's class declares a unique combination of product, kind, name and payment type, but the schema scripts create no such constraint, so nothing stops a duplicate; and even as declared it has no charge, and an empty payment type would not count as equal *(published definition of unique constraints)*.
- The reference of a product mapping to its GL account: no script creates one.
- Entries (component-3): no constraint on transaction text, movement, side or amount.
- References of movements (component-2): not unique; an earlier unique constraint is dropped by a script.

## 6. Generated ids

**Covers**
- Movement ids as the text and link of entries (component-3, -19), as the test of what is new (component-17), in transfer lookups (component-75), and in ordering movements of equal time (component-15).
- The fee of a withdrawal as the movement with the next id (component-67).

**Promises**
- Each saved record gets an id no other record of its kind has. Source: identity generation declared for all records; auto-increment or identity columns *(published definition)*.
- The id exists once the record is written to the database, before the unit ends *(published definition)*.

**Does not cover**
- That ids of one unit follow each other without gap, or in the order the movements were added: neither database promises the first, and the second depends on the order in which the mapper writes them. component-67 relies on it.
- Movements the scheduled interest posting adds: their ids are read back by reference.

## 7. Random references

**Covers**
- The scheduled interest posting finding the movements it just added (component-32 step 7, -68); a withdrawal and its fees sharing one (component-27); bulk reversal (component-39).

**Promises**
- Two generated references are equal with negligible probability. Source: random identifiers of the runtime *(published definition)*.

**Does not cover**
- Movements with no reference: charge payments on request, annual fees, office transfers, dividends, and interest posted other than by the run.
- The search by reference on any account: it is not limited to the account in hand.

## 8. Clocks and dates

**Covers**
- The business date for future-date checks, due charges, interest periods, "posted till yesterday" and the recorded date (component-26, -31, -34, -59).
- The time recorded, as second key in the order of movements (component-15).

**Promises**
- The business date is one value for a request or a run, taken from the organization's business-date record where that is in use and from the tenant's calendar date otherwise. Source: the project's documentation and code on business dates.
- The recorded time is the server's clock in universal time. Source: the audit fields.

**Does not cover**
- That clocks of several servers agree, that a clock never goes back, or that two movements have different times.
- The movements one group of the scheduled interest posting adds to an account: they share one recorded time, so their id decides.
- The history of standing instructions: its time is the database's own clock.

## 9. Repeating an operation after a conflict

**Covers**
- Requests (component-12); the computation for each account in the scheduled interest posting (component-32); marking a job as running (component-81).

**Promises**
- Up to three attempts, one second and then twice as long apart, on failures named as conflicts between units or changed records. Source: the retry settings in the project's configuration, each changeable by an environment variable.
- A request's repeat begins from its first read. Source: the retry is around the whole handling.

**Does not cover**
- Account transfers, fees, dividends, dormancy and maturity made by runs: no repeat.
- The writes of a group of the scheduled interest posting: the repeat is around the computation, which reads no account again.
- When marking a job fails three times, the fallback answers that the job may start.

## 10. Idempotency keys given by callers

**Covers**
- component-12 and -87.

**Promises**
- The same action, kind of record and key are carried out once. Source: the request record and its unique constraint.

**Does not cover**
- A caller that sends the same operation without a key or with a new one: a key is generated for it.
- Runs, and operations that run inside others.

## 11. One run of a job at a time

**Covers**
- All runs, above all the scheduled interest posting (component-31, -81).

**Promises**
- A job marked as running is not started again. Source: the mark, read and set under a lock on the job's record; the scheduler is also told not to run one job definition twice at once *(published definition of Quartz)*, within one server.
- A job belongs to one server, by the server number in the configuration and in the job's record; number 0 lets any server start it.

**Does not cover**
- The fallback in entry 9.
- A server that starts its schedule while the job still runs elsewhere: it clears the mark.
- Different jobs at once, or a job beside requests.
- A page held twice within one run of the scheduled interest posting.

## 12. The waiting list and threads of the scheduled interest posting

**Covers**
- component-31 steps 2 to 5 and component-32.

**Promises**
- Each group runs once, on one of the configured number of threads. Source: the thread pool *(published definition)*; the job's parameters for threads and batch size, held as job data.

**Does not cover**
- The waiting list is a plain in-memory list with no protection for use by two threads *(published definition)*; the starting thread and one of the pool both read and add to it. It belongs to the job for as long as the server lives.
- The page query limits accounts with an id above the last one, but sets no order for which it takes.
- Results of the threads: failures are logged and not handed to the run.

## 13. The caller's word that a movement is a transfer

**Covers**
- component-18, -20, -21.

**Promises**
- Only the account-transfer operations say so. Source: every caller read; the other callers say no.
- For a movement already in a transfer record, the record is found by its id.

**Does not cover**
- Copies of a transfer's movement, which no record names.
- Movements booked together with a transfer's own: the word applies to the whole booking.
- The scheduled interest posting, which does not ask.

## 14. The overdrawn part kept with the movement

**Covers**
- component-20 to -24: routing goes by the stored part and does not compare it with balances.

**Promises**
- The part was set by the last recomputation of the account in the same operation, or for a reversal by the one that booked it. Source: component-15.

**Does not cover**
- A part changed in place on an account without interest, with no entries.
- Parts the scheduled interest posting writes over from data read earlier.
- Movements dated before those loaded with the limit on: they are not recomputed, and the balance before the first one loaded is taken as kept.

## 15. Mappings complete and of the right category

**Covers**
- component-19, -33, -69 to -73.

**Promises**
- Creating a product, or changing its method, writes a core mapping for each account name that applies, each of the expected category. Source: the checks of the product requests (component-54, -55).
- The mapping of an activity is of the category the activity needs. Source: component-58.

**Does not cover**
- The existence of the liability transfer mapping: it is not asked for when a product is made, and may be deleted at any time.
- Payment-type mappings changed on a product: their GL account's category is not checked.
- Account names of overdraft and escheat for fixed and recurring deposits, which have no core mapping.
- A GL account's category, use or state changed afterwards.
- Loan and share products with the same product id, for the scheduled interest posting (component-73).

## 16. Amounts

**Covers**
- Every split into overdrawn part and rest (component-15, -20 to -24), interest amounts (component-16).

**Promises**
- Movement and entry amounts are kept exactly with six decimal places. Source: the schema scripts.
- Amounts are rounded to the currency's decimal places in the organization's rounding mode. Source: the money type and the rounding setting.

**Does not cover**
- The digits kept while interest is computed: 10, 15, 16 or 19, differing between the operations; the 16-digit ones round halves to even whatever the organization's rounding mode *(published definition)*.
- That tax component amounts add up to the movement: each is written as given.

## 17. Who is acting, and permission

**Covers**
- Requests, and the user written with movements and entries by the scheduled interest posting (component-32).

**Promises**
- An authenticated user is present and was allowed the action. Source: the security layer in front of requests; for runs, the user the job starter sets.

**Does not cover**
- What a permitted user asks for: the choice of accounts, dates and GL accounts is checked only as the items say.

## 18. The payment network and importers

**Covers**
- component-44, -45.

**Promises**
- The network's transfer code names one transfer on an account. Source: the network's caller; nothing in the project defines it further.

**Does not cover**
- The same commit sent twice at once: the search for an earlier one sees kept movements only; the account's change number (entry 3) then decides.
- The same sheet uploaded twice: each row is a new request.

## 19. No other writer

**Covers**
- Everything held: component-1 to -11.

**Promises**
- None: nothing in the project states or enforces it. The code that writes savings movements, their entries and the mappings is that of the items; the only writers that go round the object mapping are the scheduled interest posting and the running-balance run.

**Does not cover**
- Direct changes in the database, schema scripts, reports written as free queries, and other programs with access.
- Extra data tables a person attaches to movements: they refer to a movement and do not change it.
- Modules added to an installation in place of the ones read, which the project's structure allows.

## 20. Fresh reads by the object mapper

**Covers**
- Every read through the object mapping at the start of a unit (component-14, -69 to -75).

**Promises**
- No copy of a record is shared between units: the shared cache is switched off. Source: the persistence settings in the project's code, which an added module may override.

**Does not cover**
- Within one unit, a record already loaded is not read again; in a batch sent as one, or a run, a later operation works on what an earlier one loaded.
- Organization settings: they are read through a separate cache that a person can turn on; the seeded choice is no cache. With a cache on one server only, another server may go on using an earlier value *(published definition of such a cache)*; a change made on the same server clears the value.
