# Scheduled working-capital close

> **Replay note (`guard-history/FINERACT-2995`).**
> The text below is `develop`'s review note, unchanged. This commit has `da0714fe5e` (FINERACT-3004) merged, so the writer-based structure it describes is present, with these differences.
>
> * `241492c20a` and `023da8e1ea` are not merged. There is no `RemainingDataFilter`, the reader still loads each loan in the chunk transaction, and the writer loads it again and calls `saveAll` before the flush. The repository stand-in returns the same instance for a second load in one transaction and treats `saveAll` as a no-op on managed loans.
> * The binding copies nine production Java files (see `files` in `binding.yaml`), not ten.
> * The stubbed `COBBusinessStepService.run` runs in a REQUIRED transaction, standing in for `@Transactional` on `COBBusinessStepServiceImpl.run`. `WorkingCapitalLoanCOBWorkerItemListener` is a no-op stub, so the listener's error write is not exercised.
> * All seven `develop` faults are kept. Five are re-anchored on this revision's text with the same change: `last-step-only`, `omit-release`, `omit-work`, `skip-scan` and `shared-reader`.
> * Both tests pass.
> * No `checked.json` is committed, so every run is a full run.
>
> At the earlier stages of this branch (up to `44cd109a41`) the structure was processor-based: `AbstractItemProcessor` ran the business steps in the chunk transaction, a `RepositoryItemWriter` saved the chunk and deleted the locks, eleven files were copied, at most `shared-reader` was kept and `CloseRecoveryTest` failed. See the replay note at that commit.

## daily-close-2

One `closeDay` drives a fresh pair of scheduled worker partitions through the shared Spring step bean.
The rule takes effect at the end of the pair.
All three translations use `When` for the scheduled close, `While` without extra conditions and `Shall` to require all three observations whenever both workers report completion.
`Legal` allows every input combination.
`After` carries no history because the module starts an independent JVM and empty H2 database for each event.
There is no assertion about a transient state inside either transaction.

### Inputs and control

* The fixture starts after assignment and lock acquisition. As in `CommonPartitioner`, each execution context has a min/max pair and the configured step names and order. The assigned IDs are 1–3 and 4, all one day behind and processing-locked.
* The JDBC lookup orders eligible IDs so that loan 2 fails between two healthy loans. This fixes a reproducible scan order for the test. The production range query does not promise that order.
* The job receives the scheduled date as an ISO string. The writer reads it through `BusinessDateResolver` for progress. A local listener models `InitialisationTasklet` by parsing the string separately at step start and storing the close date and following business day on the worker thread. The test business step reads the thread's close date, as `DateUtils.getBusinessLocalDate()` does in the COB action context. The listener clears those dates at step end. The check compares both committed dates to the original assignment.
* The actual `WorkingCapitalLoanCOBWorkerConfiguration` registers the reader and writer with Spring step scope and builds the worker with the real no-retry policy, chunk size three and fault tolerance. A local StepBuilder replaces remote dispatch. Each thread has its own resourceless metadata repository. Both threads use the same transaction manager and loan database.
* The ordering input chooses the worker paused in its first transaction begin, after reader initialization. The second worker initializes and drains before the first proceeds. Both orders make a shared queue overwrite reproducible. `BeforeStepLockingItemReaderHelper` and `RemainingDataFilter` use the range and locked-ID lookups to populate the queue read by each worker.
* Only loan 2 can be unhealthy. The failure input makes its business service throw on every attempt. This is fixed before reading and independent of whether the worker ever visits the loan. The skip input sets the available budget before execution. Spring Batch requires a positive limit, so both workers have a limit of one and enter with zero or one skip already consumed.
* With no failure, the writer loads, performs the configured work, updates progress, flushes and deletes locks in the chunk transaction. On failure the real Batch 6 writer scan rolls back the failed chunk and uses individual transactions. With a remaining skip, the scan can pass loan 2 and reach loan 3. With no skip left, the step fails and loan 3 remains pending. These are the `Effect` branches. The rule permits failure, while matching the model also tests that a failing worker is distinguished from success.

### Evidence

After both workers finish, read both StepExecution statuses and query committed rows for each independently assigned healthy ID.
The three booleans summarize all IDs separately for dated business work, last closed date and processing lock absence.
The queries use the original IDs even if both queues lost them.
They expose omission, wrong progress and missed release independently.
The work check requires a row per configured step, loan and date. Duplicate work, execution order and wrong financial amounts are outside the claim.

`WorkingCapitalLoanCOBWorkerStepScopeTest` inspects the bean annotations.
`FeignWorkingCapitalLoanCobCatchUpAmortizationTest` checks amounts and dates against a running server.
Neither observes a partially completed chunk on the copied worker.

`AbstractCOBItemWriter.write` sorts the configuration through `BusinessStepNameAndOrder.getBusinessStepMap`.
For each loan, `runBusinessSteps` passes that map to `COBBusinessStepService.run` before setting progress.
Production `COBBusinessStepServiceImpl.executeBusinessSteps` iterates the map values. The fixture substitutes a dated insert for each step it receives.
The driver configures only `daily`. Both tests configure `prepare` before `daily`, which fails on loan 2 after its first insert.
The work query checks the original list, so dropping `prepare` from the writer's map leaves a visible gap.

Each test starts a fresh JVM, database and worker pair with one skip available and the small partition paused first.
`CloseRecoveryTest.multiStepRecovery` uses the declared date October 7, 2026.
`multiStepLeapDayRecovery` adds February 29, 2028 to check that the ISO date survives parsing, JDBC storage and recovery when the following business day is in March.
On both dates the workers completed, committed both steps for every healthy loan, advanced progress and released locks. Neither run left partial work for loan 2.
TLC matched all 24 driver records and the October test within the declared values. It matched the leap-day test beyond those values.
The driver and both tests caught the six original faults below.

| Fault | Observation |
| --- | --- |
| shared-reader | Removing reader scope lets the second initialization overwrite the first queue, as in FINERACT-2995. |
| skip-scan | Suppressing singleton replay after a failed chunk loses healthy neighbors despite success. This exercises the consequence of FINERACT-3004 using a new fault. |
| omit-work | Progress and release alone cannot supply dated work. |
| changed-day | Subtracting a day again in `beforeBusinessSteps` changes the worker's thread-local close date. Business work lands a day early while the writer records the correct progress date. |
| yesterday | Dated work and release cannot mask a stale last closed date. |
| omit-release | Successful work and progress leave a lock behind. |
| last-step-only | All 24 driver records matched. Both two-step tests exposed successful completion with progress and release but no committed `prepare` for healthy loans. |

### Boundaries and reproduction

The binding builds from the ten production Java files copied by Spex. Only package and import lines are redirected into a common package with typed collaborators.
The original class bodies, annotations and conditional paths run with Lombok, Spring and JDBC transactions.
The local collaborators supply date and range contexts, current loan models, JDBC lookups, a fresh managed list per transaction, flush, processing locks and a business step inserting a dated row.
They stand in for JPA, the full product steps and model recalculation.
The listener models only date initialization and cleanup. Lock acquisition is preloaded and failed-loan diagnostics are outside this rule.
The module covers successful completion of the scheduled workers. It does not run the manager, tenant switching, transport, inline close, catch-up, database-specific conflicts, arbitrary schedules or restarts.
It does not check the failed loan’s error record or guarantee an exact skip count.
The four-loan fixture exercises two orders of overlapping executions, with no claim about every interleaving.

Use JDK 25, Python 3 and curl. The build checks every jar against `libraries.sha256`. It looks first in a Maven-layout repository (`COB_JARS`, default `~/.m2/repository`), then in `$XDG_CACHE_HOME/fineract-guards/maven` (default `~/.cache/fineract-guards/maven`).
It downloads missing jars from Maven Central and publishes verified copies atomically to the second cache for reuse by fault builds. A digest mismatch stops the build.
Spring Batch 6.0.5, Spring 7.0.9 and H2 2.4.240 follow the project's Spring Boot 4.1.1 dependency management.
The child JVM runs only classes and dependencies from the copied build directory.
Run `spex verify --full daily-close-2` with TLC and TLAPM available.
