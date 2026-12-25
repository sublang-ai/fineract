# What is trusted: schedule and charge allocations of a re-aged progressive loan

Item numbers are those of the spec package `component`.
Each entry names something the code relies on for what is held and does not itself establish.
"Source" says where the promise comes from: the project's own configuration or code, its documentation, or the general definition of the product, which was not read here and is marked *general definition*.

## 1. The database's transactions

- **Covers**: step 3 of every request (component-11); the all-or-nothing storing of component-13, 16, 17, 28 to 31, 33 and 35; each loan's closing day (component-32); a batch as a whole.
- **Promises**: all changes of one transaction are stored together or not at all, and a transaction that a stop interrupts leaves nothing (*general definition*, all supported databases).
  Isolation is whatever the connection gives: the application refuses to set another isolation for a single transaction.

| Database | Isolation when nothing sets it (*general definition*) | Two transactions that read a loan and then both write it |
| --- | --- | --- |
| PostgreSQL (the default) | read committed: each statement sees what was committed before it began | the second write to the same row waits for the first and then acts on the row as it then is |
| PostgreSQL set to repeatable read | one snapshot for the transaction | the second write to the same row fails with a serialization failure |
| MySQL (supported, deprecated) | repeatable read: plain reads use one snapshot, writes act on the latest committed row | the second write waits and then acts on the latest row, without a failure |
| MariaDB (supported, deprecated) | as MySQL; the project's documentation and configuration switch the stricter snapshot check off (`innodb_snapshot_isolation=OFF`) | as MySQL |

- **Source and what is unclear**: the project's settings name repeatable read as the default for the connection pool, and comments in the job code say that is the level in use.
  The pools built for each tenant's database, where loans are held, do not copy that setting.
  From the code they run at the default of the driver and database unless the tenant's connection parameters, empty by default, say otherwise.
  Which level a deployment has could not be told from the project.
- **Does not cover**: a change stored between the read of a loan and the storing of an operation's own change, at any of these levels, unless both write the same row; rows that one transaction adds while another adds others for the same loan; the steps of component-11 that are stored separately (the closing-day run, the refresh of an outdated saved interest calculation, the request record, the failure); announcements that leave the database.

## 2. The change count of the loan

- **Covers**: the storing of the loan in every loan change; the first row of component-37.
- **Promises**: when the persistence library writes the loan's own row, it does so only if the count is the one that was read, and raises it; otherwise the whole operation fails (source: the version mark in the loan's definition; the library's *general definition*).
- **Does not cover**:
  - an operation that changes only instalments, charges, allocations, transactions or the saved interest calculation and none of the loan's own values: no request to raise the count in that case was found, and whether the library raises it for a change to the lists alone could not be told from the project;
  - direct writes to the loan's row that leave the count alone: the last closed date after a closing day and the non-performing mark;
  - reads, which are not checked again when an operation ends.

## 3. The change count of a transaction

- **Covers**: marking a transaction reversed (component-16, 17, 30) and any other change to a held transaction (component-20 step 7).
- **Promises**: of two operations that read the same transaction before either stored a change to it, the second to store fails (source: the version mark in the transaction's definition; *general definition*).
- **Does not cover**: an operation that starts after the first has stored: it reads the transaction with its reversed mark, and the undo does not test that mark; two operations that change different transactions of one loan; transactions added at the same time.

## 4. The change count and the uniqueness of the saved interest calculation

- **Covers**: component-7, 20 step 9, 34 and 42.
- **Promises**: one record for each loan, by a unique constraint in the database; the second of two writers that read the same record fails (source: the project's schema and the version mark in the definition).
- **Does not cover**: agreement of the calculation with the held instalments; the first saving for a loan by two operations at once, where the second fails on the unique constraint, which is not one of the failures that are tried again by name; internal test requests, which write or remove it directly where they are enabled.

## 5. Records without a change count

- **Covers**: instalments, charges, charge allocations, re-age terms and term changes in every operation.
- **Promises**: nothing about concurrent changes; the code leans on entries 1 and 2 for them.
- **Does not cover**: two operations that each change a different or the same such record while neither writes the loan's own row; a later write of a value worked out from an earlier read.

## 6. The database's constraints

- **Covers**: component-2 to 7, 9 and 10.
- **Promises** (source: the project's schema):
  - an allocation names an existing charge and an existing instalment, and an instalment that is named by an allocation, a transaction link or an overdue record cannot be deleted first;
  - the external identifiers of transactions, of reversals and of charges are unique, and the loan's account number too;
  - a request record is unique by action, kind of record and key; a lock and a saved interest calculation are unique by loan.
- **Does not cover**: no constraint was found on an instalment's number within a loan, on the pair of charge and instalment in an allocation, on the sum of allocations against the charge, or on the number of re-age terms for a transaction; the code writes these without such a check.
  Only a violation whose message names the external identifier is turned into a refusal; every other one ends the operation as a failure.

## 7. The persistence library's handling of owned records

- **Covers**: taking instalments and allocations off the loan's, the instalment's and the charge's lists, and adding new ones, in component-19, 20, 23 to 27, 30 and 35; the storing in component-17 step 7.
- **Promises**: a record added to an owning list is stored with its owner, and one taken off is deleted; the statements are sent in an order that satisfies the constraints of entry 6 (source: the ownership marks in the definitions of loan, instalment and charge; *general definition*).
  Within one operation each held record is one object, however it was reached (*general definition*).
- **Does not cover**:
  - an allocation is owned by two lists; the definition read here does not say what happens to one that is taken off the instalment's list and is still in the charge's list, which is what component-19 does for a charge that is not per instalment;
  - an allocation added to the instalment's list alone, as component-25 does, is not in the charge's list during that operation if that list was already read;
  - the lists are not kept in step by the library;
  - a comment in the project's code says that the library in some situations stores newly made associations inconsistently, and gives this as the reason why instalments are stored one by one before the loan; not every storing does so: the undo or replacement of a transaction, the recalculation, disbursements and the interest refresh do; repayments, overdue penalties and the adjustment of a charge store only the transaction and the loan; a re-aging, its undo and a re-amortization store the transaction and leave the instalments and allocations to the library's own noticing of changes.
- **Also relied on**: during a replay, reads do not cause unfinished changes to be written, which the code asks for on that stretch; elsewhere a query may write them early, inside the same transaction.

## 8. Generated identifiers and order

- **Covers**: identity of every record (component-1 to 8); the last tie-break in the order of transactions (component-20 step 1); which charges are already placed in a replay.
- **Promises**: the database gives each stored record a new identifier (source: the common definition of records; *general definition*).
- **Does not cover**: a record has none until it is stored; order of identifiers across concurrent operations; which of several instalments with one number, or of several re-agings with one date, comes first.

## 9. The business date and the clock

- **Covers**: the date of a re-aging and a reversal, the refusals about dates, the interest worked out up to today, whether the saved interest calculation can be used (component-13, 14, 16 to 18, 20, 31, 34, 43); creation times in the order of transactions and changes (component-20, 21).
- **Promises**: a business date per tenant, moved by the business-date job or by an operator, or the system's date in the tenant's time zone where business dates are switched off (source: the project's configuration); creation times from the server's clock.
- **Does not cover**: a business date that an operator moves back, or that changes between two operations or two attempts of one; agreement between the clocks of several servers; two records with the same creation time, for which only entry 8 decides.

## 10. The closing-day lock

- **Covers**: step 1 of component-11 for requests that name a loan; component-29; component-32.
- **Promises**: at most one lock for each loan; a request that finds a lock without an error is refused (source: the schema and the request check in the project).
- **Does not cover**:
  - the check comes before the operation and holds nothing, so a run can lock the loan after the check and while the operation is in progress;
  - requests from exempt users, requests in a batch whose loan is only named by an earlier answer, loans whose lock carries an error, deployments where the closing day is switched off;
  - operations that are not started by such a request: scheduled jobs outside the closing day, account transfers and the changes they bring to a loan, and programs that call the operation inside the application;
  - two operations of users with each other: the lock is taken by closing-day runs alone.

## 11. Request records and repeated attempts

- **Covers**: component-9, 11, 12 and the "tried again" of component-37.
- **Promises** (source: the project's code and settings):
  - one carrying out for each action, kind of record and key;
  - three attempts, one second apart and doubling, for a changed count, a lock or serialization failure, and a request still under processing, each from a fresh read;
  - a batch is tried again as a whole.
- **Does not cover**: requests without a key or with a new key for the same thing; operations started by schedules and by other parts of the application, with their own or no repetition; the settings can be changed by an operator; a request that a stop left under processing stays so.
- **Relied on**: that carrying out an operation again after a failed attempt starts from nothing the failed attempt left, which entry 1 gives for the database but not for announcements sent outside it.

## 12. Rights and second approval

- **Covers**: who may start an operation, and the request that awaits approval in component-11.
- **Promises**: the caller has the permission for the action and, for operations that look within the user's offices, sees the loan (source: the project's code and permission records).
- **Does not cover**: the preview, which finds the loan without regard to offices; the state of the loan between the request and its approval, which is read afresh when it is approved.

## 13. The caller's values

- **Covers**: component-13, 17, 28, 30 and 31.
- **Promises**: none beyond the checks in component-14 and 18; the transaction and the loan that the caller names are taken as meant.
- **Does not cover**: a caller who asks to undo a transaction that is already undone; an amount for a re-aging that the caller leaves out, in which case there is nothing to compare.
  Callers inside the application (transfers, savings reversals, the removal of overdue penalties) use the undo without the request checks of component-11.

## 14. The saved interest calculation as a stand-in for the held schedule

- **Covers**: applying one transaction or an interest refresh without a rebuild (component-13 step 4, 31, 34).
- **Promises**: it belongs to the loan's present schedule and terms if it was worked out for today or an earlier day (source: the project's code, which tests the date and the form alone).
- **Does not cover**: changes that store the schedule without replacing it, such as undoing a waiver, or regeneration without replay before disbursement; direct changes to the database.

## 15. The loan's and the application's settings

- **Covers**: which path a re-aging takes (component-26 or 27), the order in which payments are allocated, the treatment of holidays, month ends and rounding (component-18, 21, 25, 43).
- **Promises**: the terms copied to the loan stay as they were; rounding has a fixed precision and the tenant's configured rounding, read when the application starts, and a missing one is a failure (source: the project's code).
- **Does not cover**: a rounding or treatment of holidays, working days or currency decimals that an operator changes between a re-aging and a later replay, since a replay uses the present ones; the reason list for re-aging, which is tested only when it is asked for.

## 16. Generation of the schedule from the terms

- **Covers**: component-19 step 1 and component-20 step 4.
- **Promises**: the same terms give the same instalments, numbered from one without gaps or repeats (source: the project's schedule generator, read only in part).
- **Does not cover**: the numbers of instalments already held, which are taken as they are found.

## 17. Parts that react to announcements

- **Covers**: the overdue classification after a re-aging, and other work started by the announcements of component-13, 16, 17 and 28.
- **Promises**: those that run inside the operation store or fail with it (source: the project's code).
- **Does not cover**: what outside receivers do; a comment in the project's code says that held instalments must not depend on the announcements being written out.

## 18. No other writers

- **Covers**: every record held.
- **Promises**: none that the code tests; it takes what it reads as written by these operations.
- **Does not cover**: changes made directly in the database, schema upgrades, imports by script, and the internal test requests where a deployment enables them.
  Direct statements in the project itself touch only the loan's row (entry 2); none were found for instalments, charges, allocations or transactions.
