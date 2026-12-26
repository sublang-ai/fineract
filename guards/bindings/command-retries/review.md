# Reviewing command-retries-2

The rule counts execution from business commit. The receipt is separate evidence.
A successful result flush and the handler's write currently share one transaction.
A failure after commit therefore means the caller loses the acknowledgement of
both writes. A flush failure inside the transaction rolls back both. The old
split between business commit and a separate successful result save described
for FINERACT-2304 is absent from this checkout.

## What runs

Run `spex verify --full command-retries-2` with JDK 25 and curl. To run offline set
`RETRY_JARS` to a directory containing the artifacts listed in `jars.sha256`,
by jar basename. Without that variable, the build reuses jars in
`$XDG_CACHE_HOME/fineract-guards/maven` (default `~/.cache/fineract-guards/maven`)
or `~/.m2/repository`.
Missing or corrupt entries are downloaded from Maven Central, SHA-256 checked
and atomically renamed into place. The build checks even cached and offline
jars on every run. It uses only copied Java sources, those jars,
and fixture sources generated in the copy. The child JVM loads classes and
dependencies from the same copy. No prior Gradle outputs are used.

* `build.mjs` compiles the command processing and command source services,
  retry assembler, command entity, status enum, repository interface and cleanup tasklet intact.
  It also compiles Fineract's wrapper, key resolver, generator and interfaces
  used to construct calls. The fixture always supplies a key on the wrapper.
  The resolver's fallback paths are outside this check.
* The surrounding authorization, JSON inputs, configuration properties, request
  attributes, domain exceptions, audit fields and result serialization are
  small typed fixtures. Maker-checker, enclosing batch, hooks with a body and
  recoverable-error key release are inactive. The fixture treats replay
  exceptions as non-recoverable, maps them to themselves and supplies a generic
  failure body. No HTTP response or hook delivery is asserted.
* `Attempt.java` supplies an authorized command handler that inserts a row for
  100 in an unconstrained business table. Repetition is observable. Spring
  applies the service's own transactional annotation via TransactionInterceptor.
  A JDBC adapter implements the repository's lookup, insert and merge operations
  against file-backed H2. It supplies the unique scope constraint, detached
  reads and version checks, as assumed for the production repository. The
  fixture represents tenant selection by a tenant column. It exercises neither
  tenant routing nor JPA, the production schema, dialect or full server.
* The module sends every sequence to four independent databases. The original
  tuple is north, CREATE, CLIENT, one. In each database the other tuple changes
  just one coordinate to south, UPDATE, GROUP or two, respectively. Different
  observations across databases fail the binding. A reset joins requests and
  truncates all tables with identity restart and resets the UTC clock before each sequence.

## Attempts and observations

`submit` starts a new request with a fresh context and calls
SynchronousCommandProcessingService.executeCommand. The caller supplies the
tuple and storage fault at entry. Each database has one active thread at most
for command execution. Resilience4j uses RetryConfigurationAssembler with two
attempts, zero wait and only StorageFailure eligible. The onRetry listener
pauses the real call between attempts. A `retry` releases that listener.
A new submit, `elapse` or `purge` interrupts the paused request at backoff, before the next
attempt, and joins it. This represents an abandoned call. The original
under-processing row can survive that interruption. Serialization here is
imposed by the driver. It is not a claim about all server requests.

The handler records entry before inserting. At the retry boundary or after the
call returns or refuses, the observer compares business row counts before and
after using a distinct autocommit connection, then reads the command row by
ID on that connection. A receipt means processed status, HTTP 200 and the
serialized success body. Reading by ID also sees a saved receipt whose key
was incorrectly freed. The receipt alone cannot demonstrate execution. These
observations expose a second invocation even if it rolls back, a second
durable write, and failure to persist the successful result.

## Retention and reuse

`CommandSourceService.getInitialCommandSource` stamps the original UTC creation time.
The fixture persists that value. Only `elapse` moves the audit clock, by the configured
30 days. The age of a record alone cannot release the key.

`purge` runs `PurgeProcessedCommandsTasklet.execute` in a Spring transaction per tenant.
The adapter takes the predicate from `CommandSourceRepository.deleteOlderEventsWithStatus`
and runs it with the tasklet's status and UTC cutoff. It replaces the entity with
the tenant's rows in H2. The inclusive cutoff applies to processed rows only.
The tasklet also returns `FINISHED` on an exception, so later requests expose
which keys it released. Only a committed, eligible deletion ends protection.

The driver checks a repeat at the exact cutoff before cleanup, a younger command
in a different scope, and reuse and protection of the older key after cleanup.
`PurgeProcessedCommandsTaskletTest` mocks deletion. `RetryHistoryTest.cleanupAfterRetry`
instead reads committed rows by ID and counts business writes. The older receipt
disappeared, an equally old unfinished row and a younger receipt survived, and both
business writes remained. The younger command had already retried a lost acknowledgement.
Of the three scopes, only the purged one committed another write. With `premature-purge`,
the driver reproduced premature reuse and test record 8 showed the younger command
running again.

The automatic schedule starts inactive. `JobRegisterServiceImpl.executeJobWithParameters`
allows manual runs. `ConfigurationDomainServiceJpa.retrieveProcessedCommandsPurgeDaysCriteria`
reads the number of days regardless of the setting's enabled flag. Zero puts
the cutoff at the run time. A missing setting raises an exception on lookup
and a null value fails during cutoff calculation. The tasklet catches either
before deletion. The fixture covers successful cleanup at 30 days. It excludes
Quartz scheduling, concurrent cleanup and other configurations.

The HTTP filter can update a stored response through `CommandSourceService.saveResult`
without changing the key or creation time. `saveRecoverableErrorResult` frees
keys on recoverable failures. `PortfolioCommandSourceWritePlatformServiceImpl.deleteEntry`
requires a pending approval. An abandoned rollback leaves an `UNDER_PROCESSING`
row, which remains ineligible at every age. The typed `CommandDispatcher` uses
`m_command`. Its claim timeout concerns unfinished commands in that separate store.

## Calls without request attributes

`SynchronousCommandProcessingServiceTest.testRetryWithoutRequestReusesTheCommandSourceItSaved`
mocks the store. `ClientActivationIdempotencyRetryIntegrationTest` needs an API
server and checks recoverable validation errors. Neither observes both handler
entry and a durable write after an ambiguous commit on the copied code.

`RetryHistoryTest` starts each history with a fresh H2 store and the driver's
transaction and retry observers. Without batch context or Spring request attributes,
`FineractRequestContextHolder` discards writes and returns null. The tests override
the generated fixture's setter to discard writes. Its empty map returns null for
the two reads used here, including the null argument to `getAttribute(COMMAND_SOURCE_ID, null)`.
This makes `SynchronousCommandProcessingService.executeCommandAttempt` use
`savedCommandSourceId()` and the under-processing branch use `lastAttemptFailure()`.

In `retryWithoutRequestAttributes`, the extra scope names let the test combine
the driver's four separate databases into a single history.
All four one-coordinate variants coexist with `original`. The probe names
them `south`, `update`, `group` and `other` (key two). After a rollback
and retry it abandons the south call at backoff, loses the update commit
acknowledgement and retries each scope. It checks four business writes and
five command rows, including the one still under processing.

The first history has 12 records. The second has 11 and uses `update` for
the unfinished command. The last ten records in each history lie beyond the
declared search, starting at the first additional scope. This includes later
retries and calls in the original scope. They add no model search steps.
With `retry-without-attributes` the driver retains the exception on the request
and misses the fault. Records 5 and 6 respectively showed another invocation
and commit on internal retry even though a successful receipt remained.

## Reading the branches

* Every fresh or internal attempt is a trigger. A prior business commit in
  that tuple since its last eligible purge activates command-retries-1, which
  forbids either handler entry or a new write. The rule leaves the receipt
  unconstrained. The expected receipt is still compared with the observed one.
* On a new tuple, executeCommandAttempt calls saveInitial. The independent
  initial row remains under processing until processCommandAndSaveResult
  runs the handler, checks approval, calls updateSuccessfulResult and saves.
  A normal commit leaves a processed row and no pending retry.
* Mode one raises StorageFailure after the transaction manager's real JDBC
  commit. The write and receipt survive. On retry the processed branch of
  exceptionWhenTheRequestAlreadyProcessed throws before handler selection.
  The attempted final error save conflicts with the stale version.
  throwIfCommitted reads the processed row and reports stored success.
* Mode two raises StorageFailure after SQL updates the receipt but before
  commit. Spring rolls back the business and result changes. The retry
  retrieves the command by ID and the stored previous exception permits the
  under-processing branch to proceed. The next transaction commits normally.
* On a fresh request an existing processed row or an under-processing row
  without a previous exception short-circuits before the handler. No storage
  failure is injected on a transaction never entered. No retry remains.
* The driver catches `retry-skips-status` and `free-success-key`. The first
  history catches them at records 5 and 9, the second at records 6 and 4.

The histories exclude overlapping attempts, nontransactional handler effects,
checker actions, enclosing batch work and arbitrary storage or process failures.

## Following the account

This revision changes nothing the guard checks. The guard has work outstanding.

### Outstanding

* Both translations use processed receipts to remember business commits. If a committed write outlives a failed, lost or replaced receipt, the guard misses both prohibited handler entry and a second commit.
* One scope stands for the supplied and resolved keys, tenant store and selected row. Shared request state, key generation, tenants sharing a store, database equality and identity changes can change which repeat must be refused.
* Attempts run one at a time. Protection at entry is unchecked when cleanup or another caller finishes between entry, ID lookup, scope lookup, reservation, invocation and commit. A retry can hold a deleted ID or meet a replacement row.
* Only one immediate retry survives. Refusal after another failure, interruption, exhaustion or a rival commit during backoff is unchecked, including when the initial insert commits before its ID is returned.
* Final error saves, recoverable renames and response updates can compete with success or cleanup. The guard misses whether an earlier commit still blocks replay after a collision, stale save or reload.
* Admission, pending decisions and batch boundaries are fixed. The guard misses which attempts reach the handler and which commits protect later standalone calls after approval, rejection, deletion or group retry.
* Creation and success coincide. Delayed success, missing timestamps, clock precision, zero or missing days, arithmetic failure and changed or cached settings leave eligibility from original UTC creation unchecked.
* Each purge commits. The guard misses continued protection during a pending, failed or rolled-back deletion and which tenant's keys overlapping or restarted runs actually release.

### Gaps in the evidence

* The H2 adapter supplies tenant isolation, uniqueness, detached versions and stale-write conflicts. No guard run here shows routing, collation, timestamp rounding, visibility, merge or bulk deletion on migrated PostgreSQL, MySQL or MariaDB with the production transaction managers.
* A fixture handler, explicit key, substitute request state, two attempts without delay (the default is three with backoff), injected failures and generic 500 mapping leave real handler participation, context lifetime, connection failure classification and stored-success mapping unshown.
* A table count cannot attribute overlapping writes. A success body at the last selected ID cannot show that the original row and scope survived. Extra probe scopes add no searched states.
* Both translations forbid entry alone. All forbidden cases include a second commit. No approved case isolates entry followed by rollback, abandonment with an unfinished row, a third attempt, exhaustion, competing saves or a retained ID across deletion.

### Questions for the person (as read, no run has shown it)

* Does protection at attempt start still bar invocation if eligible cleanup commits before lookup? A fresh lookup can then find nothing and proceed to reservation and invocation.
* Which identity governs when a supplied key or action disagrees with an inherited ID? Could a second call use the first row's key, find no match for its own action or entity, update the first row and run again on a repeat? No production caller for that sequence has been established.
* Which separate batch items, approved commands and calls sharing request state count as standalone? How does the rule apply to a retried group or a feature effect committed separately?
* Which days govern when the setting changes during cleanup or a cache returns an older value? Does protection span an identity migration or store replacement, and under which identity?

### Where the entries go

The account’s **Where read** gives the sources for each entry. **In the model**
means what the current events and effects keep. Outstanding names work
still to do. Open means the reading could neither establish nor exclude the
history. The questions above remain for the reviewer.

* H1, I1, I2, R1. In the model, `submit` names a tenant, action, entity and key.
  A scope can be absent or occupied. Outstanding are the connection selected,
  database equality, key source and the separate numeric ID lookup. A missing
  ID stops the retry even if the scope has been filled again. A loaded object
  survives the scope check, which uses the incoming action and entity
  (`SynchronousCommandProcessingService.java:130–167`, `CommandSourceService.java:161–168`).
* H2, R2, R3. In the model, `invoked`, `wrote` and `receipt` distinguish entry,
  commit and saved success. State holds unfinished, young and old rows.
  Outstanding are a commit independent of the row, successive rows under one
  key, version, other statuses, response code, original time and actual flush,
  rollback and commit outcomes. `CommandSource.java:206–209` requests versioning.
  `Attempt.java:117–135` chooses what happens to the detached version.
* H3, R4. In the model, a pending scope connects one retry to its call.
  Outstanding are request versus local ID and failure, the retained object,
  captured result, enclosing transaction and policy. The probe discards
  attribute writes, exercising local fallback for the same modeled retry.
* H4, I4. The model fixes admission and one handler. Outstanding are permission
  and job vetoes, special or missing handlers, approval, retry and recovery
  decisions. Warning text, unrelated audit IDs and hook payloads supply no
  input to the scope, status or purge tests.
* H5, I5, R6. In the model, `elapse` advances 30 days. Outstanding are tenant
  property selection, first match or absence, the stored and sampled numbers
  and cache visibility. The days getter reads the value regardless of enabled
  status (`ConfigurationDomainServiceJpa.java:461–466`).
* O1, O4, O5. Web and direct calls share `submit` once given the same scope.
  Internal calls share the status check through `retry`. The model keeps
  absence, processed refusal and the distinction between a fresh call and
  retry on an unfinished row. Outstanding are header, explicit key or UUID,
  ID precedence, separate reads and the error, prior failure class and other
  status branches (`SynchronousCommandProcessingService.java:345–370`).
* O2, O3, O17, I3, T4. Only an admitted call reaches the modeled submission.
  Checker-only submission joins direct approval after choosing the highest
  matching pending ID by target and body. Selection, validation and reload
  are separate. Outstanding are refusal, intervening decisions and reentry
  with a stored command ID, which alone does not mark a retry
  (`PortfolioCommandSourceWritePlatformServiceImpl.java:73–118,173–189`).
* O6. In the model a failed flush can leave a reservation. Outstanding are
  creation before invocation, masking, competing inserts, recognized unique
  conflicts and loss of the insert reply before the call retains its ID.
* O7, O8, O9. Both attempts record entry and participating write and receipt
  outcomes, including rollback versus lost acknowledgement. Outstanding are
  separate commit points and the approval branch. Masking can prevent waiting.
  A waiting row saved after rollback can already be old at approval
  (`CommandSourceService.java:203–229,235–260`).
* O10, T3. In the model another submit, time advance or purge abandons a
  paused call. Outstanding are a live pause across those events, repeated
  failures, retry classification and exhaustion. Elapsed time and intervening
  work matter. The status and age tests never read the wait formula.
* O11, O12, O13. Outstanding. A non-retried failure or exhaustion can leave
  no object to save or an earlier object after a later lookup refused.
  Keep ordinary save and recoverable release distinct, including long keys,
  collision, fallback and a rival success under the original key. On conflict
  the reload can be missing, processed or otherwise. The model shows only
  the resulting refusal on its lost acknowledgement path
  (`SynchronousCommandProcessingService.java:245–326`, `CommandSourceService.java:97–140`).
* O14, O16, T5. Outstanding. Web and batch responses share the ID update
  after downstream return. Web wrapping and content checks differ from the
  batch flag and ID checks. The row may be gone or another version may be
  saved between a lost acknowledgement and final error storage. The update
  itself changes response fields, leaving key, status and creation alone
  (`IdempotencyStoreFilter.java:60–70`, `IdempotencyStoreBatchFilter.java:44–49`,
  `CommandSourceService.java:143–155`).
* O15. Refusal before invocation is in the model. Outstanding is the mapped
  status used by O11. Stored success can supply 200 where the fixture gives
  500, changing whether O11 sets error. Response formatting is left out
  because that test reads only the code (`IdempotentCommandExceptionMapper.java:49–65`).
* O18, O19. Outstanding. Both share O17's pending validation. Rejection
  saves with the key retained. Deletion removes the row on commit. A rival
  decision can intervene. Neither path establishes deletion of a processed
  receipt (`PortfolioCommandSourceWritePlatformServiceImpl.java:121–151,191–203`).
* O20, O25. Outstanding. An internal transfer joins O2 through its batch
  item. Separate items install headers and clear attributes around the call,
  then leave independent commits visible. Their response follows O16.
* O21. Outstanding. The same items in an enclosing transaction defer new
  reservations, omit local retries and standalone error saves and can repeat
  as a group. Commit or rollback determines what a later standalone call sees
  (`BatchApiServiceImpl.java:117–125,138–165,239–255`).
* O22, O23, O24. Imported actions can depend on earlier returned IDs.
  Interoperation disbursement and repayment validate the loan first.
  Each joins O2 on submission. The model keeps only the resolved scope.
  Outstanding are previous calls, context, key, retained ID and transaction
  participation. A new wrapper alone cannot establish a fresh request.
* O26, O27, O28, O48, T8. Outstanding. Name lookup can fail before O28
  joins O27 by ID. Both are legacy submissions with their own receipts.
  A write, eviction after commit or cache switch can change a later read
  for admission, approval, recovery or purge. It cannot revise days already
  sampled before deletion (`GlobalConfigurationRepositoryWrapper.java:70–75,116–152`).
* O29. Left out. The direct edit requires the test profile. A changed value
  enters through O26 (`InternalConfigurationsApiResource.java:43–48,73–84`).
* O30. Left out. The typed ID update changes job details and scheduling.
  It selects no receipt and sets no retention value. Actual starts count
  separately (`SchedulerJobApiResource.java:207–212`).
* O31. The short name resolves to an ID before O2, so the update itself
  can make a receipt. That submission is outstanding. Rescheduling joins
  O32 like O30 (`SchedulerJobApiResource.java:244–255`).
* O32, O33, O34, O35, O37, I6, T7, R5. The model folds completed
  runs into `purge`. Scheduled and manual triggers meet at claim. Mismatch
  handling selects the node and goes through O33. Running vetoes all,
  early and suspended vetoes apply to cron, and explicit misfire replay
  bypasses those cron tests. Restart selects executions directly. Only a
  step that runs reaches O36. Display and cron text do not enter its query.
  Outstanding are tenant selection, skipped or repeated starts, overlap
  and completion. The claim locks the job alone
  (`SchedulerWritePlatformServiceJpaRepositoryImpl.java:174–193`).
* O36. In the model `purge` commits deletion of old processed rows only.
  Outstanding are original creation versus later success, just before,
  at and after a variable cutoff, missing time or days, zero days, failed
  calculation, matching rows before commit and refusal after a failed or
  rolled-back purge. `FINISHED` also follows a caught exception
  (`PurgeProcessedCommandsTasklet.java:43–51`, `CommandSourceRepository.java:39–41`).
* O38, O39, O40, O41. Left out. List, page, pending list and single audit
  reads return views. They take no explicit claim and fix no choice for
  later processing. Approval validates the ID again. Reporting order and
  filters supply no input to purge (`AuditReadPlatformServiceImpl.java:280–386`).
* O42. The model assumes an empty store with unique scopes. Installation
  steps are left out once their results are given. Outstanding are existing
  rows, missing UTC creation, generated keys, version and database constraints.
* O43. Outstanding. The working-capital upgrade changes the entity on all
  old-name matches without cleanup. Keep both identities for the question
  above (`0084_wc_loan_missing_command_permissions.xml:86–94`).
* O44, O45. Left out. The savings and loan backfills read receipts to set
  withdrawal flags and insert charge relations. Neither writes a receipt
  nor feeds the replay or retention tests.
* O46, O47. Open. Both sample scripts recreate the store, one empty and one
  populated. Their use across a protected history is unknown. Continued
  refusal across replacement is unchecked.
* I7. The reporting and backfill selections are left out with their readers.
  The rename selection is outstanding with O43. Replacement is open with O46
  and O47.
* T1, T2, T6. Outstanding. Two calls can read absence before reservation.
  A rival can observe an unfinished row or a committed result. Version checks
  can come after entry. Bulk cleanup uses no version and can fall before the
  ID read, between reads or after lookup. The call's start relative to the
  first commit matters independently of which save wins.
* R7. Participating writes are in the model. Independent feature commits are
  outstanding. For example, table creation precedes registration
  (`DatatableSchemaServiceImpl.java:263–275`). Its durable outcome is unshown.
  Other downstream effects, external changes and restores are open. No common
  contract establishes which leave a protected write behind.

### Study histories and faults

The R2a study's rollback, lost reply, independent read and four scope changes
are covered as described above. The 31 and 29 day H2 run reported in
`docs/guard-selection/revalidation.md` is separate from the repeated boundary
check. The guard keeps the boundary, mixed ages, unfinished reservation and
reuse. The client activation integration test covers recoverable validation,
concurrent retries, audit rows, suffixes and long keys outside the guard.
Service tests use doubles for exhaustion and a rival processing the row.
The tasklet test observes the repository call and exception handling.
None supplies guard records for those outcomes.

The current faults skip processed refusal on retry, bypass lookup on retry
when the request has no recorded exception, rename a successful key or move the purge cutoff to now. The last
two expose specific early releases on reuse. They do not exercise the real
recoverable writer or model protection after arbitrary receipt loss.

`docs/guard-selection/replay/FINERACT-2304.md` reports that the unchanged guard
stopped at the first committed write without a receipt, before judging replay.
The revised model remembered that write and broke the rule on retry. Only
after one arm prescribed refusal did the run report the second invocation
and commit on the code. One author wrote both translations. The unfaulted
tree already replayed, so fault credits there show no independent detection.
The no-attributes probe missed that defect.

The historical fix retried persistence separately. The report records proof
and validation with changed, unapproved cases and a reverse patch that brought
back replay. That revision kept the purge fault, rewrote the successful-key
fault, combined the status fault with the reverse and dropped the no-attributes
fault. It left persistence exhaustion and a broader retry list untried.
Those revised cases and the separate save retry are absent here.
