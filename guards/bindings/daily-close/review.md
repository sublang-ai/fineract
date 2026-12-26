# Scheduled working-capital close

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

### Account of daily-close-1

This revision changes nothing the guard checks. The guard starts with four assigned, eligible, locked loans. The rule covers every assigned eligible healthy loan when all partitions report success.

#### Outstanding

* **Question for the person (as read, no run has shown it)** — Could both workers report success with a healthy loan untouched, behind and locked? A failed inline close can leave its lock. Assignment includes the loan, placement subtracts any locked ID, the reader keeps only scheduled locks and neither finish callback checks the assignment again (O8, O13–O14, O30, O46).
* Empty ranges, undated loans, older backlogs, catch-up and changes to existence, status or progress between selections and loading leave unchecked which assigned loans must receive all three effects.
* Competing inserts and retries, reuse of a scheduled lock, cleanup between reads and takeover after queueing leave both admission to the queue and release of the right lock unchecked.
* Overlapping tenants or runs with different dates or copied steps, configuration changes, reloads and product steps with different date sources leave the committed work and progress date unchecked.
* After a group flush fails, every loan may still succeed in isolation. Missing loads, persistent load, work or flush failures, independent rebuilds and concurrent loan changes leave unchecked who is healthy and whose work must survive recovery.
* Other orders and chunk sizes, multiple failures, separate skip counts and earlier commits leave success and the fate of healthy neighbors unchecked. Unlock, commit and deferred error failures can also change the reported result or leave effects missing.
* Local or broker delivery failures, redelivery, checkpoint restoration, stale-worker restart and competing scheduled, inline or catch-up runs leave unchecked which workers succeeded and what was committed or released by then.

#### Evidence gaps

* The JDBC business step lacks the participating transaction that can mark a chunk rollback-only. The item listener and deferred drain do nothing. Registration alone does not establish callback order or which errors become visible before replay.
* H2 uses ordered IDs with an earlier date, a lock bit and unconditional updates. It shows neither production selection nor managed reload, version conflicts or atomic owner-qualified deletion on PostgreSQL or MySQL. Each thread uses its own in-memory job metadata.
* Both workers get the same dates and work list. A writer overwrite can be invisible. Fresh date maps and dated inserts cannot show production context sharing, recalculation, legitimate no-change steps or financial results.
* The limit is always one. Seeding the skip count shows remaining allowance. It does not exercise a configured zero or consume a skip through an earlier failure. Success alone cannot show that loan 2 was attempted and skipped. Three false totals need not describe the same loan or neighbor.
* All eight case steps use `reverse=false`. No case singles out the other order, a healthy run without allowance, the two-step list or leap day. The driver varies order and allowance. Only the probes use two steps, both with the small partition paused first and a skip available. Leap day adds no searched steps.
* The missing histories above have no separate cases. The scope and amortization tests, `WorkingCapital_COB.feature`, `LoanCobBusinessStepFailureTest` and `COBWriterScanModeTest` are outside the probes. The last uses substitute accounts and a separate step with PostgreSQL 16 and EclipseLink for missing loads, conflicts, error saves and exhaustion.

#### Questions for the person (as read, no run has shown it)

* When status, existence or progress changes, which selection fixes eligibility? How should health be judged for failures outside isolated load, configured work and flush?
* Does another close's commit count for the assignment? Which lock must be absent after takeover or a newer acquisition?
* Does configured work require execution and commit with the intended dates alone, or also correct amounts, order and exactly one execution?
* Are direct catch-up runs themselves scheduled closes under this rule?

#### Where the entries of `account.md` belong

**In the model** below names what the rule needs. Today the only event is `closeDay`. It keeps the day, overlap order, permanent middle failure, remaining allowance and four observations. All three translations predict all four from failure and allowance alone and carry no history. The fixture fixes the ranges and initial state. The further distinctions below are outstanding, with no decision to leave them open.

| In the model | What to keep |
| --- | --- |
| H1, I3 | Tenant and loan ID, range membership, existence, status, version, absent, previous or other close date, query order and health in isolation. |
| H2, I4 | Lock absence, owner, date, error and version. There is no execution ID on the lock. |
| H3, I2 | Supplied and resolved dates, catch-up, selected names and orders, missing or competing matches and the dates used for work and progress. |
| H4, I1 | Tenant, job lookup and effective partition, chunk and skip settings. |
| H5, I5 | Original assignment, instance and execution, queue, chunk, checkpoint, skips left, pending errors and reported result. Keep the different restart groupings and the single count result expected. |
| H6, I6 | Loan and related records found by each request or step, where they affect dated work, reload, health or a competing write. |
| O2–O3 | Date changes before capture or for another run. A saved parameter retains its value. |
| O4 | Saved configuration and the copy already taken. |
| O5–O6 | Admission, running check and supplied parameters before launch. |
| O7–O8 | Resolve tenant, dates and work, select eligible pages including the empty range and create executions with the original bounds. |
| O9–O12 | Delivery, context, execution lookup, worker result, persistence and acknowledgement. |
| O13–O14 | Separate loan and lock reads, insert attempts, scheduled-owner intersection and queue order. |
| O15 | The log step returns the loan unchanged. Execution can succeed without a posting. |
| O16–O20 | Selected steps, prerequisites, effective day, earlier step results, no change, failure and participating changes. |
| O21–O22 | Posting dates, no amount due, early flush and rollback. A charge can accrue for an earlier date. |
| O23, O25 | Load by ID, work, progress, flush, owner delete, transaction outcome and fresh attempts with the remaining allowance. |
| O24, O47 | Version check and independent rebuild, including what survives outer rollback. |
| O27–O28 | Which failure or skip schedules an error, for which owner and IDs, when it commits and whether saving fails. A retry wrapper can defer handling. |
| O29–O30 | Restore counters and context on rollback separately from the queue, drain errors and distinguish each worker result from success of all. |
| O32 | Another run can delete a processed loan's error-free lock. This run's cleanup comes too late to satisfy the rule. |
| O33–O36 | Running and oldest-date reads when they decide cleanup or submission, including the interval before launch. |
| O37 | Independent repair of missing progress and removal of dated error locks of either loan owner. |
| O38 | Recheck oldest progress and start each missing day directly. Earlier days can commit. |
| O39 | Restart selection, saved partition names, timeout, stale worker status and repeat execution. |
| O40–O42 | Request identity, bypass, conflict, behind test, batch deduplication and direct command admission. |
| O43–O46 | Fixed selection by day, takeover, independent commits, residual lock version and error, retry and inline result. |
| O48–O50 | Creation, modification or deletion in a range changes what can be selected or loaded. |
| O51–O57 | Status transitions, disbursement, schedule and version changes before selection or flush. |
| O58–O59 | Charge-off independently changes whether amortization runs. |
| O60–O64 | Payments, credits, refunds and chargebacks change balances and can close or reopen loans. |
| O65–O70 | Dated discounts, rates, reversals and adjustments can change status, projections and later work. |
| O71–O72 | Replayed allocations, balances and schedules visible to later steps. |
| O73–O75 | Charges, adjustments and waivers can change status and accrual. |
| O76–O78 | Periods, instructions, flags and the prior close used for evaluation. |
| T1 | Serial chunks per worker, overlap across executions, participating writes and fresh recovery transactions. |
| T2 | Scheduler exclusion and the direct starts and restarts outside it. |
| T3–T4 | Read before insert, contention, repeated selection versus stale IDs, same-owner reuse and checkpoint restoration without rebuilding the queue. |
| T5–T6 | Separate commits, bulk changes without version checks, takeover, retry and the gap between checking and submitting catch-up. |
| T7 | Request checks before saving, bypass, independent loan writers and earlier inline commits. |
| R1 | Batch buffering, callbacks, scan, skip counting, transactions and worker results for the paths exercised. |
| R2 | Primary key contention, visible reads, participation, version conflicts and dialect-specific predicates. |
| R3 | Delivery and context identity. Capturing context can reuse the date map (`ThreadLocalContextUtil.java:111–125`). |
| R4 | Effective date, scheduler exclusion and clock readings that decide restart. |
| R5 | Installed steps, request matching, authentication, reload and notifier outcomes affecting execution. |

| Left out | What shows it |
| --- | --- |
| O1 | Registration sets up a trigger before assignment. Once admission, settings and work are fixed, the cron description and display names change no worker decision (`JobRegisterServiceImpl.java:390–415`). |
| O26 | The reader only polls. It does not load a loan or raise the locked read error that identifies one (`WorkingCapitalLoanCOBWorkerItemReader.java:46–47`, `AbstractItemListener.java:112–120`). Missing loads belong to O23. |
| O31 | Reporting remaining locks follows the partition step. Even a failed notification cannot change the earlier worker results or commits (`WorkingCapitalLoanCOBManagerConfiguration.java:85–90`). |
| O79–O82 | Only the test profile offers these ways to set up locks, status, projections and periods. Their resulting states belong to H1, H2 and H6. |
| O83 | The test listeners store wall-clock times separately from worker status and loan effects (`InternalTestCobJobBeforeListener.java:39–41`, `InternalTestCobJobAfterListener.java:38–40`). |

**Open** — R1–R5 give no general guarantee for untraced framework callbacks and restarts, deployed isolation and delivery, clock relationships, custom steps or outside writers. For those configurations it remains unknown which assignments survive, whether all workers report success and which effects commit. The tests establish neither a universal order between O13 and O14 nor that a group failure always saves errors on healthy neighbors before scan.

#### Paths sharing a step

* O3 uses O2 after choosing and incrementing a date. O5 and O6 share O7 only after the trigger checks and supplied parameters are known. O38 also reaches O7, with a specific day and catch-up flag and without that scheduler check. O39 restarts an execution directly.
* O9 and O10–O11 lead to worker execution, represented here by local calls. O10 and O11 share O12, but JMS rethrows on handling failure and Kafka acknowledges after catching it. Keep missing or repeated delivery, installed context and saved status separate. A new worker can select again while another still holds queued IDs.
* O8, O13 and O14 share eligibility criteria. The fixture supplies the result of the first two. No work stops assignment, while no matching loans yields a zero range. Ordinary selection accepts yesterday or no date. Catch-up accepts only yesterday. Between O13's read and insert a competing insert can force reselection. Between placement and O14's owner lookup, O37 can remove an old error lock or O44 can change owner (`ApplyCommonLockTasklet.java:77–107`, `RemainingDataFilter.java:56–62`).
* O14 gives O23 only an ID. Deletion, rejection, write-off, payment or a new charge (O50, O53, O56, O60, O73) can change the load after queueing. The writer does not repeat selection (`AbstractCOBItemWriter.java:132–141`).
* O25 reuses O23 after rollback. O24's rebuild can survive and affect a fresh load. O47 reaches the same rebuild after its own request and status checks. An O27–O28 error committed before replay can permit O44–O46 to take over before the scheduled delete, which checks owner alone besides ID (`AbstractLockingService.java:127–133`).
* O15–O22 share the dated insert in the fixture. It keeps the original step names and day for comparison. It loses the distinction between a no-change result, work using the following business day and a posting with its own effective date.
* O36 uses O35's sequence after a completed ordinary job with missed runs enabled. Displaying O33 or O34 alone changes nothing. In the shared sequence the running check gates O37 and the oldest date gates O38. O38 reads progress again.
* O41 uses O40's checks on extracted IDs. Both can enter O43 after the behind test. O42 goes directly to O43 after checking the request size. O46 retries from O44 with the day's IDs. O45 shares O23's writer logic with inline ownership, job context and no scheduled scan setup. An O4 replacement after O8 can give O45 different work from the scheduled copy.
* O61–O62 use O60 with different transaction kinds. O69 passes the adjusted amount into transaction processing. O72 falls back to O71 for unsupported suffixes. Keep the kind, amount, date and resulting state wherever later work can distinguish them.

#### Earlier evidence

Candidate C's overlap, recovery and exhaustion appear in the cases above. The smaller fixture omits manager aggregation and duplicate detection. The seven faults and the two-step check are listed under Evidence.
The FINERACT-2995 replay reports queue loss in eight of twelve unforced overlaps and none sequentially. The shared-reader fault targets that loss. It does not test distinct writer dates.
The FINERACT-3004 replay needed a participating transaction to expose rollback in the processor. The real listener might have failed the step. The skip-scan fault loses neighbors by suppressing replay in the writer.
The replay passed after the writer change without the failed-read and lock-error follow-ups (`241492c20a`, `023da8e1ea`). Those histories, orphan locks (`f08632baf1`) and catch-up (`3bee1d9bba`) remain outstanding. Later cleanup cannot supply an effect missing at worker completion.
