# Reviewing command-retries-2

The rule counts execution from business commit. The receipt is separate evidence.
A successful result flush and the handler's write currently share one transaction.
A failure after commit therefore means the caller loses the acknowledgement of
both writes. A flush failure inside the transaction rolls back both. The old
split between business commit and a separate successful result save described
for FINERACT-2304 is absent from this checkout.

## At this revision (FINERACT-2304 merged on its parent)

The sections after this one describe develop's code and are kept for
comparison. Where they disagree with this section, this section holds here.

The handler's business write and the successful result commit in separate
transactions: `CommandSourceService.processCommand` commits the write, then
`saveResultSameTransaction` opens its own transaction because `executeCommand`
holds none. Mode one therefore fires after the commit of the transaction that
saved the result, not after the first commit of any transaction. Mode two
fails that result flush, and only the result rolls back; the business write
stays. `CommandSource` has no version attribute yet, so the adapter merges by
ID without a version check. The tasklet compiles against Spring Batch 5.2.2,
the line this revision builds with.

With the fix the result save runs under a retry of its own,
`getRetryConfigurationForCommandResultPersistence`, after the handler call
and inside the supplier that `retryWrapper` retries. Both injected failures are
taken by that inner retry, so the outer one sees no exception. The driver
pauses the real call at the backoff of either retry, and `retry` releases it;
it does not choose which retry runs. An abandoned call leaves the row under
processing with its write committed.

The model has the rule command-retries-1 as develop has it. It keeps the
scopes with a committed write and no receipt in a set of their own, and the
rule's While clause holds in them as where a processed row exists. A fresh
request there is refused at the under-processing row. The released retry
saves the result and does not enter the handler.

Two cases were restated, because a result failure cannot roll the business
write back at this revision: "rolled back save" ends with a fresh request
that is refused, and "replay after failed save" is the forbidden internal
retry after a failed result save. A person has not approved these words.

Before the fix the handler call and the result save shared the retried
supplier, and the under-processing branch of
`exceptionWhenTheRequestAlreadyProcessed` passed on the recorded failure, so
the released retry ran the handler again. The reports of that stage are under
`docs/guard-replay/FINERACT-2304`. The kept fault
`result-save-in-retried-supplier` is the reverse of the fix in the service.
`retry-skips-status` needs the same reverse besides its own change, because a
lost acknowledgement no longer reaches the status check on a retry.
`free-success-key` renames the key on success directly; this tree has no key
release to borrow.

`RetryHistoryTest` keeps its caller without request attributes. Before the
fix that caller's outer retry read no last exception and was refused, so the
replay needed a request that keeps attributes, as the driver's does. The
test's expectations were restated for the separate transactions.

The translations were drafted by one agent, not independently.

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
