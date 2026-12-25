# What the code around savings bookings relies on

Items are those of `component.md`.
"Definition" means the published definition of the store, the transaction framework or the persistence layer; it was not read here, because only the project was open, and is stated from general knowledge.
"Project" means the project's own code, schema or configuration.
The store is MySQL, MariaDB or PostgreSQL.

## Storage

### 1. One unit is kept whole or not at all

- **Covers**: every operation of component-19 to component-46; the unit of component-12; a slice of component-23; movements, totals and entries together (component-15, component-16).
- **Promises**: changes made in one transaction are all kept at commit, survive a crash after it, or are all undone. Source: definition of the three stores. The work inside a request or a scheduled step joins one transaction. Source: definition of the framework's default joining, and the project's transaction marks on request handlers and services.
- **Does not cover**:
  - The record of the request and of its result, each kept in a transaction of its own (component-12, steps 1 and 5).
  - The interest posting for all accounts as a whole: each slice is its own unit, and the run ends as finished when slices fail (component-22).
  - Maintenance of organization activity mappings and running balances, which carry no transaction mark of their own (component-43, component-47); as a request, the handler's transaction covers the first. The running balance job runs in its step's transaction; whether that also holds for a person's request was not followed.

### 2. A failure inside a joined unit undoes the whole unit

- **Covers**: scheduled runs that go through accounts one by one and catch each account's failure (component-28, component-33, component-34, component-37).
- **Promises**: once joined work ends in an unchecked failure, the enclosing transaction can only be undone, even where the caller catches the failure. Source: definition of the framework's default; the project's transaction manager does not change it.
- **Does not cover**: work that fails before any marked method is left with a failure; work with no transaction mark of its own; the slices of the interest posting.

### 3. What one unit sees of others (isolation)

- **Covers**: every read before a write: accounts and movements (component-49, component-50), mappings (component-51 to component-53), transfers (component-54), closures (component-55), product rule (component-67).
- **Promises**: no level is set for tenants' connections by the project, so the store's default holds. Source: project configuration (a level is set only for the pool that lists tenants) and definition:

  | Store | Default | Promise |
  | --- | --- | --- |
  | MySQL, MariaDB | repeatable read | plain reads of one unit see the state as of its first read; reads that claim a row, and writes, see the latest kept state |
  | PostgreSQL | read committed | each statement sees what was kept when it began, so two reads in one unit can differ |

  The recording of requests asks for repeatable read on all three. Source: project.
- **Does not cover**:
  - A read followed by a later write on what was read: neither default keeps another unit from changing it in between.
  - Changes made by others after the snapshot on MySQL and MariaDB: a closure or mapping added since is not seen by a plain read.
  - The slice unit of component-23, which asks for read uncommitted: MySQL and MariaDB then show changes not yet kept; PostgreSQL treats it as read committed. The pages it works on were read outside that unit.

### 4. The account's edition number

- **Covers**: every account work that saves a change to an account (component-19 to component-21, component-25 to component-41); component-62 and component-63.
- **Promises**: a save changes the account only if its edition is still the one read, and raises it by one; else the save fails. Source: definition of version checking in the persistence layer; the project marks a version on the account.
- **Does not cover**:
  - The interest posting for all accounts, which writes totals and movements directly by number, neither comparing nor raising the edition (component-23, component-64).
  - Movements, mappings, transfers, closures and entries, which carry no edition.
  - An operation that changes a movement but nothing of the account.
  - Changes to the product, mappings, closures or settings during account work.

### 5. Exclusive claim on rows

- **Covers**: component-49 and component-61: account row, and the movements read, when the backdating limit is on, for an ordinary deposit, withdrawal, interest posting for one account, interest calculation, reversal, hold and release; for a waiver the movements only.
- **Promises**: until the claiming unit ends, no other unit can claim or write those rows; it waits, or fails at the store's waiting limit. Source: definition of the exclusive row lock; the project asks for it in the claiming reads.
- **Does not cover**: plain reads, which do not wait; new movements of the same account on PostgreSQL and in general; operations that never claim (transfers, undoing, correction, closing, activation, charge payment, deposit accounts, dividends, dormancy, client transfer, outside payments); the reads of the interest posting for all accounts; everything while the limit is off.

### 6. Writes to one row wait for each other, and deadlocks end

- **Covers**: component-62, component-63, component-64.
- **Promises**: a write to a row changed by a unit still open waits for its end; where units wait for each other in a circle, the store ends one with a failure. Source: definition of the three stores.
- **Does not cover**: which of them is ended, and in what order waiting units go on.

### 7. A save writes only the values that changed

- **Covers**: account work saving accounts and movements (component-62, component-64).
- **Promises**: for a record read and then changed, only changed values are written. Source: definition of the persistence layer's default; no project setting changes it was found.
- **Does not cover**: the interest posting for all accounts, which writes all totals of the account and the listed values of every movement it read, changed or not.

### 8. No shared copy of records between units

- **Covers**: every read by account work after the interest posting's direct writes.
- **Promises**: records are read from the store anew in each unit. Source: project configuration (sharing between units is off).
- **Does not cover**: records already read within the same unit; settings, whose caching was not followed in full.

### 9. Unique values and references kept by the store

- **Covers**: component-5, component-9, component-44, component-46, component-12, component-69, component-70, component-73.
- **Promises**: the store refuses a second organization activity of one kind; a second closure with the same office and date; a second request with the same action, subject and key; an entry, organization activity or product mapping that names a GL account, movement or payment type that is absent, and the removal of one so named, as far as the schema has a reference. Source: project schema.
- **Does not cover**:
  - Account mappings: the schema has no uniqueness on product, kind, name and payment type, although the code's own description of the record states one; and no reference from a mapping to its GL account.
  - Entries: no uniqueness by movement, account or side.
  - Movements: no uniqueness of the reference.
  - Transfers: no uniqueness by movement was found.

### 10. Numbers given by the store

- **Covers**: component-2, component-7, component-15, component-57 (a movement is new when its number is not in the note), the S text of entries.
- **Promises**: each new record gets a number no other record of its kind has. Source: definition; the project asks the store for identity numbers.
- **Does not cover**: numbers without gaps or in order of time. The code takes a withdrawal's fee to have the next number (component-50); the definition does not promise this when other movements are added at the same time.

### 11. Order of records returned

- **Covers**: component-13 and component-14 (sorted by the application itself), component-58, component-59, component-60.
- **Promises**: only what a stated order gives. Source: definition.
- **Does not cover**: which accounts fall in a page, as the page is cut with no stated order while the next page starts after the last number read; which mapping comes first when several match in component-59.

### 12. A search for one record finds at most one

- **Covers**: component-51, component-52, component-53, component-55, component-49.
- **Promises**: such a search returns nothing for no match, the record for one, and fails for more than one. Source: definition of the repository layer.
- **Does not cover**: component-59, a direct query that keeps the first row's values; the search by reference in component-26 and component-60.

### 13. Precision of amounts

- **Covers**: amounts and overdrawn parts of movements and entries.
- **Promises**: amounts are held with 19 digits, 6 of them decimals. Source: project schema.
- **Does not cover**: agreement with the currency's decimal places, which the application gives by its own rounding for interest and not for amounts sent in.

## Runtime and other mechanisms

### 14. Random references

- **Covers**: component-23 steps 5 and 7, component-60; the references of deposits and withdrawals.
- **Promises**: a freshly drawn 122-bit random value is, for practical purposes, different from all others. Source: definition of random identifiers.
- **Does not cover**: references copied to a replacement movement, or shared on purpose by movements of one request; uniqueness, which nothing in the store enforces.

### 15. Clock and business day

- **Covers**: today in component-14, component-19, component-21; yesterday in component-22 and component-58; the entry day; ordering by creation time in component-2.
- **Promises**: the day set for the organization at the start of the request or run, either a held business day or the calendar day in its time zone. Source: project.
- **Does not cover**: agreement between machines; creation times that never go back or never coincide; a change of day during a run.

### 16. One run at a time

- **Covers**: component-65; all scheduled runs, including the interest posting for all accounts.
- **Promises**: the mark is read and set under an exclusive claim, so one starter at a time sees it unset; the scheduler does not run one job twice at once in one process. Source: project and definition of the scheduler.
- **Does not cover**:
  - A start allowed when taking the mark fails after three tries: the run then goes ahead.
  - A mark cleared by scheduling afresh while a run is going on in another process; how start-up treats a mark left by a stopped process was not followed in full.
  - Different runs, and requests, on the same accounts.
  - Two reads of the same page inside one run (component-66).

### 17. Threads and the waiting line inside the interest posting

- **Covers**: component-22 steps 3 to 5.
- **Promises**: work handed to the pool runs, and the run waits for each piece and learns of its failure. Source: definition of the runtime's thread pool.
- **Does not cover**: the waiting line of pages, which is a plain in-memory queue used by two threads at once and whose definition makes no promise for that; it does not keep the same page from being added twice; what was in it is lost when the process stops. On the first failure found, the wait stops and later pieces are not waited for.

### 18. Repeating refused requests

- **Covers**: component-12 step 4, component-62.
- **Promises**: a request that ends in a failure of concurrent change, or meets the same key in progress, is carried out again, three tries in all, with a wait of one second that doubles. Source: project configuration; each value can be set at deployment.
- **Does not cover**: scheduled runs of account work; the slice of component-23, whose own repeat setting covers the working out of one account and not its writes; steps called inside another unit.

### 19. The request key

- **Covers**: component-12 step 1, component-73.
- **Promises**: a second request with the same action, subject kind and key is not carried out. Source: project schema and code.
- **Does not cover**: a sender that repeats a request with another key or none, for which a fresh key is made; scheduled runs; outside payments beyond their own code (component-40).

## Callers

### 20. The caller's note of movements already held

- **Covers**: component-15, component-57; this is all that keeps a held movement from being booked again.
- **Promises**: nothing by itself; booking takes every movement handed over. Source: project (booking reads no earlier entries).
- **Does not cover**: operations that call another which books and then hand over by their own earlier note (component-32 step 5, component-33 step 4); interest calculation, which saves without handing over (component-41); a movement that is new and reversed within one unit, handed over once, as reversed.

### 21. The caller's word that work is an account transfer

- **Covers**: component-15 step 3, component-17, component-35, component-36.
- **Promises**: that the operation making a transfer says so, since the transfer record is held only after booking. Source: project.
- **Does not cover**: which movement of a handing-over is the transfer: the word applies to all of them, and so does one found by search to every later movement. The order of movements handed over by ordinary accounts is that of the account's list in memory.

### 22. Rights and approval

- **Covers**: component-12 step 3; every operation started by a person.
- **Promises**: the caller is signed in and holds the permission for the action. Source: project's request handling, not followed in detail.
- **Does not cover**: scheduled runs, which act as a system user.

### 23. Outside programs

- **Covers**: component-40, component-19, component-20.
- **Promises**: that the outside payment system uses a different code for each payment and asks for a hold before it commits a payment out. Source: project; no agreement with the outside system is in the project.
- **Does not cover**: two commits of one code at the same time, of which each reads before either is kept; those meet at the account's edition only.

## Set-up data

### 24. Every accounting name needed is mapped once

- **Covers**: component-16 step 4, component-51, component-52, component-22 step 2.
- **Promises**: a product created, or changed to another rule, with cash or accrual has the required general mappings, checked for type. Source: project's checks at product set-up.
- **Does not cover**: two changes of one product at once; a payment type named twice when mappings are first created; products set up by any other means; the organization's activity mappings, which are not required for a product and can be removed; fixed and recurring deposits, for which overdraft control, income from interest and losses written off are not set up.

### 25. A code means one accounting name

- **Covers**: component-51 (search with the kind of product), component-59 (search without it).
- **Promises**: within savings each code has one name. Source: project.
- **Does not cover**: between kinds of product: the codes for savings control and interest on savings also stand for a loan's portfolio and interest accounts, and product numbers of different kinds may be equal.

### 26. The GL account mapped stays what it was

- **Covers**: component-16, component-23 step 8.
- **Promises**: the type was right when the mapping was made. Source: project's checks.
- **Does not cover**: a later change of the GL account's type or use (component-44); payment type mappings at creation; disabling while only an organization activity names it.

### 27. Held movements and balances are right

- **Covers**: component-13, component-14, component-24: the balance before the history read under the backdating limit, the movements' amounts, dates and reversed marks; component-16 for the overdrawn part of a reversed movement.
- **Promises**: that earlier operations left them so. Source: project only.
- **Does not cover**: values written over by the interest posting for all accounts from an earlier reading (component-64); its treatment of held reversal records (component-24).

### 28. The product's accounting rule

- **Covers**: component-15, component-67.
- **Promises**: the rule is as read with the account's product in the unit. Source: project.
- **Does not cover**: component-23, which does not read it; a change of the rule while accounts exist.

### 29. Settings

- **Covers**: component-11, component-49, component-14, component-22.
- **Promises**: each has one value for the organization, read when an operation needs it. Source: project.
- **Does not cover**: the same value for operations running at once: while the backdating limit is being switched on, one operation may claim the account and another not.

## Absence of others

### 30. No other writers

- **Covers**: everything held.
- **Promises**: nothing. In the project, movements are written by account work and by the interest posting for all accounts; savings entries are added by booking and by that posting, and running balances are written by the running balance run. Source: search of the project.
- **Does not cover**: ad hoc queries that a person with the right may set up to fill a table named in the query, run by a schedule; direct changes to the store; earlier or later versions of the application working on the same store; restoring a copy of the store.
