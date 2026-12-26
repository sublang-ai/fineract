## Held

### H1 Tenant and command identity
The current tenant selects a connection. Within that store a generated numeric ID identifies one legacy receipt. A second identity consists of action name, entity name and idempotency key together. The key has room for 63 characters. User, target ID, payload, URL, business date and elapsed time are outside that identity.

### H2 Receipt and business result
Each receipt has a version, maker, UTC creation time, optional checker and check time, client IP, URL, request JSON and masking flag, job name, bureau references and target identifiers. Older records can lack UTC time. Status is invalid (0 or unrecognized), processed (1), awaiting approval (2), rejected (3), under processing (4) or error (5). Response code and text can be absent. Separate returned identifiers cover office, group, client, loan, savings, product, transaction, resource, subresource and external loan/resource/subresource IDs. Two flags distinguish preserved submitted identifiers and written results from older mixed records. The business change is held in the affected feature's records. The command service has no separate list of those writes.

### H3 Request and attempt
A submission carries action, entity, target, request body, optional explicit key, masking instructions and possibly an existing command ID. Request attributes can hold a key, receipt ID, response storage flag and exception class. One execution also retains its submission, approval decision, current receipt object, enclosing batch flag, last failure class and an optional result captured before commit. Request attributes and execution state have different lifetimes.

### H4 Decisions
The user's permissions, own-account status, checker privileges, global and per-task approval switches, same-maker switch and running jobs' update flags govern admission. The handler registry maps entity and action to a handler. Header name, warning flag, retry count, delay, backoff and exception list are service settings. A tenant setting holds enabled and comma-separated recoverable error codes, initially enabled for future client and group activation dates.

### H5 Retention and job state
A tenant configuration has ID, name, enabled flag and nullable numeric days, initially 30 and disabled. The job has its own ID, key, name, display name, schedule, node, active, running, mismatch, misfire and update flags and next run. It starts inactive, scheduled for 01:00 daily in tenant time, node 1, mismatch true, updates allowed. Scheduler suspension, job instances, executions, parameters, statuses and run history are separate. Neither a per-key expiry nor a completion timestamp is used for retention.

## Operations

### O1 Receive a web request
The web filter determines whether the request content type contains application/json, ignoring case, and wraps the response for those requests. It reads the configured header (default Idempotency-Key) even for other content. Missing or blank values can generate a warning for JSON when enabled (default off). Every non-null value, including blank, goes into the request. It calls downstream processing, then O14 on normal return.

### O2 Submit a legacy write
An API or program supplies the command. Authenticate the maker. Own-user detail changes count as approved. Otherwise checker-only callers take O3. Others need task permission. If approval is enabled globally and for the task, a non-super checker submission with a matching pending entry stops as duplicate. A blank task or missing enabled task permission can stop lookup. Query running jobs and refuse if any disallow updates. Parse the body and pass target and approval information to O4. Refusal here creates no receipt. A subsequent caller starts these decisions again.

### O3 Submit as checker only
Without maker permission but with checker or checker-super-user permission, look up I3. Absence refuses initiation. A match sends its ID to O17, using the stored submission.

### O4 Begin an attempt
1. Allocate execution state once per call. Outside an enclosing batch enter O10's retry policy. Each attempt clears the captured result and disables response storage.
2. Read request receipt ID first, then the execution's saved receipt ID. Either marks a retry. Read batch mode. With such an ID, load I2 and take its stored key. Otherwise an existing command ID in the submission also loads I2 and supplies the key, without marking a retry.
3. With neither ID, take the first non-null explicit key, request key converted to text, or newly generated UUID. This resolution runs anew if an attempt ends before retaining an ID.
4. Perform O5 separately with the incoming action and entity. Authenticate the user again if allowed through. Reuse the object loaded by ID or do O6. Retain the object, publish its ID to the request when available, enable response storage and proceed to O7. The scope lookup does not replace the object loaded by ID. Failure before assigning an object leaves any earlier execution object in place.

### O5 Look up prior processing
Read I1. Absence passes. Processed raises a stored-success response on every attempt. Error raises a stored-failure response unless O4 marked a retry. Under processing reads the request's last exception class, falling back to the execution's class. No class or an under-processing exception or subclass raises an in-progress response. Any other recorded class passes. Awaiting approval, rejected and invalid pass. Passing without an ID still goes to insertion. There is no age comparison. Raised responses leave this step without selecting a handler and enter O10 or O11.

### O6 Reserve a new receipt
Build status 4 with maker, current UTC time, request and target details, IP, key, preserved-submission flag true and masking initially false. With masking keys configured and a nonempty string that parses as a JSON object (even {}), replace present named values with *** or clear the whole body for full masking, then mark sanitized even if no named field was present. Null body becomes {}. The original handler input is separate. Outside an enclosing batch save and flush, obtaining an ID before O7. With no surrounding transaction this repository write commits independently. A persistence system exception whose root message contains UNIQUE_PORTFOLIO_COMMAND_SOURCE ignoring case becomes an in-progress response. Other failures propagate. If the insert committed but its return was lost, the call has yet to retain that ID. Inside an enclosing batch keep the new object unsaved until O8.

### O7 Select and invoke
Select by operation for data tables and entries, notes, surveys, disbursement details and interest pauses, otherwise use I4. Unsupported selections stop before invocation. Start or join the business transaction and invoke the selected handler with the parsed command. It can read and change feature records and return identifiers, changes and a rollback indication or throw. On return read the approval setting for the receipt permission. If approval or rollback is requested, an approved submission or checker super-user records checker, UTC check time and processed status. Otherwise take O9. Continue to O8. Runtime failure rolls back participating changes and goes to O10 or O11.

### O8 Save success and finish
1. Set response code 200, copy returned IDs and mark them written, serialize the result and set processed. Leave creation time and key unchanged.
2. Outside an enclosing batch with transaction synchronization available, register capture of this attempt's result before commit. Save and flush the receipt in the handler transaction. On a pre-commit save failure the participating business changes and receipt update roll back. An independently committed reservation remains. In-memory assignments need not reflect the stored version.
3. On commit the participating changes and receipt become durable together. If commit reports failure, O10 or O11 sees the exception even when the database committed. Capture itself records no database outcome.
4. On normal return put the saved ID in request state, refusing a missing ID, clear the result's rollback indication and publish the success hook, deferred until after commit for synchronized enclosing batches. Hook publication exceptions are logged. Return the result. Later response storage is separate.

### O9 Defer for approval
A sanitized submission raises a domain error. Otherwise mark awaiting approval in memory and throw to roll back the business transaction. Map the approval response to 200 with command result, set code and body and, outside an enclosing batch, save and flush the waiting receipt separately. Publish an error hook and propagate the approval response. A failure saving it propagates instead. The outer final-error path excludes the approval exception itself.

### O10 Retry within a call
Outside enclosing batches each runtime failure records its class locally and is rethrown. When an exception list is supplied the retry predicate records the evaluated class in request state and matches the thrown type or its superclass against the list. Defaults allow three attempts total, waiting one then two seconds, for concurrency failures, configured optimistic conflicts, under-processing and the specified already-undone working-capital transaction exception. There is no separate lost-acknowledgement test. The next attempt repeats O4, including both reads. A still-reserved row with another recorded failure class can reach O7 again. A processed row raises stored success instead. On exhaustion or a non-retried runtime exception, propagate approval directly or enter O11. Normal return ends retries.

### O11 Finish an exceptional call
Map the exception, including database, lock, validation and persistence translations. With no retained receipt rethrow without saving. Otherwise obtain mapped response code and message, including for stored success raised on a later attempt. In an enclosing batch skip the save. Else set those fields on the retained object and set error only for a code other than 200. Try O12 or ordinary save and flush of this object. A successful save leaves its values stored. An optimistic conflict takes O13. Other save errors publish the error hook and propagate the save error. Otherwise publish the error hook and rethrow the mapped exception. Mapping itself can stop before saving.

### O12 Save a recoverable failure
Accept an explicitly marked recoverable exception, a nonempty validation list with every code configured, or another platform exception with a configured code. Disabled or blank configuration contributes no codes. Split and trim entries, discard blanks. With no ID save unchanged key. Otherwise append _RE and the decimal receipt ID, replacing the key portion with the first 40 hexadecimal characters of its UTF-8 SHA-256 digest if the combination exceeds 63 characters. Save and flush. Committing the rename releases the original identity. Restore the in-memory key on failure. Recognized uniqueness collision retries the save with the original key. Optimistic conflicts propagate to O13. Other classification or save failures are logged and fall back to O11's ordinary save.

### O13 Resolve a conflicting final save
Search the cause chain for Spring, Jakarta or EclipseLink optimistic conflicts. Reload the retained ID. Missing raises not found. A nonprocessed row is left as read and O11 continues to the error hook. For processed, if this attempt captured a result, clear its rollback indication and publish its success hook. Raise stored success from the reloaded row whether or not capture occurred. This path does not repeat the business handler or the original transaction's other callbacks.

### O14 Store a web response
After normal downstream return read the request ID. With a Long ID, wrapped request, true storage flag and either JSON response or status 201 through 299, pass status and UTF-8 body to O16. Then copy the wrapped body to the client. A thrown downstream or save exception interrupts this sequence. A lost client response does not undo completed commits.

### O15 Serve a duplicate response
The web exception mapper returns JSON with x-served-from-cache set to true. Processed uses stored text and status (default 200), failed uses stored text and status (default 500), in-progress uses the wrapper's JSON and 425. For an existing command the wrapper's JSON is null even though O17 parses the stored body separately. This mapping does no receipt write. O4 disabled filter storage before O5.

### O16 Replace response fields by ID
Within a transaction find I2. Absence is a no-op. Otherwise set code and body from the caller and save and flush, without testing processing status or recalculating the key or creation time. Failure propagates and participating changes roll back.

### O17 Approve a pending command
A checker request or O3 loads I2, requires awaiting approval, authenticates and requires checker permission. Unless same-maker checking is enabled or the checker is a super-user, require a maker other than the checker. Apply the running-job restriction. Rebuild the approved command from stored identifiers, request and key, parse and enter O4 with existing ID. Validation failure leaves the row intact.

### O18 Reject a pending command
Apply O17's validation and job restriction. Record current checker, UTC time and rejected status and save. Invoke rejection cleanup services. Creation of a custom data table causes its name to be read from the receipt and the table dropped if present. Return ID. Cleanup errors can occur after the repository save. The rejected receipt retains its key.

### O19 Delete a pending command
In one transaction apply O17's validation and job restriction, delete by ID and return it. Commit removes the receipt. Refusal or rollback leaves the prior stored state. This path does not run O18's cleanup.

### O20 Run separate batch items
The batch service sets enclosing mode false. For each dispatched item it installs request attributes from headers. The batch filter takes any header with the exact configured name, sets its key and invokes the item. Legacy writes follow O2 through O10. On return with ID and true flag the filter passes item code and body to O16 without web content-type conditions. Item attributes are reset and batch mode is cleared on exit. Earlier independent commits survive later item failures.

### O21 Run an enclosing batch
Set enclosing mode and run the group in a transaction with a batch retry policy. Items use O20's attributes and filter. O4 runs once per invocation without O10's local retry loop, O6 defers insertion, O8 and O16 participate, and O9 and O11 omit standalone saves. A non-200 item can mark rollback. Rollback removes participating writes. A group retry recreates the transaction and reprocesses items. The batch predicate tests a wrapped batch failure's cause and passes its class object to the exception recorder, which stores that object's class. Commit callbacks publish deferred hooks on success.

### O22 Submit imported rows
Import processors construct a separate legacy submission for each selected row action. The actions include ledger account creation and opening balance, organization and person clients, users, guarantors, journal entries, share accounts, loan creation, approval, disbursement to savings or ordinary disbursement and repayment, separate loan repayments, savings, recurring and fixed deposit creation, approval, activation and deposits, and fixed deposit closure. Later loan and deposit actions use account IDs from earlier results. Each call takes O2 with its own payload and O4's context rules. Without request state or an explicit key a new UUID is drawn. No file-wide receipt is created by this service.

### O23 Submit an interoperation disbursement
Resolve and validate the loan from the account identifier, then send its ID and supplied JSON through O2 as a disbursement. Lookup failure stops before submission. Return the command result or propagate failure.

### O24 Submit an interoperation repayment
Resolve and validate the loan from the account identifier, then send its ID and supplied JSON through O2 as a repayment. Lookup failure stops before submission. Return the command result or propagate failure.

### O25 Submit an internal batch transfer
The transfer strategy builds an account-transfer command from the item body and calls O2. Its receipt follows O20 or O21 according to the enclosing flag.

### O26 Read configuration
Look for the tenant's all-properties snapshot. On a miss load all read-only properties and index them by name. With no cache load directly. Return a data copy of the requested property or throw if absent. O2, O7, O12, O17 and O36 use the resulting values.

### O27 Change configuration by numeric ID
A global configuration write enters O2. Its handler validates the JSON, supported fields, boolean, nonnegative numeric value and supplied date or text. Load by ID, enforce applicable property restrictions and apply changed fields. For changes evict the tenant snapshot and arrange another eviction after commit when synchronized, then save. Return ID and changes through O8. Missing, invalid and failed writes follow the command failure path. Changing days does not itself delete receipts.

### O28 Change configuration by name
Read the named configuration to get its ID before submitting O27. A failed read stops before reservation. The handler loads by ID again.

### O29 Change a test configuration
In the test profile an internal request loads a managed property by name, assigns the supplied long directly, saves, evicts the tenant snapshot and returns 200. Missing or failed saves stop the sequence. This route skips O27's command and numeric validation.

### O30 Change the job by ID
Dispatch the validated job update using the separate typed service. Find the job, compare trimmed display name and schedule and supplied active flag, save and flush changes and return the change set. Schedule or active changes trigger rescheduling. Missing job or invalid input stops the update. Scheduling is a separate action from saving.

### O31 Change the job by short name
Resolve ID, then submit a legacy update through O2. Validate, reread the job, compare supplied text before trimming, apply changed display name, schedule or active flag, save and flush changes. On a returned schedule or active change reschedule. A refusal before the handler leaves the job unchanged.

### O32 Schedule cleanup
On application refresh in batch-manager mode, visit tenants, initialize context, optionally lift suspension on configured reset, and register jobs for the node. Registration resolves the job and sets its key. Inactive clears next time and running and schedules no trigger. Active uses tenant time, schedule and priority, with optional replay from a past next run. Save next fire time or record registration error and clear next time. Resume and rescheduling can register again. A firing proceeds to O35.

### O33 Request cleanup now
A job execution request by ID or resolved short name requires batch-manager mode and the execute command. Dispatch through the typed job handler. Find the job, refuse absence, and for another nonzero node mark mismatched, save and signal mismatch. Otherwise submit an application trigger with tenant and parameters, creating a temporary scheduler when no registered job exists. This path has no active test. A missing implementation or trigger error propagates. After dispatch the API returns 202. Acceptance says neither how cleanup ended nor whether it finished before the caller received the response.

### O34 Run mismatched jobs
The maintenance job reads all jobs flagged mismatched. For each whose node equals this node, submit the O33 job service call with empty parameters. Failure can stop the loop after earlier triggers. The selection does not filter by active flag.

### O35 Claim and start a scheduled or requested run
Lock the job by key in a new transaction. Veto an already running job for any trigger. For cron triggers veto a firing ahead of its next time, and when suspended mark misfired and veto. An explicit misfire replay skips both cron tests. Otherwise an accepted run marks running and clears mismatch. Save the decision. Claim retries have a veto fallback. On admission the starter installs tenant and system identity if absent, combines stored, next-run and supplied parameters and starts the registered job. Failed execution statuses raise an error. The completion listener clears running and records history. A start refusal need not reach O36.

### O36 Purge processed commands
1. In the job step transaction read O26's numeric retention value regardless of enabled flag or run parameters.
2. Read the UTC clock and subtract that many days. Missing property, null days or failed arithmetic raises before deletion. Zero uses the sampled instant directly.
3. Flush pending changes and issue one bulk delete of every processed receipt with non-null UTC creation time less than or equal to that cutoff. No checker time, response time, version or individual receipt ID participates.
4. The step catches and logs exceptions and reports finished. Transaction completion follows separately. Rollback retains the rows. Commit removes matching receipts without reversing their feature writes. A new O4 without a retained ID can then find no row and reserve the same identity. Time passing alone performs no deletion.

### O37 Restart interrupted cleanup
At batch-manager refresh with registered jobs, read qualifying started executions per tenant, establish system identity and look up execution IDs by job name. For a simple step job, load each execution and request restart. If the step runs again it repeats O36 with a new read and clock sample. Unknown execution or restart failure propagates to the tenant loop, which logs and continues with the next tenant.

### O38 List audit records
Apply user office scope and search criteria, optionally include request JSON and return entries by descending ID up to the list limit. Read related user and target details and distinguish submitted and returned IDs. No receipt changes.

### O39 Page through audit records
Validate requested ordering and pagination, apply office and search criteria, order as supplied or by descending ID, and return the selected page and count. Validation can refuse before querying. No receipt changes.

### O40 List pending decisions
Add status 2 to the search and apply office scope. For restricted checkers join matching checker permissions through roles. Return rows ordered by ID and maker name without updating them.

### O41 Read one audit record
Select by ID with related details and office scope. A missing or invisible record raises not found. Map times and identifiers and return the audit view without changing the receipt.

### O42 Install or upgrade receipt storage
Tenant migrations create the generated ID and maker/checker references, add UTC fields with non-null creation enforced on an empty store, and retain old dates. Populate missing keys with database UUIDs before establishing composite uniqueness and non-null keys. Rename processing status, add response text and code, masking and result fields, widen keys and add version default 1. Existing result flags default false. Installation also seeds H5 and the recoverable codes. Version installation retries lock acquisition under database-specific scripts. Failed migration execution stops at the database or migration runner's reported failure.

### O43 Rename working-capital transaction receipts
When the entity column exists the module upgrade replaces every ENTITY_WORKINGCAPITALLOANTRANSACTION entity name with WORKINGCAPITALLOANTRANSACTION. It leaves action, key, age, status and version untouched. This changes I1 directly, without handler dispatch.

### O44 Populate forced withdrawal history
The savings upgrade uses matching force-withdrawal receipts for an account and transaction, choosing returned resource ID when written, skipping preserved-only IDs and otherwise using the older resource ID. It sets the forced flag on matching withdrawal transactions. Receipts are read only.

### O45 Populate charge adjustment links
The loan upgrade follows transaction links and adjustment receipts using loan, resource and original transaction URL. It inserts a missing relation for a chain with exactly one distinct matching charge. Receipt rows are unchanged.

### O46 Load the bare sample
The bare sample script drops and recreates the legacy command store and supplies no command rows in its data section. Execution replaces prior content independently of O36.

### O47 Load the populated sample
The populated sample script drops and recreates the store and inserts supplied historical rows. It does not select by processing status or retention. The snapshot does not establish which installations run either sample.

### O48 Switch configuration cache
A runtime selection can choose transaction-bound storage or single-node storage. Selecting single-node mode clears its cache only when the supplied configuration flag ehcacheEnabled is false. Transaction-bound state clears at transaction begin and completion when that delegate is active. This changes subsequent O26 reads without updating receipts.

## Identification

### I1 Receipt scope
O4–O6 and O12 use the current tenant connection and database equality for action, entity and key. The migrated non-null unique combination allows zero or one. The lookup expects a single result and specifies no tie-break. Different connections have distinct stores when configured to distinct databases.

### I2 Numeric receipt
O4, O13, O16–O19 and O41 use tenant-local primary ID, zero or one. O16 ignores absence. Other loads report missing. O41 can also exclude by office. O4 does not compare a loaded row's action or entity to the incoming pair before I1.

### I3 Pending target
O2 and O3 search awaiting rows by action, entity, request text (null becomes {}) and resource plus subresource when target ID exists, otherwise loan plus transaction when transaction ID exists. Neither target means no search. Zero to many can match. Highest ID wins, without a key or maker criterion.

### I4 Handler and task
O7 selects a named special handler or the startup registry entry for entity and action. Registration replaces a previous value for the same pair. Empty or missing ordinary selections fail. Approval uses the action and entity joined by an underscore for one permission when globally enabled. O2's running-job query takes all blockers.

### I5 Property
O26 uses tenant identifier and a common snapshot key, then property name. For repeated names the first loaded wins. Missing throws. O27 uses one numeric ID, O28 resolves name first and O29 requests one managed name match. There is no selection among multiple managed matches.

### I6 Job and runs
O30–O35 resolve one job by ID, short name or scheduler key and one registered implementation by mapped job name. Missing jobs stop dispatch. O34 takes all mismatch matches for the node. O37 uses started executions excluding instances with completed, failed or unknown outcomes and applies grouped count thresholds. Each restart needs one execution ID. O36 takes all matching receipts, including none.

### I7 Reporting and upgrades
O38–O40 take zero to many joined results under the stated filters. O41 requests one. O43 changes all exact old names. O44 uses existence of any match. O45 groups by orphan and requires one distinct charge. O46 and O47 replace the store as a whole.

## Together

### T1 Shared receipt writers
O2–O13, O16–O25 and O27–O28, O31 can address the same tenant receipt. O6's unique insert and the version on ordinary entity writes and deletes are separate database operations. O7 and O8 share a transaction for participating writes. O9, O11–O12 and O16 can save in later transactions. A stale version can produce a conflict at merge, flush or commit. Only O11 handles that conflict with O13. There is no service-wide lock around the handler.

### T2 Reads before writing
O4 reads by ID before O5 reads by scope. O5 precedes insertion or invocation and takes no explicit lock. Two independent callers can both see absence. The insert that encounters the recognized uniqueness error takes O6's in-progress path. An observer of status 4 takes O5's class test. An observer of status 1 takes stored success. Version checking of an update occurs after handler entry.

### T3 A second attempt
O10 repeats sequentially within one call while other calls can run. It keeps the previous object until replacement, including when O5 raises on the next attempt. O11 can therefore try to save the earlier object after the separate lookup. O13 reads again only on conflict. A new request normally has no such object. Multiple calls sharing one request can reuse its ID and exception attributes even with distinct execution objects.

### T4 Related decisions
O3 and O17 read before O4 reloads. O18 validates before its save. O19 validates and deletes in one transaction without a separate requested read lock. Pending lookup and approval are separate from the feature write. O18's custom table cleanup follows the save. Maker and checker references restrict deletion of referenced users.

### T5 Response and batch paths
O14 and O20 reach O16 after downstream execution. Between O8 and O16 another caller can read the initial response or O36 can remove it. O16 loads the then-visible version. O21 instead joins the group transaction and can repeat the group. O22–O25 use the same service even without a servlet context.

### T6 Cleanup and readers
O36, O38–O45 and O16–O19 can address the same rows. O36 uses a bulk predicate without a version comparison. It has no shared application lock with command processing. O38–O41 are ordinary reads. O42–O47 use migration or sample SQL outside entity version checks. Visibility of concurrent changes follows database transactions. O36 can find zero rows on a later run. A retained deleted ID follows I2 even if its former scope has been filled again.

### T7 Job coordination
O30–O35 share job details. Registered scheduler jobs disallow concurrent execution for that job detail. O35 also takes a pessimistic write lock in a separate claim transaction. A later claimant seeing running is vetoed. That lock does not cover O36's receipt writes. O37 goes to batch restart directly. O34 reaches O35 through application triggering.

### T8 Settings during a run
O26–O29 and O48 can overlap O2, O7, O12, O17 and O36. Eviction does not change an already returned copy. O36 does not reread days after sampling. O30–O31 change scheduling separately from the numeric setting. O27–O28 and O31 themselves can write receipts through O2.

## Relied on

### R1 Tenant routing and caller identity
TenantAwareAuthenticationFilter, TenantAwareBasicAuthenticationFilter, OidcTenantAwareFilter, JobStarter and TomcatJdbcDataSourcePerTenantService supply the current tenant and select a pool by connection ID. O1–O41 rely on that binding. With no tenant the router starts with its default data source. No receipt column distinguishes two tenants pointed at the same store. IdempotencyKeyResolver and IdempotencyKeyGenerator use caller text or Java random UUIDs. No source promises that clients repeat keys, that newly drawn keys repeat, or that distinct tenant configurations point at distinct stores.

### R2 Database constraints and time
Tenant changes 0001, 0036, 0061, 0117, 0282 and 0299 specify generated IDs, restricted user references, required scope fields, composite uniqueness and version storage for PostgreSQL and the MySQL family including MariaDB. O5, O6 and O12 rely on database equality and constraint enforcement. Only the named-message exception branch translates a collision. DateUtils reads the JVM UTC clock for O6–O9, O18 and O36. PostgreSQL declares a timestamp with time zone and the MySQL context uses datetime later set to six fractional digits. No local promise found for cross-host clock agreement, driver rounding, collation equivalence, or these constraints during sample replacement.

### R3 Transactions and version checks
CommandSource, CommandSourceRepository, CommandSourceService and ExtendedJpaTransactionManager request JPA versioning, transactional execution and flush. JPAConfig disables the shared cache by default. The pool default is read committed and configurable, copied to tenant pools. O6, O8–O13, O16 and O18–O21 rely on Spring repository boundaries, transaction participation, rollback of runtime failures and provider stale-write detection. The manager delegates commit, wraps a transaction system failure caused by a rollback exception as unexpected rollback, and calls lifecycle callbacks after successful delegation. Read-only mode clears managed state before commit. Flush alone supplies no commit acknowledgement. No local provider contract found for the version left on detached objects after failed commit, exact exception translation, or visibility under every pool override. These annotations do not include independent transactions, remote effects, O36's bulk operation or O42–O47.

### R4 Request lifetime and retry engine
FineractRequestContextHolder uses an explicitly supplied servlet request, otherwise batch attributes when in batch, otherwise thread-bound request state. Without one, writes disappear and reads return null. O4 and O10 also use local state. SecurityConfig, AuthorizationServerConfig and OidcFederationSecurityConfig install the web filter. RetryConfigurationAssembler and application.properties give Resilience4j the count, named policy and predicate. Nonnegative configured waits can be fixed or exponential with optional multiplier. Without an exception list the builder installs no custom predicate. Inline close-of-business uses its own predicate. No local promise found for registry replacement, thread propagation outside these paths or classification of every connection failure.

### R5 Job execution
JobRegisterServiceImpl, SchedulerWritePlatformServiceJpaRepositoryImpl, ScheduledJobDetailRepository, JobStarter and PurgeProcessedCommandsConfig rely on Quartz nonconcurrent job details, a database write lock at claim and Spring Batch step transactions. O32–O35 apply scheduling and claim controls. O37 relies on the batch operator's restart decision. O36 delegates final commit to the step manager even after catching an exception. No local promise found that a scheduled firing occurs at an exact instant, that every restart runs a finished step again or that a caught database error leaves the transaction committable.

### R6 Configuration visibility
GlobalConfigurationRepositoryWrapper, RuntimeDelegatingCacheManager and TransactionBoundCacheManager provide tenant-keyed snapshots for O26. Transaction mode uses thread storage cleared on transaction boundaries. Single-node mode retains entries across transactions subject to eviction and expiry. Missing cache uses direct loading. O27–O29 evict locally and register repeat eviction when synchronization is active. No cross-node eviction promise found. O36 keeps the value it read.

### R7 Feature handlers and other writers
CommandHandlerProvider and CommandSourceService establish selection and invocation for O7, with a result supplied by the feature. No common contract found establishing that every feature effect joins the same transaction, that the response reaches the caller, or that no external writer, restore or operator changes tenant data. O42–O47 use separate database mechanisms.

## Where read

All paths below expand from /Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot. For Java entries insert /src/main/java/org/apache/fineract/ after the module name. C means fineract-core, V means fineract-provider, S means fineract-security. K means C/commands, F means C/infrastructure/core, G means C/infrastructure/configuration, J means V/infrastructure/jobs, A means V/infrastructure/configuration. D means fineract-provider/src/main/resources/db/changelog/tenant/parts, with numeric prefixes identifying the XML files. P means fineract-provider/src/main/resources/application.properties.

- H1, H2, I1, I2, T1, R2 — K/domain/CommandSource.java 41–274, CommandProcessingResultType.java 28–61, CommandSourceRepository.java 29–42. D/0001_initial_schema.xml 3047–3075, 7979–7982, 8293–8296. D/0061_add_idempotency_key_to_command_source.xml 25–58, D/0282_idempotency_recoverable_error_codes.xml 36–71.
- H3, O4, O5, T2, T3 — K/service/SynchronousCommandProcessingService.java 73–168, 329–335, 345–445, CommandSourceService.java 161–168, IdempotencyKeyResolver.java 29–43, IdempotencyKeyGenerator.java 24–30, CommandWrapperBuilder.java 269–279, K/domain/CommandWrapper.java 69–172.
- H4, O2, O3, I3, I4 — K/service/PortfolioCommandSourceWritePlatformServiceImpl.java 60–95, 154–189, K/domain/CommandSourceRepository.java 31–37, A/domain/ConfigurationDomainServiceJpa.java 53–67, 80–82, 668–676, J/service/SchedulerJobRunnerReadServiceImpl.java 173–182, P 224–225, 596–600, D/0282 36–49.
- H5, O36, I6, T6, R5 — D/0075_add_processed_commands_purge_job.xml 25–59, K/jobs/PurgeProcessedCommandsConfig.java 33–51, PurgeProcessedCommandsTasklet.java 34–52, K/domain/CommandSourceRepository.java 39–41, A/domain/ConfigurationDomainServiceJpa.java 404–406, 461–466, F/service/DateUtils.java 112–114, C/infrastructure/jobs/service/JobName.java 59.
- O1, O14, O16, T5 — F/filters/IdempotencyStoreFilter.java 40–83, IdempotencyStoreHelper.java 30–62, K/service/CommandSourceService.java 143–155.
- O6, O7, O8, O9, R7 — K/service/CommandSourceService.java 76–87, 138–141, 170–261, SynchronousCommandProcessingService.java 170–243, 447–513, 523–593, K/provider/CommandHandlerProvider.java 51–103, K/domain/CommandSource.java 224–249, 260–274, F/exceptionmapper/RollbackTransactionNotApprovedExceptionMapper.java 44–57.
- O10, R4 — K/configuration/RetryConfigurationAssembler.java 32–131, K/service/SynchronousCommandProcessingService.java 92–124, 345–371, F/domain/FineractRequestContextHolder.java 70–80, 110–129, P 596–600, V/infrastructure/core/config/SecurityConfig.java 173, 218–219, V/infrastructure/security/config/AuthorizationServerConfig.java 211, 320–321, OidcFederationSecurityConfig.java 162, 228–229.
- O11, O12, O13 — K/service/SynchronousCommandProcessingService.java 99–105, 245–327, 337–343, CommandSourceService.java 89–159, RecoverableErrorClassifier.java 31–64, F/exception/ErrorHandler.java 109–200, A/domain/ConfigurationDomainServiceJpa.java 668–676.
- O15 — F/exception/AbstractIdempotentCommandException.java 23–42, IdempotentCommandProcessFailedException.java 30–43, IdempotentCommandProcessSucceedException.java 27–38, IdempotentCommandProcessUnderProcessingException.java 26–35, F/exceptionmapper/IdempotentCommandExceptionMapper.java 46–66.
- O17, O18, O19, T4 — V/commands/api/MakercheckersApiResource.java 102–122, K/service/PortfolioCommandSourceWritePlatformServiceImpl.java 97–156, 191–204, V/infrastructure/dataqueries/service/DatatableRejectionCleanupService.java 39–53, D/0001 7979–7982, 8293–8296.
- O20, O21 — C/batch/service/BatchApiServiceImpl.java 105–160, 240–255, 291, 331–354, F/filters/IdempotencyStoreBatchFilter.java 32–62, K/configuration/RetryConfigurationAssembler.java 89–107, K/service/SynchronousCommandProcessingService.java 92–105, 152–214, 231–262.
- O22 — import lines in the call-site index below and the five preceding lines at each call. O23, O24 — V/interoperation/service/InteropServiceImpl.java 516–540. O25 — V/batch/command/internal/CreateAccountTransferCommandStrategy.java 55–57.
- O26, I5, T8, R6 — G/domain/GlobalConfigurationRepositoryWrapper.java 37–153, GlobalConfigurationProperty.java 47–68, A/domain/ConfigurationDomainServiceJpa.java 404–406, 461–466, 668–676.
- O27, O28 — A/api/GlobalConfigurationApiResource.java 121–166, A/handler/UpdateGlobalConfigurationCommandHandler.java 33–41, A/service/GlobalConfigurationWritePlatformServiceJpaRepositoryImpl.java 54–79, GlobalConfigurationPropertyUpdateService.java 44–95, G/data/GlobalConfigurationDataValidator.java 58–109. O29 — A/api/InternalConfigurationsApiResource.java 43–95.
- O30, O31 — J/api/SchedulerJobApiResource.java 204–255, J/handler/JobUpdateCommandHandler.java 37–55, UpdateJobDetailCommandhandler.java 38, J/service/SchedulerWritePlatformServiceJpaRepositoryImpl.java 79–164.
- O32, T7 — J/service/JobSchedulerServiceImpl.java 55–82, JobRegisterServiceImpl.java 128–137, 156–240, 281–305, 368–412.
- O33 — J/api/SchedulerJobApiResource.java 167–201, J/handler/JobExecuteCommandHandler.java 39–49, J/service/JobRegisterServiceImpl.java 92–124, 249–263. O34 — J/service/executealldirtyjobs/ExecuteAllDirtyJobsTasklet.java 34–52, J/domain/ScheduledJobDetailRepository.java 44–45.
- O35, T7, R5 — J/domain/ScheduledJobDetailRepository.java 37–42, J/service/SchedulerVetoer.java 46–62, SchedulerWritePlatformServiceJpaRepositoryImpl.java 166–199, JobRegisterServiceImpl.java 368–388, JobStarter.java 66–129, SchedulerJobListener.java 60–115.
- O37, I6 — J/service/StuckJobListener.java 46–89, StuckJobExecutorServiceImpl.java 49–85, 104–106, J/domain/JobExecutionRepository.java 51–71, 102–126.
- O38, O39, O40, O41, I7 — V/commands/service/AuditReadPlatformServiceImpl.java 106, 194–214, 280–396, 636–741, AuditColumns.java 84–98.
- O42, R2 — D/0001 3047–3075, D/0036_add_audit_entries_and_rework_command_source_datetime_fields.xml 25–50, D/0061 25–58, D/0072_add_result_and_status_to_command_source.xml 28–67, D/0073_add_result_status_code_to_command_source.xml 27–34, D/0075 30–59, D/0117_set_datetime_precision.xml 25, 107–110, D/0173_user_change_pwd.xml 25–31, D/0277_add_result_columns_to_command_source.xml 25–51, D/0282 36–71, D/0299_add_version_to_command_source.xml 40–115.
- O43 — fineract-working-capital-loan/src/main/resources/db/changelog/tenant/module/workingcapitalloan/parts/0084_wc_loan_missing_command_permissions.xml 86–94.
- O44 — D/0288_add_is_force_transaction_to_savings_transaction.xml 40–66. O45 — fineract-loan/src/main/resources/db/changelog/tenant/module/loan/parts/1036_link_unlinked_charge_adjustments.xml 72–99, 121–148.
- O46, O47 — fineract-provider/src/main/resources/sql/migrations/sample_data/barebones_db.sql 3737–3739, 3775–3777 and load_sample_data.sql 3909–3911, 3947–3949, 4022.
- O48, R6 — C/infrastructure/cache/service/RuntimeDelegatingCacheManager.java 74–134, TransactionBoundCacheManager.java 48–67.
- R1 — S/infrastructure/security/filter/TenantAwareAuthenticationFilter.java 56, TenantAwareBasicAuthenticationFilter.java 130, OidcTenantAwareFilter.java 75, 106–123, F/service/database/TomcatJdbcDataSourcePerTenantService.java 66–78, J/service/JobStarter.java 84–102, K/service/IdempotencyKeyGenerator.java 24–30.
- R3, T1, T6 — F/service/database/DataSourcePerTenantServiceFactory.java 96, P 540, F/persistence/ExtendedJpaTransactionManager.java 74–115, V/infrastructure/core/config/jpa/JPAConfig.java 100, K/domain/CommandSource.java 206–209, K/service/CommandSourceService.java 76–87, 143–155, 203–211, K/domain/CommandSourceRepository.java 29–42.

O2 and O22–O25 call-site index from production Java source, with module expansion as above.

```
fineract-account-transfer/portfolio/account/api/AccountTransfersApiResource.java:96,160,176
fineract-accounting/accounting/accrual/api/AccrualAccountingApiResource.java:64
fineract-accounting/accounting/financialactivityaccount/api/FinancialActivityAccountsApiResource.java:130,146,157
fineract-accounting/accounting/glaccount/api/GLAccountsApiResource.java:194,210,223
fineract-accounting/accounting/provisioning/api/ProvisioningEntriesApiResource.java:93,150,152
fineract-accounting/accounting/rule/api/AccountingRuleApiResource.java:172,188,201
fineract-branch/organisation/teller/api/TellerApiResource.java:107,122,131,207,224,238,256,274
fineract-cob/cob/api/ConfigureBusinessStepApiResource.java:90
fineract-fund/portfolio/fund/api/FundsApiResource.java:79,103
fineract-investor/investor/api/ExternalAssetOwnerLoanProductAttributesApiResource.java:90,128,146
fineract-investor/investor/api/ExternalAssetOwnersApiResource.java:123,141,157,174,279,303
fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorApiResource.java:72,139,159,171,186
fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorsApiResource.java:114,134,158,184,200,219,242,267
fineract-loan-origination/portfolio/loanorigination/api/WorkingCapitalLoanOriginatorsApiResource.java:117,136,160,186,203,222,245,270
fineract-loan/portfolio/delinquency/api/DelinquencyApiResource.java:106,124,138,197,216,231
fineract-loan/portfolio/interestpauses/api/LoanInterestPauseApiResource.java:78,97,140,158,179,199
fineract-loan/portfolio/loanaccount/api/LoanScheduleApiResource.java:95
fineract-loan/portfolio/loanaccount/guarantor/api/GuarantorsApiResource.java:142,154,164
fineract-loan/portfolio/loanaccount/rescheduleloan/api/RescheduleLoansApiResource.java:127,158
fineract-loan/portfolio/loanproduct/api/LoanProductsApiResource.java:210,355
fineract-provider/accounting/journalentry/api/JournalEntriesApiResource.java:219,223,226,247
fineract-provider/adhocquery/api/AdHocApiResource.java:93,116,129
fineract-provider/batch/command/internal/CreateAccountTransferCommandStrategy.java:57
fineract-provider/infrastructure/accountnumberformat/api/AccountNumberFormatsApiResource.java:140,160,176
fineract-provider/infrastructure/bulkimport/importhandler/chartofaccounts/ChartOfAccountsImportHandler.java:174,195
fineract-provider/infrastructure/bulkimport/importhandler/client/ClientEntityImportHandler.java:193
fineract-provider/infrastructure/bulkimport/importhandler/client/ClientPersonImportHandler.java:182
fineract-provider/infrastructure/bulkimport/importhandler/fixeddeposits/FixedDepositImportHandler.java:365,390,403,418
fineract-provider/infrastructure/bulkimport/importhandler/fixeddeposits/FixedDepositTransactionImportHandler.java:170
fineract-provider/infrastructure/bulkimport/importhandler/guarantor/GuarantorImportHandler.java:149
fineract-provider/infrastructure/bulkimport/importhandler/journalentry/JournalEntriesImportHandler.java:245
fineract-provider/infrastructure/bulkimport/importhandler/loan/LoanImportHandler.java:502,520,528,545,579
fineract-provider/infrastructure/bulkimport/importhandler/loanrepayment/LoanRepaymentImportHandler.java:141
fineract-provider/infrastructure/bulkimport/importhandler/recurringdeposit/RecurringDepositImportHandler.java:369,384,400
fineract-provider/infrastructure/bulkimport/importhandler/recurringdeposit/RecurringDepositTransactionImportHandler.java:167
fineract-provider/infrastructure/bulkimport/importhandler/savings/SavingsImportHandler.java:369,384,400
fineract-provider/infrastructure/bulkimport/importhandler/savings/SavingsTransactionImportHandler.java:197
fineract-provider/infrastructure/bulkimport/importhandler/sharedaccount/SharedAccountImportHandler.java:175
fineract-provider/infrastructure/bulkimport/importhandler/users/UserImportHandler.java:130
fineract-provider/infrastructure/campaigns/email/api/EmailApiResource.java:170,199,213
fineract-provider/infrastructure/campaigns/email/api/EmailCampaignApiResource.java:121,138,157,160,163,220
fineract-provider/infrastructure/campaigns/email/api/EmailConfigurationApiResource.java:79
fineract-provider/infrastructure/campaigns/sms/api/SmsCampaignApiResource.java:116,162,200,208,209,211
fineract-provider/infrastructure/codes/api/CodeValuesApiResource.java:115,135,150,197,215,229
fineract-provider/infrastructure/codes/api/CodesApiResource.java:91,140,154
fineract-provider/infrastructure/configuration/api/ExternalServicesConfigurationApiResource.java:97
fineract-provider/infrastructure/configuration/api/GlobalConfigurationApiResource.java:138,164
fineract-provider/infrastructure/creditbureau/api/CreditBureauConfigurationApiResource.java:156,170,187,204,221,238
fineract-provider/infrastructure/creditbureau/api/CreditBureauIntegrationApiResource.java:89,122,155
fineract-provider/infrastructure/dataqueries/api/DatatablesApiResource.java:156,172,188,208,357,378,402,421,440
fineract-provider/infrastructure/dataqueries/api/EntityDatatableChecksApiResource.java:107,124
fineract-provider/infrastructure/dataqueries/api/ReportsApiResource.java:140,155,169
fineract-provider/infrastructure/entityaccess/api/FineractEntityApiResource.java:107,121,135
fineract-provider/infrastructure/jobs/api/InlineJobApiResource.java:61
fineract-provider/infrastructure/jobs/api/SchedulerJobApiResource.java:250
fineract-provider/infrastructure/reportmailingjob/api/ReportMailingJobApiResource.java:92,108,123
fineract-provider/infrastructure/sms/api/SmsApiResource.java:86,125,134
fineract-provider/infrastructure/survey/api/LikelihoodApiResource.java:101
fineract-provider/infrastructure/survey/api/SurveyApiResource.java:117,159,175
fineract-provider/interoperation/api/InteropApiResource.java:179,200,217,235,267,297,340
fineract-provider/interoperation/service/InteropServiceImpl.java:524,537
fineract-provider/organisation/holiday/api/HolidaysApiResource.java:89,117,161,174
fineract-provider/organisation/office/api/OfficeTransactionsApiResource.java:90,104
fineract-provider/organisation/provisioning/api/ProvisioningCategoryApiResource.java:69,81,90
fineract-provider/organisation/provisioning/api/ProvisioningCriteriaApiResource.java:114,131,143
fineract-provider/portfolio/accounts/api/AccountsApiResource.java:134,170,187
fineract-provider/portfolio/client/api/ClientChargesApiResource.java:167,194,200,218
fineract-provider/portfolio/client/api/ClientTransactionsApiResource.java:297
fineract-provider/portfolio/client/api/ClientsApiResource.java:185,543,554,573
fineract-provider/portfolio/collateral/api/CollateralsApiResource.java:132,148,160
fineract-provider/portfolio/collectionsheet/api/CollectionSheetApiResource.java:88
fineract-provider/portfolio/loanaccount/api/BulkLoansApiResource.java:110
fineract-provider/portfolio/loanaccount/api/LoanChargesApiResource.java:440,474,478,482,501,504,507,530
fineract-provider/portfolio/loanaccount/api/LoanDisbursementDetailApiResource.java:70,84
fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:639,775,789
fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:595,710,1348,1357,1408,1436,1445,1461
fineract-provider/portfolio/products/api/ProductsApiResource.java:148,164,183
fineract-provider/portfolio/rate/api/RateApiResource.java:86,109
fineract-provider/portfolio/repaymentwithpostdatedchecks/api/RepaymentWithPostDatedChecksApiResource.java:111,126
fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:207,361,406,409,412,415,418,421,424,427,430,464
fineract-provider/portfolio/savings/api/FixedDepositProductsApiResource.java:135,154,351
fineract-provider/portfolio/savings/api/RecurringDepositAccountTransactionsApiResource.java:177,180,218,222
fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:185,282,333,336,339,342,345,348,352,355,358,361,396
fineract-provider/portfolio/savings/api/RecurringDepositProductsApiResource.java:131,151,331
fineract-provider/portfolio/shareproducts/api/ShareDividendApiResource.java:126,147,160
fineract-provider/useradministration/api/PasswordPreferencesApiResource.java:97
fineract-provider/useradministration/api/PermissionsApiResource.java:113
fineract-provider/useradministration/api/RolesApiResource.java:112,161,164,185,225,246
fineract-provider/useradministration/api/UsersApiResource.java:170,192,215,234
fineract-savings/portfolio/savings/api/FixedDepositAccountTransactionsApiResource.java:153,156,192,196
fineract-savings/portfolio/savings/api/SavingsAccountChargesApiResource.java:189,210,240,247,254,278
fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:324,384
fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:165,181,261,286,289,292,295,298,301,304,307,310,506,513,532,535,538,541,544,547,550,553,556,559,563,567,570,573,576,579,582,604
fineract-savings/portfolio/savings/api/SavingsProductsApiResource.java:118,137,303
fineract-security/infrastructure/security/api/TwoFactorApiResource.java:110
fineract-security/infrastructure/security/api/TwoFactorConfigurationApiResource.java:77
fineract-tax/portfolio/tax/api/TaxComponentApiResource.java:110,127
fineract-tax/portfolio/tax/api/TaxGroupApiResource.java:113,127
fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:145,197,309,320,349,388,424
fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanBreachActionApiResource.java:140
fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanChargesApiResource.java:299,322
fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanDelinquencyActionApiResource.java:99
fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanNearBreachActionApiResource.java:94
fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:279,440
fineract-working-capital-loan/portfolio/workingcapitalloanbreach/api/WorkingCapitalBreachApiResource.java:104,117,128
fineract-working-capital-loan/portfolio/workingcapitalloannearbreach/api/WorkingCapitalNearBreachApiResource.java:85,98,109
fineract-working-capital-loan/portfolio/workingcapitalloanproduct/api/WorkingCapitalLoanProductApiResource.java:96,161,181,233
```

### Limits of the reading
I followed the common legacy service and indexed direct submission sites. I did not trace each API's input branches, every import continuation, all permission administration, every individual handler's business records, independent commits, listeners or downstream systems. I did not establish every possible indirect caller through reflection, plugins, external programs or operator SQL. I did not follow the typed command store beyond the job routes, inspect historical demo backups or old schema dumps, or read test fixtures as runtime paths. I found no local runtime evidence of the deployed tenant mappings, active settings, actual transaction outcomes, selected database collation, clock behavior or delivery of a particular acknowledgement. I did not run the application or consult external framework manuals.
