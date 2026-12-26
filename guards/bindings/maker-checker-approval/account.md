<!-- SPDX-License-Identifier: Apache-2.0 -->

## Held

### H1 Submitted change
Within a tenant each submission has a generated number, version, action and entity, request URL and body, masking flag, repeat key (up to 63 characters), maker and UTC time, optional checker and UTC time, client address and space for a job name. Targets include office, group, client, loan, savings, product, transaction, resource, subresource, credit bureau and organisation bureau, with external IDs for loan, resource and subresource. The initial save copies the external loan ID but does not set job name or the other two external IDs. Status is invalid (0 or unrecognised), processed (1), awaiting approval (2), rejected (3), under processing (4) or error (5).

### H2 Outcome
The same record holds response code and text and separate returned identifiers for the targets above except bureaus. Two flags distinguish preserved inputs and recorded outputs. Older records can carry outputs in the original fields. A checker with processed status counts as checked. A response code alone does not determine status.

### H3 Task and settings
A task code joins action and entity with an underscore. Each permission has an ID, code, grouping, action, entity and approval switch. Tenant settings have IDs, names and enabled values. The overall maker-checker and separate same-maker-checker switches start off. The settings snapshot is keyed by tenant and contains a map by name. Running jobs have an updates-allowed flag.

### H4 People and authority
A user ID identifies both maker and checker. The signed-in account supplies roles, each with a set of permissions. ALL_FUNCTIONS counts for every permission including CHECKER_SUPER_USER. A task checker code appends _CHECKER. The approval test uppercases the task first. The account also carries office, password renewal and account state. The stored maker points to the user by ID.

### H5 Work in progress
A request can carry a repeat key, command number, response-storage flag and last failure class. An execution separately retains the current input, approval Boolean, last record, attempt failure, enclosing-batch flag and result reaching commit. The business result can request rollback. The business records themselves depend on the task and can be written before the approval decision.

### H6 Typed requests
A separate command carries its payload, ID, key and additional key discriminator. Its execution has a response, error, skip flag and state including under processing, processed, error and unknown. The database store also keeps creation time and response status. These records use a separate lookup from H1.

## Operations

### O1 Submit a task
1. A caller supplies action, entity, targets, body and optional key. Read the current account. Missing authentication or a required password renewal stops here except for the own-password exemption in O3.
2. Route own-account changes to O2 or O3. Otherwise test absence of task authority and presence of either checker authority. If both tests pass use O4 immediately.
3. Require task authority. Read the task setting by I4. If enabled and the caller lacks checker super-user authority, look for I2. Any match stops as a duplicate. A caller with both task and checker authority stays on this submission path.
4. Read blocking jobs by I6, parse the request and pass it to O9 with approval false. Refusals and parsing failures here create no command. The first setting read does not supply the later decision in O11.

### O2 Update own details
For a user update targeting the signed-in ID, skip the task, checker-only and duplicate tests, check jobs, parse and start O9 with approval true. O28 still applies inside the write. A refusal before O9 leaves no record.

### O3 Change own password
For the password action targeting the signed-in user, allow the account read despite required renewal. Take the same jobs and parsing steps with approval true. The write validates the change and saves changed credentials and applicable password history. A write error goes through O14.

### O4 Send a task again as checker only
Search I2 without first reading the overall switch. No match refuses initiation. With a match pass its number to O5, which reads again. The new body is used for comparison. Execution uses the stored request.

### O5 Approve from the inbox
An approval request supplies an audit number and a trimmed case-insensitive action. An unknown action stops. O4 can supply the number directly.
1. Run O6. Read blocking jobs.
2. Rebuild action, entity, identifiers, URL and key from the selected record. Parse its stored body and build the input including command number and stored job name.
3. Start O9 with approval true. No change is saved by the approval read itself. Missing, refused, blocked or unparseable entries stop before execution.

### O6 Decide whether an inbox action can proceed
Read I1. Refuse missing or any status except awaiting approval. Read the signed-in user and require checker super-user or the task checker permission from H1. Read the same-maker setting. If off and the user lacks checker super-user authority, refuse a missing maker or equal IDs. Otherwise return the record. No task-maker permission or overall switch is requested here. A failed read or test leaves the entry as found.

### O7 Reject
On reject by number run O6, check jobs, read the user again, set checker, UTC time and rejected status, then save. Invoke each cleanup in turn. For creation of a datatable, parse its name from the stored body and drop it if present. Return the number. A refusal leaves the entry untouched. A save failure stops cleanup. Cleanup can fail after a standalone save has completed.

### O8 Delete
On delete by number run O6 and check jobs inside a transaction, then delete by number and return it. A refusal or transaction rollback leaves no deletion by this request. This path runs no rejection cleanup.

### O9 Select a record for an attempt
1. Clear this attempt's commit result and turn off response storage. Read the request command number, then if absent the previous execution record's number. Either makes this a retry. Otherwise use the input command number if present.
2. With a number load I1 and use its key. Without one use the supplied command key, request key or a generated UUID in that order. Run O10 using the incoming action and entity. The key lookup does not replace the record selected by number.
3. Read the signed-in user for this action again. For a new record build H1 with that maker, current time, preserved inputs, under-processing status and no checker. For configured masking of a nonempty object replace selected present values with *** and serialize, or empty the whole body for full masking. Mark it masked even if no selected field matched. Use {} for null stored text. Execution retains the original input.
4. Outside an enclosing batch insert and flush the new record. A recognised unique-key conflict reports processing in progress. In an enclosing batch retain the new record in memory. Remember the selected record, place its number in request scope when available, enable response storage and enter O11. Errors before a first record is remembered have no final record save. A later attempt can still have a previous record in memory.

### O10 Decide a repeat by key
Read I3. Absence, waiting, rejected or invalid status lets the attempt continue. Under processing stops it if there is no last failure or the failure is itself an in-progress refusal. Otherwise it continues. The request's last failure takes precedence over the execution's. Processed signals stored success. Error signals stored failure unless retrying by O9's first two sources. These exits precede the handler. A fresh submission that continues still tries an insert.

### O11 Run and decide the write
1. Select a handler by I7. In the transaction run it with the current input. It can write business records, fail, or return identifiers and a rollback flag.
2. Read I4 for the task on the selected H1 record. If enabled or the result requests rollback, test the carried approval flag and the executing user's checker super-user authority. Either sets checker to that user, UTC check time and processed status. Otherwise take O12. If neither setting nor rollback flag calls for approval, proceed without changing checker fields.
3. Set response 200, copy returned IDs, mark outputs written, serialize the result, set processed and arrange O15's commit callback. Save and flush the record in the business transaction. A failed attempt goes to O13 or O14.
4. On return store the saved number. A missing number throws here, even if the business transaction has already committed. Then clear the rollback indication in the outgoing result and publish a success hook, deferred until commit for a synchronized enclosing batch. Hook construction or publication exceptions are logged. Return the result. The enclosing transaction still determines durability.

### O12 Wait for approval
A masked submission raises a domain error and follows O14. Otherwise change only status to awaiting approval in memory and throw a rollback exception carrying command and target numbers and rollback true. Participating writes roll back. Map the exception to a response, copy code and message to the record and, outside an enclosing batch, separately save and flush it. Publish the error hook and rethrow. The web mapping returns JSON with HTTP 200. This exception skips ordinary final error storage. A failed separate save can leave the initial insertion and can be retried by O13 before final failure handling.

### O13 Retry an attempt
Outside an enclosing batch remember each runtime failure class and let the configured retry policy repeat O9 for matching failures. Keep the original approval decision, wrapper and input. Repeat O9. With no request number or remembered number, an early failure can lead back to the input number or a fresh insertion. Repeat the key test, user read and, if reached, handler and task read. O6 and O1's early tests are outside this loop. Stop on success, a nonmatching failure or exhaustion. O12 has its own final exit.

### O14 Record a final failure
Map the runtime failure. Without a remembered record return the failure. Otherwise obtain error details. Outside an enclosing batch set response code and body on the remembered object, changing status to error only for a code other than 200. This uses the object's then-current fields, including any checker and output changes already made. Use O16 for recoverable errors, otherwise save and flush. On a version conflict use O15. Another save failure publishes an error hook and propagates. Otherwise publish the error hook and propagate the mapped failure. Rollback undoes participating writes. This says nothing about independent transactions, physical schema changes or effects at other parties.

### O15 Resolve a failure-save conflict
Before commit of a synchronized standalone attempt retain the successful result. When O14 encounters a version conflict reload I1. Missing stops with lookup failure. If not processed, leave the current record and continue error handling. If processed, publish the success hook only if this attempt retained a result, then signal stored success using the reloaded record. This path does not rerun the write.

### O16 Free a repeat key after failure
The tenant's enabled list supplies trimmed comma-separated codes, empty if disabled or blank. A marked recoverable exception qualifies, as does a configured platform error code or a nonempty validation list whose codes all qualify. With a number append _RE and that number, reducing an overlong original key to the first 40 hexadecimal SHA-256 characters. Save and flush. Without a number use the original key. Restore the original key on failure, retry with it on a recognised collision, and fall back to ordinary storage on other non-version failures. Version conflicts go to O15.

### O17 Capture a web response
Read the configured key header before the call. Missing or blank can cause a warning. Wrap JSON requests. After normal return, if a command number and enabled flag remain, and the wrapped response is JSON or has status 201–299, reread by number. Replace only response code and text, flush in a transaction, then copy the wrapped body out. Missing number or record skips storage. Failure can occur after O11 committed.

### O18 Capture a batch response
Take any matching header by exact name, run the subrequest, then with a command number and storage flag perform the same response update using the subresponse status and body without the web content tests. An exception before return skips this step.

### O19 Run a batch without one transaction
Build the dependency tree and execute requests through their URL and method strategies with separate attribute maps initially copied from headers. Clear each map in a finally step. Each submission can complete O1–O18 separately. A bad reference produces an error response. Later failures do not undo prior standalone commits.

### O20 Run a batch in one transaction
Set enclosing mode, begin a transaction and run the tree with fresh subrequest attributes. Flush before calls in a writable transaction. O9 defers new insertion, O13 is replaced by whole-batch retry and O12 and O14 omit separate saves. A non-200 mapped exception marks rollback and interrupts execution. A participating rollback can also prevent commit with a 200 response. A rollback discards participating changes including new waiting entries. Retry clears accumulated responses and runs the transaction again. On exhaustion return error responses or propagate the failure. Reset transaction and batch context on exit.

### O21 List the approval inbox
Read the current account and office hierarchy. Search status 2 with requested action, entity prefix, maker, dates, username, submitted and returned targets. For limited checkers join their roles to checker codes whose action after removing _CHECKER and entity match. Return matches in number then maker-name order, optionally including stored JSON. No maker comparison is made by this list.

### O22 Build an inbox search form
Read user options and distinct non-read actions and entities, restricted to assigned checker codes for limited checkers. Return options without processing statuses. No entry is reserved.

### O23 List audit history
Apply office scope and supplied filters including checker and numeric status. Return newest numbers first up to the page limit. Invalid status text is refused. This read and O21–O25 leave records untouched.

### O24 Page through audit history
Validate order, direction and pagination, apply office scope and filters and use requested order or descending number, then the requested limit. Return the page or a validation or query error.

### O25 Read one audit
Read user hierarchy and join the numbered change to people, targets and status labels. Missing or out-of-scope gives not found. Return submitted and returned details including stored JSON.

### O26 Change approval for tasks
Within O11 authenticate, load all permissions and parse the supplied code-to-Boolean map. Resolve each by I5. Refuse checker suffixes, READ_ prefixes and the special grouping. For each changed switch save and flush and include it in the change list. Return the list through O11. A failure rolls back participating updates, including earlier entries in the map. User cache eviction is requested.

### O27 Change a tenant setting
A request by number supplies that number directly. A request by name first resolves the setting to its number. Inside O11 validate, load by number, refuse locked settings after product creation and validate allowed values. Apply changed fields including enabled. For changes evict the tenant snapshot, schedule another eviction after synchronized commit and save. Return changes through O11. No change skips save. Missing or invalid settings and failed saves stop the write.

### O28 Change a user's roles or office
Read the current account, validate input, load the target, calculate changes and refuse changing one's own roles or office without ALL_FUNCTIONS. Resolve changed office and staff, then each supplied role ID into a set. A nonempty set replaces roles. An empty set leaves them in place. Save changed account and applicable password history. Missing references and validation errors interrupt O11. User cache eviction is requested.

### O29 Create a user
Validate the request, resolve office, role set and optional staff, construct the user, apply first-login reset policy and hand off creation with the email choice. Return the new ID through O11. Missing references and validation or persistence failures stop creation.

### O30 Remove a user
Load by ID, refuse absent, already deleted or system accounts, mark deleted and disabled and save. Existing maker and checker references retain their IDs.

### O31 Change role permissions
Read caller and role. Managing a role holding ALL_FUNCTIONS requires that grant. Load all permissions, parse the map and resolve each code by I5. New grants require the caller's authority, with ALL_FUNCTIONS_READ also accepted for reads. Add or remove each selection, flush the role if changed and return changes. A refusal or error rolls back participating changes. Request user cache eviction.

### O32 Create a role
Validate and save the new role, returning its number or an error through the submission. Permission edits have their own O31 request.

### O33 Edit a role
Load the role, apply management restrictions and changed details, flush changes and request user cache eviction. Missing, refused or failed edits do not commit through O11.

### O34 Disable a role
Load and authorize management. Count associated users. Any association refuses disabling. Otherwise mark disabled and flush.

### O35 Enable a role
Load and authorize management, mark enabled and flush. O34 and O35 return the role number or propagate the failure to O11.

### O36 Delete a role
Load and authorize management, count associated users and refuse a positive count. Otherwise delete and return its ID through O11.

### O37 Register a datatable
Validate registration, insert the registration, then create permissions for create, read, update, delete and the three write checkers. Enable the approval switch on the three ordinary writes. A survey registration also inserts a disabled configuration and evicts the snapshot. Integrity errors go to the registration error handler.

### O38 Deregister a datatable
Validate registration, remove role grants for the seven codes, then the permissions, registration and same-named configuration. Evict the snapshot. A failed transaction rolls back participating deletes.

### O39 Create a report
Validate and save the report then create its named read permission. Return through O11.

### O40 Rename a report
Load by number, apply changes, look up the previous read code when the name changes and save its renamed permission if present. Missing permission logs a warning and allows the report change.

### O41 Delete a report
Refuse a core report. Find its read permission, delete the report, then if the permission exists remove it from all associated roles, save them together and delete the permission. Missing permission gives a warning. O39–O41 share the submitting transaction's outcome.

### O42 Create an active client
After initial client writes, validate parent group and datatable rules and require client activation authority. Read activation approval and set a rollback request if enabled without checker super-user authority. Save the client, run O44 if applicable, handle additional data and combine both rollback requests by logical OR. Return this to O11. Failure interrupts the parent write.

### O43 Activate an existing client
During activation request O44 for an active client with a savings product. Pass the savings rollback indication back with the client result to O11. Without that opening the empty result supplies no rollback request.

### O44 Open savings during activation
Use the client's activating user as applicant. Require savings activation permission and compute the rollback request from that task and that user's checker super-user authority. Assemble, approve and activate the account, process balance and post-activation work, flush, number it and post journal entries. Return account ID and rollback request. Look up the returned account and attach its ID to the client, clearing the product. Failures interrupt the parent transaction.

### O45 Create related datatable entries
Read the current user. For each item require registered name and data, require its create permission, read its task approval and remember whether any was enabled, then create the entry against the parent ID. Prefix validation errors with the datatable name and stop. Return the accumulated Boolean, false for no items. The six callers below discard this return value. The parent transaction determines the participating writes.

### O46 Create an active center
After the typed task test in O48, flush the active center, require activation permission and compute whether activation needs approval for this user. Finish the shared creation work. A true result throws and rolls back the participating creation. Otherwise return the center result.

### O47 Create a group with related actions
After O48, for an active group flush, validate group rules and require activation authority. Set a Boolean from activation approval and absence of checker super-user authority. If active clients are present require association authority and replace the Boolean with the association decision. Save the group. A final true value throws. Otherwise continue including O45 when supplied. Errors roll back the participating creation.

### O48 Test a typed group or center task
Before the business call read I4 for the action and entity, using the requested grouping type for shared actions. When enabled read the user and refuse anyone without checker super-user authority. Otherwise run the business call. This test creates no H1 waiting record. O46 and O47 make further decisions inside creation.

### O49 Dispatch a typed request synchronously
On each invocation create fresh work state, run before hooks, return a supplied response if execution is skipped, otherwise select the handler, run it, set response and processed state and run after hooks. On exception record the error in the context, run error hooks and propagate. O52–O54 describe the installed hooks when enabled.

### O50 Dispatch a typed request asynchronously
Submit the before, skip, handler, processed and after sequence to a future. Completion with failure invokes error handling. The caller waits up to the configured timeout. A wait failure is separate from the worker's completion.

### O51 Dispatch through the event queue
Publish a command event and wait by joining its future. The consumer runs before hooks and either returns the skipped response or executes the handler, sets processed and invokes after hooks. Errors run error hooks and complete exceptionally.

### O52 Claim or replay a typed request
With a key and valid discriminator try to insert an under-processing claim, supplying creation time if missing. Success supplies the command ID. On duplicate suppress execution and further hooks and load the replay. Running and expired claims give distinct refusals. For other states require identical serialized payload. An error returns stored failure, processed returns the response or signals stored response text, and other states or mismatches conflict. No claim is taken for an empty key.

### O53 Store typed audit state
Before execution unless skipped, copy initiating username to executing username, set times and store under processing. After success store the response and processed state with refreshed times. On error unless skipped set error state, message and times and store. Database storage maps the command and optional response, saves and copies back its ID. Retry fallback rethrows duplicates and optionally writes the command to a file for other failures.

### O54 Record a typed response
With a nonblank key header and a completed response, read the claimed key and discriminator. Skip an unclaimed request. Update response status and body only where the stored response is null. An empty or blank body, a missing or non-JSON content type or invalid JSON gives a null body, so the status can be stored alone. Log storage failures and copy the wrapped body out even on failure. It does not set processed. A missing match leaves storage unchanged.

### O55 Purge completed commands
The scheduled step reads retention days, subtracts them from current UTC time and bulk deletes processed records with a non-null made time at or before the cutoff. It logs caught errors and returns finished. The surrounding transaction determines the delete outcome.

### O56 Initialize a tenant
Schema and seed changes create identity and user references, seed the two switches disabled and install permission data. Migration fills null repeat keys with UUIDs and adds composite uniqueness. Later migrations add result fields and a version initially 1. A failed migration's applied extent depends on the migration runner and database.

### O57 Rename a working capital task
If the entity column exists the migration changes every occurrence of the old working capital loan transaction entity spelling to WORKINGCAPITALLOANTRANSACTION, independent of status. Otherwise the change is marked run. Later task codes use the new spelling.

### O58 Backfill forced withdrawals
For unmarked savings withdrawals the migration searches force-withdrawal commands on the same account. Match a returned transaction number, using the original number for old records and excluding preserved inputs without results. A match sets the withdrawal flag. No command is changed.

### O59 Link prior loan adjustments
Migration follows adjustment relationships and matching loan adjustment command URLs for unreversed unlinked adjustments, up to depth 100. It uses the resulting ancestry to insert loan relationships. It reads the command history without changing its status.

### O60 Create teller
The API passes the selected action, targets and request data to O1.

### O61 Update teller
The API passes the selected action, targets and request data to O1.

### O62 Delete teller
The API passes the selected action, targets and request data to O1.

### O63 Create cashier
The API passes the selected action, targets and request data to O1.

### O64 Update cashier
The API passes the selected action, targets and request data to O1.

### O65 Delete cashier
The API passes the selected action, targets and request data to O1.

### O66 Allocate cash to cashier
The API passes the selected action, targets and request data to O1.

### O67 Settle cash from cashier
The API passes the selected action, targets and request data to O1.

### O68 Attach originator to loan
The API passes the selected action, targets and request data to O1.

### O69 Attach originator to loan by originator external ID
The API passes the selected action, targets and request data to O1.

### O70 Attach originator to loan by loan external ID
The API passes the selected action, targets and request data to O1.

### O71 Attach originator to loan by external IDs
The API passes the selected action, targets and request data to O1.

### O72 Detach originator from loan
The API passes the selected action, targets and request data to O1.

### O73 Detach originator from loan by originator external ID
The API passes the selected action, targets and request data to O1.

### O74 Detach originator from loan by loan external ID
The API passes the selected action, targets and request data to O1.

### O75 Detach originator from loan by external IDs
The API passes the selected action, targets and request data to O1.

### O76 Create loan originator
The API passes the selected action, targets and request data to O1.

### O77 Update loan originator
The API passes the selected action, targets and request data to O1.

### O78 Update by external ID
The API passes the selected action, targets and request data to O1.

### O79 Delete loan originator
The API passes the selected action, targets and request data to O1.

### O80 Delete by external ID
The API passes the selected action, targets and request data to O1.

### O81 Attach originator to working capital loan
The API passes the selected action, targets and request data to O1.

### O82 Attach originator to working capital loan by originator external ID
The API passes the selected action, targets and request data to O1.

### O83 Attach originator to working capital loan by loan external ID
The API passes the selected action, targets and request data to O1.

### O84 Attach originator to working capital loan by both external IDs
The API passes the selected action, targets and request data to O1.

### O85 Detach originator from working capital loan
The API passes the selected action, targets and request data to O1.

### O86 Detach originator from working capital loan by originator external ID
The API passes the selected action, targets and request data to O1.

### O87 Detach originator from working capital loan by loan external ID
The API passes the selected action, targets and request data to O1.

### O88 Detach originator from working capital loan by both external IDs
The API passes the selected action, targets and request data to O1.

### O89 Create account transfer
The API passes the selected action, targets and request data to O1.

### O90 Refund by transfer
The API passes the selected action, targets and request data to O1.

### O91 Undo account transfer
The API passes the selected action, targets and request data to O1.

### O92 Execute periodic accrual accounting
The API passes the selected action, targets and request data to O1.

### O93 Update job business step config
The API passes the selected action, targets and request data to O1.

### O94 Transfer by loan ID
The API passes the selected action, targets and request data to O1.

### O95 Transfer by external loan ID
The API passes the selected action, targets and request data to O1.

### O96 Transfer by transfer ID
The API passes the selected action, targets and request data to O1.

### O97 Transfer by external transfer ID
The API passes the selected action, targets and request data to O1.

### O98 Update loan attribute
The API passes the selected action, targets and request data to O1.

### O99 Create external asset owner
The API passes the selected action, targets and request data to O1.

### O100 Post external asset owner loan product attribute
The API passes the selected action, targets and request data to O1.

### O101 Update loan product attribute
The API passes the selected action, targets and request data to O1.

### O102 Delete loan product attribute
The API passes the selected action, targets and request data to O1.

### O103 Create GL account
The API passes the selected action, targets and request data to O1.

### O104 Update GL account
The API passes the selected action, targets and request data to O1.

### O105 Delete GL account
The API passes the selected action, targets and request data to O1.

### O106 Create fund
The API passes the selected action, targets and request data to O1.

### O107 Update fund
The API passes the selected action, targets and request data to O1.

### O108 Create accounting rule
The API passes the selected action, targets and request data to O1.

### O109 Update accounting rule
The API passes the selected action, targets and request data to O1.

### O110 Delete accounting rule
The API passes the selected action, targets and request data to O1.

### O111 Update two-factor configuration
The API passes the selected action, targets and request data to O1.

### O112 Invalidate two-factor access token
The API passes the selected action, targets and request data to O1.

### O113 Create provisioning entries
The API passes the selected action, targets and request data to O1.

### O114 Create provisioning journal entry
The API passes the selected action, targets and request data to O1.

### O115 Recreate provisioning entry
The API passes the selected action, targets and request data to O1.

### O116 Create report
The API passes the selected action, targets and request data to O1. See O39 for the related write.

### O117 Update report
The API passes the selected action, targets and request data to O1. See O40 for the related write.

### O118 Delete report
The API passes the selected action, targets and request data to O1. See O41 for the related write.

### O119 Create entity datatable check
The API passes the selected action, targets and request data to O1.

### O120 Delete entity datatable check
The API passes the selected action, targets and request data to O1.

### O121 Create datatable
The API passes the selected action, targets and request data to O1.

### O122 Update datatable
The API passes the selected action, targets and request data to O1.

### O123 Delete datatable
The API passes the selected action, targets and request data to O1.

### O124 Register datatable
The API passes the selected action, targets and request data to O1. See O37 for the related write.

### O125 Create datatable entry
The API passes the selected action, targets and request data to O1.

### O126 Update single datatable entry
The API passes the selected action, targets and request data to O1.

### O127 Update one of several datatable entries
The API passes the selected action, targets and request data to O1.

### O128 Delete datatable entries
The API passes the selected action, targets and request data to O1.

### O129 Delete datatable entry
The API passes the selected action, targets and request data to O1.

### O130 Create office ledger mapping
The API passes the selected action, targets and request data to O1.

### O131 Update office ledger mapping
The API passes the selected action, targets and request data to O1.

### O132 Delete office ledger mapping
The API passes the selected action, targets and request data to O1.

### O133 Fill survey
The API passes the selected action, targets and request data to O1.

### O134 Register survey
The API passes the selected action, targets and request data to O1.

### O135 Delete survey entries
The API passes the selected action, targets and request data to O1.

### O136 Update likelihood
The API passes the selected action, targets and request data to O1.

### O137 Create tax component
The API passes the selected action, targets and request data to O1.

### O138 Update tax component
The API passes the selected action, targets and request data to O1.

### O139 Create tax group
The API passes the selected action, targets and request data to O1.

### O140 Update tax group
The API passes the selected action, targets and request data to O1.

### O141 Add savings account charge
The API passes the selected action, targets and request data to O1.

### O142 Update savings account charge
The API passes the selected action, targets and request data to O1.

### O143 Waive savings charge
The API passes the selected action, targets and request data to O1.

### O144 Pay savings charge
The API passes the selected action, targets and request data to O1.

### O145 Inactivate savings charge
The API passes the selected action, targets and request data to O1.

### O146 Delete savings account charge
The API passes the selected action, targets and request data to O1.

### O147 Update job detail
The API passes the selected action, targets and request data to O1.

### O148 Execute inline job
The API passes the selected action, targets and request data to O1.

### O149 Savings transaction
The API passes the selected action, targets and request data to O1.

### O150 Savings transaction adjustment
The API passes the selected action, targets and request data to O1.

### O151 Create saving product
The API passes the selected action, targets and request data to O1.

### O152 Update saving product
The API passes the selected action, targets and request data to O1.

### O153 Delete saving product
The API passes the selected action, targets and request data to O1.

### O154 Fixed deposit payment in
The API passes the selected action, targets and request data to O1.

### O155 Fixed deposit withdrawal
The API passes the selected action, targets and request data to O1.

### O156 Undo fixed deposit transaction
The API passes the selected action, targets and request data to O1.

### O157 Adjust fixed deposit transaction
The API passes the selected action, targets and request data to O1.

### O158 Submit savings application
The API passes the selected action, targets and request data to O1.

### O159 Submit GSIM application
The API passes the selected action, targets and request data to O1.

### O160 Update GSIM
The API passes the selected action, targets and request data to O1.

### O161 Reject GSIM account application
The API passes the selected action, targets and request data to O1.

### O162 Withdraw GSIM application
The API passes the selected action, targets and request data to O1.

### O163 Approve GSIM account application
The API passes the selected action, targets and request data to O1.

### O164 Undo GSIM application approval
The API passes the selected action, targets and request data to O1.

### O165 GSIM account activation
The API passes the selected action, targets and request data to O1.

### O166 GSIM interest calculation
The API passes the selected action, targets and request data to O1.

### O167 GSIM interest posting
The API passes the selected action, targets and request data to O1.

### O168 Apply GSIM annual fees
The API passes the selected action, targets and request data to O1.

### O169 Close GSIM application
The API passes the selected action, targets and request data to O1.

### O170 Change savings withholding tax
The API passes the selected action, targets and request data to O1.

### O171 Update saving account
The API passes the selected action, targets and request data to O1.

### O172 Reject savings account application
The API passes the selected action, targets and request data to O1.

### O173 Withdraw savings application
The API passes the selected action, targets and request data to O1.

### O174 Approve savings account application
The API passes the selected action, targets and request data to O1.

### O175 Undo savings account application
The API passes the selected action, targets and request data to O1.

### O176 Savings account activation
The API passes the selected action, targets and request data to O1.

### O177 Savings account interest calculation
The API passes the selected action, targets and request data to O1.

### O178 Savings account interest posting
The API passes the selected action, targets and request data to O1.

### O179 Savings account apply annual fees
The API passes the selected action, targets and request data to O1.

### O180 Close savings account application
The API passes the selected action, targets and request data to O1.

### O181 Assign savings officer
The API passes the selected action, targets and request data to O1.

### O182 Unassign savings officer
The API passes the selected action, targets and request data to O1.

### O183 Block debits from savings account
The API passes the selected action, targets and request data to O1.

### O184 Unblock debits from savings account
The API passes the selected action, targets and request data to O1.

### O185 Block credits to savings account
The API passes the selected action, targets and request data to O1.

### O186 Unblock credits to savings account
The API passes the selected action, targets and request data to O1.

### O187 Block savings account
The API passes the selected action, targets and request data to O1.

### O188 Unblock savings account
The API passes the selected action, targets and request data to O1.

### O189 Delete saving account
The API passes the selected action, targets and request data to O1.

### O190 Submit working capital loan application
The API passes the selected action, targets and request data to O1.

### O191 Mark working capital loan as fraud
The API passes the selected action, targets and request data to O1.

### O192 Modify working capital loan application
The API passes the selected action, targets and request data to O1.

### O193 Delete working capital loan application
The API passes the selected action, targets and request data to O1.

### O194 Working capital loan transition
The API passes the selected action, targets and request data to O1.

### O195 Update discount
The API passes the selected action, targets and request data to O1.

### O196 Update period payment rate
The API passes the selected action, targets and request data to O1.

### O197 Create near breach action
The API passes the selected action, targets and request data to O1.

### O198 Create delinquency action
The API passes the selected action, targets and request data to O1.

### O199 Working capital loan transaction
The API passes the selected action, targets and request data to O1.

### O200 Working capital transaction action
The API passes the selected action, targets and request data to O1.

### O201 Execute breach action
The API passes the selected action, targets and request data to O1.

### O202 Create working capital loan charge
The API passes the selected action, targets and request data to O1.

### O203 Change an existing working capital loan charge
The API passes the selected action, targets and request data to O1.

### O204 Update email configuration
The API passes the selected action, targets and request data to O1.

### O205 Create report mailing job
The API passes the selected action, targets and request data to O1.

### O206 Update report mailing job
The API passes the selected action, targets and request data to O1.

### O207 Delete report mailing job
The API passes the selected action, targets and request data to O1.

### O208 Working capital loan with datatable entries
Creation supplies its new target and list to O45 and continues without using the returned flag.

### O209 Create map
The API passes the selected action, targets and request data to O1.

### O210 Update map
The API passes the selected action, targets and request data to O1.

### O211 Delete map
The API passes the selected action, targets and request data to O1.

### O212 Create working capital near breach
The API passes the selected action, targets and request data to O1.

### O213 Update working capital near breach
The API passes the selected action, targets and request data to O1.

### O214 Delete working capital near breach
The API passes the selected action, targets and request data to O1.

### O215 Create working capital breach
The API passes the selected action, targets and request data to O1.

### O216 Update working capital breach
The API passes the selected action, targets and request data to O1.

### O217 Delete working capital breach
The API passes the selected action, targets and request data to O1.

### O218 Create SMS
The API passes the selected action, targets and request data to O1.

### O219 Update SMS
The API passes the selected action, targets and request data to O1.

### O220 Delete SMS
The API passes the selected action, targets and request data to O1.

### O221 Create email
The API passes the selected action, targets and request data to O1.

### O222 Update email
The API passes the selected action, targets and request data to O1.

### O223 Delete email
The API passes the selected action, targets and request data to O1.

### O224 Create email campaign
The API passes the selected action, targets and request data to O1.

### O225 Update email campaign
The API passes the selected action, targets and request data to O1.

### O226 Activate email campaign
The API passes the selected action, targets and request data to O1.

### O227 Close email campaign
The API passes the selected action, targets and request data to O1.

### O228 Reactivate email campaign
The API passes the selected action, targets and request data to O1.

### O229 Delete email campaign
The API passes the selected action, targets and request data to O1.

### O230 Create account number format
The API passes the selected action, targets and request data to O1.

### O231 Update account number format
The API passes the selected action, targets and request data to O1.

### O232 Delete account number format
The API passes the selected action, targets and request data to O1.

### O233 Create working capital loan product
The API passes the selected action, targets and request data to O1.

### O234 Delete working capital loan product
The API passes the selected action, targets and request data to O1.

### O235 Delete working capital loan product by external ID
The API passes the selected action, targets and request data to O1.

### O236 Update working capital loan product
The API passes the selected action, targets and request data to O1.

### O237 Fetch credit report
The API passes the selected action, targets and request data to O1.

### O238 Save credit report
The API passes the selected action, targets and request data to O1.

### O239 Delete credit report
The API passes the selected action, targets and request data to O1.

### O240 Update credit bureau
The API passes the selected action, targets and request data to O1.

### O241 Update credit bureau loan product mapping
The API passes the selected action, targets and request data to O1.

### O242 Add organisation credit bureau
The API passes the selected action, targets and request data to O1.

### O243 Create credit bureau loan product mapping
The API passes the selected action, targets and request data to O1.

### O244 Create credit bureau configuration
The API passes the selected action, targets and request data to O1.

### O245 Update credit bureau configuration
The API passes the selected action, targets and request data to O1.

### O246 Change loan schedule exceptions
The API passes the selected action, targets and request data to O1.

### O247 Create SMS campaign
The API passes the selected action, targets and request data to O1.

### O248 Update SMS campaign
The API passes the selected action, targets and request data to O1.

### O249 Delete SMS campaign
The API passes the selected action, targets and request data to O1.

### O250 Activate SMS campaign
The API passes the selected action, targets and request data to O1.

### O251 Close SMS campaign
The API passes the selected action, targets and request data to O1.

### O252 Reactivate SMS campaign
The API passes the selected action, targets and request data to O1.

### O253 Create code
The API passes the selected action, targets and request data to O1.

### O254 Update code
The API passes the selected action, targets and request data to O1.

### O255 Delete code
The API passes the selected action, targets and request data to O1.

### O256 Create loan reschedule request
The API passes the selected action, targets and request data to O1.

### O257 Update loan reschedule request
The API passes the selected action, targets and request data to O1.

### O258 Create code value
The API passes the selected action, targets and request data to O1.

### O259 Update code value
The API passes the selected action, targets and request data to O1.

### O260 Delete code value
The API passes the selected action, targets and request data to O1.

### O261 Create code value by code name
The API passes the selected action, targets and request data to O1.

### O262 Update code value by code name
The API passes the selected action, targets and request data to O1.

### O263 Delete code value by code name
The API passes the selected action, targets and request data to O1.

### O264 Create provisioning category
The API passes the selected action, targets and request data to O1.

### O265 Update provisioning category
The API passes the selected action, targets and request data to O1.

### O266 Delete provisioning category
The API passes the selected action, targets and request data to O1.

### O267 Create provisioning criteria
The API passes the selected action, targets and request data to O1.

### O268 Update provisioning criteria
The API passes the selected action, targets and request data to O1.

### O269 Delete provisioning criteria
The API passes the selected action, targets and request data to O1.

### O270 Batch account transfer
The batch strategy passes the selected action, targets and request data to O1.

### O271 Update journal running balance
The API passes the selected action, targets and request data to O1.

### O272 Set journal opening balance
The API passes the selected action, targets and request data to O1.

### O273 Create journal entry
The API passes the selected action, targets and request data to O1.

### O274 Create reversal journal entry
The API passes the selected action, targets and request data to O1.

### O275 Create guarantor
The API passes the selected action, targets and request data to O1.

### O276 Update guarantor
The API passes the selected action, targets and request data to O1.

### O277 Delete guarantor
The API passes the selected action, targets and request data to O1.

### O278 Create ad hoc query
The API passes the selected action, targets and request data to O1.

### O279 Update ad hoc
The API passes the selected action, targets and request data to O1.

### O280 Delete ad hoc query
The API passes the selected action, targets and request data to O1.

### O281 Update task approval switches
The API passes the selected action, targets and request data to O1. See O26 for the related write.

### O282 Create office transaction
The API passes the selected action, targets and request data to O1.

### O283 Delete office transaction
The API passes the selected action, targets and request data to O1.

### O284 Create user
The API passes the selected action, targets and request data to O1. See O29 for the related write.

### O285 Update user
The API passes the selected action, targets and request data to O1. See O28 for the related write.

### O286 Change password
The API passes the selected action, targets and request data to O1. See O3 for the related write.

### O287 Delete user
The API passes the selected action, targets and request data to O1. See O30 for the related write.

### O288 Interoperation loan disbursement
The transfer service passes the selected action, targets and request data to O1.

### O289 Interoperation loan repayment
The transfer service passes the selected action, targets and request data to O1.

### O290 Update password preferences
The API passes the selected action, targets and request data to O1.

### O291 Create role
The API passes the selected action, targets and request data to O1. See O32 for the related write.

### O292 Disable role
The API passes the selected action, targets and request data to O1. See O34 for the related write.

### O293 Enable role
The API passes the selected action, targets and request data to O1. See O35 for the related write.

### O294 Update role
The API passes the selected action, targets and request data to O1. See O33 for the related write.

### O295 Update role permissions
The API passes the selected action, targets and request data to O1. See O31 for the related write.

### O296 Delete role
The API passes the selected action, targets and request data to O1. See O36 for the related write.

### O297 Register account identifier
The API passes the selected action, targets and request data to O1.

### O298 Register account identifier with subtype
The API passes the selected action, targets and request data to O1.

### O299 Delete account identifier
The API passes the selected action, targets and request data to O1.

### O300 Delete account identifier with subtype
The API passes the selected action, targets and request data to O1.

### O301 Create transaction request
The API passes the selected action, targets and request data to O1.

### O302 Create quote
The API passes the selected action, targets and request data to O1.

### O303 Perform transfer
The API passes the selected action, targets and request data to O1.

### O304 Create new holiday
The API passes the selected action, targets and request data to O1.

### O305 Activate holiday
The API passes the selected action, targets and request data to O1.

### O306 Update holiday
The API passes the selected action, targets and request data to O1.

### O307 Delete holiday
The API passes the selected action, targets and request data to O1.

### O308 Loan product with datatable entries
Creation supplies its new target and list to O45 and continues without using the returned flag.

### O309 Import corporate client
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O310 Import individual client
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O311 Import share account
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O312 Import guarantor
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O313 Import user
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O314 Import gl account
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O315 Import opening balance
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O316 Import fixed deposit account deposit
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O317 Import close fixed deposit account
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O318 Import fixed deposit account
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O319 Import approve fixed deposit account application
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O320 Import fixed deposit account activation
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O321 Import loan repayment transaction
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O322 Create collateral
The API passes the selected action, targets and request data to O1.

### O323 Update collateral
The API passes the selected action, targets and request data to O1.

### O324 Delete collateral
The API passes the selected action, targets and request data to O1.

### O325 Import savings account activation
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O326 Import approve savings account application
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O327 Import savings account
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O328 Import savings account deposit
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O329 Import journal entry
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O330 Import repayment with a loan
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O331 Import loan disbursement to savings
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O332 Import loan disbursement
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O333 Import approve loan application
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O334 Import loan application
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O335 Import recurring account deposit
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O336 Import recurring deposit account activation
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O337 Import approve recurring deposit account application
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O338 Import recurring deposit account
The importer passes the row's task, targets and serialized data into O1. O9–O16 determine this submission's outcome.

### O339 Create rate
The API passes the selected action, targets and request data to O1.

### O340 Update rate
The API passes the selected action, targets and request data to O1.

### O341 Create account
The API passes the selected action, targets and request data to O1.

### O342 Account action by type
The API passes the selected action, targets and request data to O1.

### O343 Update account
The API passes the selected action, targets and request data to O1.

### O344 Save individual collection sheet
The API passes the selected action, targets and request data to O1.

### O345 Group with datatable entries
Creation supplies its new target and list to O45 and continues without using the returned flag.

### O346 Create interest pause
The API passes the selected action, targets and request data to O1.

### O347 Create interest pause by external ID
The API passes the selected action, targets and request data to O1.

### O348 Delete interest pause
The API passes the selected action, targets and request data to O1.

### O349 Delete interest pause by external ID
The API passes the selected action, targets and request data to O1.

### O350 Update interest pause
The API passes the selected action, targets and request data to O1.

### O351 Update interest pause by external ID
The API passes the selected action, targets and request data to O1.

### O352 Create dividend detail
The API passes the selected action, targets and request data to O1.

### O353 Update dividend detail
The API passes the selected action, targets and request data to O1.

### O354 Delete dividend detail
The API passes the selected action, targets and request data to O1.

### O355 Group disassociate clients
The typed request takes O48 within O49–O53.

### O356 Group assign staff
The typed request takes O48 within O49–O53.

### O357 Center create
The typed request takes O48 and O46 within O49–O53.

### O358 Group transfer clients
The typed request takes O48 within O49–O53.

### O359 Group unassign staff
The typed request takes O48 within O49–O53.

### O360 Group associate clients
The typed request takes O48 within O49–O53.

### O361 Group update role
The typed request takes O48 within O49–O53.

### O362 Group or center collection sheet
The typed request takes O48 within O49–O53.

### O363 Group or center deletion
The typed request takes O48 within O49–O53.

### O364 Group unassign role
The typed request takes O48 within O49–O53.

### O365 Center disassociate groups
The typed request takes O48 within O49–O53.

### O366 Center associate groups
The typed request takes O48 within O49–O53.

### O367 Group create
The typed request takes O48 and O47 within O49–O53.

### O368 Group assign role
The typed request takes O48 within O49–O53.

### O369 Group or center activation
The typed request takes O48 within O49–O53.

### O370 Group update
The typed request takes O48 within O49–O53.

### O371 Group or center closure
The typed request takes O48 within O49–O53.

### O372 Loan application with datatable entries
Creation supplies its new target and list to O45 and continues without using the returned flag.

### O373 Center update
The typed request takes O48 within O49–O53.

### O374 Savings application with datatable entries
Creation supplies its new target and list to O45 and continues without using the returned flag.

### O375 Client with datatable entries
Creation supplies its new target and list to O45 and continues without using the returned flag.

### O376 Update external service properties
The API passes the selected action, targets and request data to O1.

### O377 Change global configuration by ID
The API passes the selected action, targets and request data to O1. See O27 for the related write.

### O378 Change global configuration by name
The API passes the selected action, targets and request data to O1. See O27 for the related write.

### O379 Create delinquency range
The API passes the selected action, targets and request data to O1.

### O380 Update delinquency range
The API passes the selected action, targets and request data to O1.

### O381 Delete delinquency range
The API passes the selected action, targets and request data to O1.

### O382 Create delinquency bucket
The API passes the selected action, targets and request data to O1.

### O383 Update delinquency bucket
The API passes the selected action, targets and request data to O1.

### O384 Delete delinquency bucket
The API passes the selected action, targets and request data to O1.

### O385 Submit recurring deposit application
The API passes the selected action, targets and request data to O1.

### O386 Update recurring deposit account
The API passes the selected action, targets and request data to O1.

### O387 Reject recurring deposit account application
The API passes the selected action, targets and request data to O1.

### O388 Withdraw recurring deposit application
The API passes the selected action, targets and request data to O1.

### O389 Approve recurring deposit account application
The API passes the selected action, targets and request data to O1.

### O390 Undo recurring deposit account application
The API passes the selected action, targets and request data to O1.

### O391 Recurring deposit account activation
The API passes the selected action, targets and request data to O1.

### O392 Recurring deposit account interest calculation
The API passes the selected action, targets and request data to O1.

### O393 Update deposit amount for recurring deposit account
The API passes the selected action, targets and request data to O1.

### O394 Recurring deposit account interest posting
The API passes the selected action, targets and request data to O1.

### O395 Close recurring deposit account
The API passes the selected action, targets and request data to O1.

### O396 Premature close recurring deposit account
The API passes the selected action, targets and request data to O1.

### O397 Delete recurring deposit account
The API passes the selected action, targets and request data to O1.

### O398 Submit fixed deposit application
The API passes the selected action, targets and request data to O1.

### O399 Update fixed deposit account
The API passes the selected action, targets and request data to O1.

### O400 Reject fixed deposit account application
The API passes the selected action, targets and request data to O1.

### O401 Withdraw fixed deposit application
The API passes the selected action, targets and request data to O1.

### O402 Approve fixed deposit account application
The API passes the selected action, targets and request data to O1.

### O403 Undo fixed deposit account application
The API passes the selected action, targets and request data to O1.

### O404 Fixed deposit account activation
The API passes the selected action, targets and request data to O1.

### O405 Fixed deposit account interest calculation
The API passes the selected action, targets and request data to O1.

### O406 Fixed deposit account interest posting
The API passes the selected action, targets and request data to O1.

### O407 Close fixed deposit account
The API passes the selected action, targets and request data to O1.

### O408 Premature close fixed deposit account
The API passes the selected action, targets and request data to O1.

### O409 Delete fixed deposit account
The API passes the selected action, targets and request data to O1.

### O410 Create loan product
The API passes the selected action, targets and request data to O1.

### O411 Update loan product
The API passes the selected action, targets and request data to O1.

### O412 Delete loan charge
The API passes the selected action, targets and request data to O1.

### O413 Pay loan charge by loan
The API passes the selected action, targets and request data to O1.

### O414 Deactivate overdue loan charges
The API passes the selected action, targets and request data to O1.

### O415 Create loan charge
The API passes the selected action, targets and request data to O1.

### O416 Waive loan charge
The API passes the selected action, targets and request data to O1.

### O417 Pay loan charge by charge ID
The API passes the selected action, targets and request data to O1.

### O418 Adjustment for loan charge
The API passes the selected action, targets and request data to O1.

### O419 Update loan charge
The API passes the selected action, targets and request data to O1.

### O420 Reassign loan officers in bulk
The API passes the selected action, targets and request data to O1.

### O421 Submit loan application
The API passes the selected action, targets and request data to O1.

### O422 GLIM state change
The API passes the selected action, targets and request data to O1.

### O423 Modify loan or mark fraud
The API passes the selected action, targets and request data to O1.

### O424 Delete loan application
The API passes the selected action, targets and request data to O1.

### O425 Loan state change
The API passes the selected action, targets and request data to O1.

### O426 Create loan delinquency action
The API passes the selected action, targets and request data to O1.

### O427 Modify loan approved amount
The API passes the selected action, targets and request data to O1.

### O428 Modify loan available disbursement amount
The API passes the selected action, targets and request data to O1.

### O429 Loan transaction
The API passes the selected action, targets and request data to O1.

### O430 Loan transaction adjustment
The API passes the selected action, targets and request data to O1.

### O431 Undo waive charge
The API passes the selected action, targets and request data to O1.

### O432 Update disbursement date
The API passes the selected action, targets and request data to O1.

### O433 Add and delete disbursement detail
The API passes the selected action, targets and request data to O1.

### O434 Create fixed deposit product
The API passes the selected action, targets and request data to O1.

### O435 Update fixed deposit product
The API passes the selected action, targets and request data to O1.

### O436 Delete fixed deposit product
The API passes the selected action, targets and request data to O1.

### O437 Create recurring deposit product
The API passes the selected action, targets and request data to O1.

### O438 Update recurring deposit product
The API passes the selected action, targets and request data to O1.

### O439 Delete recurring deposit product
The API passes the selected action, targets and request data to O1.

### O440 Recurring deposit payment in
The API passes the selected action, targets and request data to O1.

### O441 Recurring deposit withdrawal
The API passes the selected action, targets and request data to O1.

### O442 Undo recurring deposit transaction
The API passes the selected action, targets and request data to O1.

### O443 Adjust recurring deposit transaction
The API passes the selected action, targets and request data to O1.

### O444 Create client
The API passes the selected action, targets and request data to O1. See O42 for the related write.

### O445 Update client
The API passes the selected action, targets and request data to O1.

### O446 Delete client
The API passes the selected action, targets and request data to O1.

### O447 Client action
The API passes the selected action, targets and request data to O1.

### O448 Update post dated checks
The API passes the selected action, targets and request data to O1.

### O449 Delete post dated check
The API passes the selected action, targets and request data to O1.

### O450 Undo transaction
The API passes the selected action, targets and request data to O1.

### O451 Apply client charge
The API passes the selected action, targets and request data to O1.

### O452 Waive client charge
The API passes the selected action, targets and request data to O1.

### O453 Pay client charge
The API passes the selected action, targets and request data to O1.

### O454 Delete client charge
The API passes the selected action, targets and request data to O1.

### O455 Create product
The API passes the selected action, targets and request data to O1.

### O456 Product action by type
The API passes the selected action, targets and request data to O1.

### O457 Update product
The API passes the selected action, targets and request data to O1.

### O458 Savings transaction — Deposit
O149 selects this action for the supplied target and sends it through O1.

### O459 Savings transaction — GSIM deposit
O149 selects this action for the supplied target and sends it through O1.

### O460 Savings transaction — Withdrawal
O149 selects this action for the supplied target and sends it through O1.

### O461 Savings transaction — Force withdrawal
O149 selects this action for the supplied target and sends it through O1.

### O462 Savings transaction — Post interest as of a date
O149 selects this action for the supplied target and sends it through O1.

### O463 Savings transaction — Hold funds
O149 selects this action for the supplied target and sends it through O1.

### O464 Savings transaction adjustment — Undo transaction
O150 selects this action for the supplied target and sends it through O1.

### O465 Savings transaction adjustment — Reverse transaction
O150 selects this action for the supplied target and sends it through O1.

### O466 Savings transaction adjustment — Adjust transaction
O150 selects this action for the supplied target and sends it through O1.

### O467 Savings transaction adjustment — Release funds
O150 selects this action for the supplied target and sends it through O1.

### O468 Working capital loan transition — Approve application
O194 selects this action for the supplied target and sends it through O1.

### O469 Working capital loan transition — Reject application
O194 selects this action for the supplied target and sends it through O1.

### O470 Working capital loan transition — Undo approval
O194 selects this action for the supplied target and sends it through O1.

### O471 Working capital loan transition — Disburse
O194 selects this action for the supplied target and sends it through O1.

### O472 Working capital loan transition — Undo disbursement
O194 selects this action for the supplied target and sends it through O1.

### O473 Working capital loan transaction — Repayment
O199 selects this action for the supplied target and sends it through O1.

### O474 Working capital loan transaction — Credit balance refund
O199 selects this action for the supplied target and sends it through O1.

### O475 Working capital loan transaction — Payout refund
O199 selects this action for the supplied target and sends it through O1.

### O476 Working capital loan transaction — Goodwill credit
O199 selects this action for the supplied target and sends it through O1.

### O477 Working capital loan transaction — Discount fee
O199 selects this action for the supplied target and sends it through O1.

### O478 Working capital loan transaction — Adjust discount fee
O199 selects this action for the supplied target and sends it through O1.

### O479 Working capital loan transaction — Charge off
O199 selects this action for the supplied target and sends it through O1.

### O480 Working capital loan transaction — Undo charge-off
O199 selects this action for the supplied target and sends it through O1.

### O481 Working capital loan transaction — Write off
O199 selects this action for the supplied target and sends it through O1.

### O482 Working capital loan transaction — Undo write-off
O199 selects this action for the supplied target and sends it through O1.

### O483 Working capital loan transaction — Recovery payment
O199 selects this action for the supplied target and sends it through O1.

### O484 Working capital transaction action — Undo by transaction number or external ID
O200 selects this action for the supplied target and sends it through O1.

### O485 Working capital transaction action — Apply discount fee
O200 selects this action for the supplied target and sends it through O1.

### O486 Working capital transaction action — Adjust discount fee
O200 selects this action for the supplied target and sends it through O1.

### O487 Working capital transaction action — Chargeback
O200 selects this action for the supplied target and sends it through O1.

### O488 Working capital transaction action — Adjust amount
O200 selects this action for the supplied target and sends it through O1.

### O489 Working capital transaction action — Adjust by difference
O200 selects this action for the supplied target and sends it through O1.

### O490 Change loan schedule exceptions — Create exceptions
O246 selects this action for the supplied target and sends it through O1.

### O491 Change loan schedule exceptions — Delete exceptions
O246 selects this action for the supplied target and sends it through O1.

### O492 Update loan reschedule request — Approve rescheduling
O257 selects this action for the supplied target and sends it through O1.

### O493 Update loan reschedule request — Reject rescheduling
O257 selects this action for the supplied target and sends it through O1.

### O494 GLIM state change — Reject
O422 selects this action for the supplied target and sends it through O1.

### O495 GLIM state change — Approve
O422 selects this action for the supplied target and sends it through O1.

### O496 GLIM state change — Disburse
O422 selects this action for the supplied target and sends it through O1.

### O497 GLIM state change — Repay
O422 selects this action for the supplied target and sends it through O1.

### O498 GLIM state change — Undo disbursement
O422 selects this action for the supplied target and sends it through O1.

### O499 GLIM state change — Undo approval
O422 selects this action for the supplied target and sends it through O1.

### O500 Modify loan or mark fraud — Mark fraud
O423 selects this action for the supplied target and sends it through O1.

### O501 Modify loan or mark fraud — Update application
O423 selects this action for the supplied target and sends it through O1.

### O502 Loan state change — Reject application
O425 selects this action for the supplied target and sends it through O1.

### O503 Loan state change — Withdraw application
O425 selects this action for the supplied target and sends it through O1.

### O504 Loan state change — Approve application
O425 selects this action for the supplied target and sends it through O1.

### O505 Loan state change — Disburse
O425 selects this action for the supplied target and sends it through O1.

### O506 Loan state change — Disburse to savings
O425 selects this action for the supplied target and sends it through O1.

### O507 Loan state change — Disburse without automatic down payment
O425 selects this action for the supplied target and sends it through O1.

### O508 Loan state change — Undo approval
O425 selects this action for the supplied target and sends it through O1.

### O509 Loan state change — Undo disbursement
O425 selects this action for the supplied target and sends it through O1.

### O510 Loan state change — Undo last disbursement
O425 selects this action for the supplied target and sends it through O1.

### O511 Loan state change — Assign officer
O425 selects this action for the supplied target and sends it through O1.

### O512 Loan state change — Unassign officer
O425 selects this action for the supplied target and sends it through O1.

### O513 Loan state change — Recover from guarantor
O425 selects this action for the supplied target and sends it through O1.

### O514 Loan state change — Assign delinquency
O425 selects this action for the supplied target and sends it through O1.

### O515 Loan state change — Terminate contract
O425 selects this action for the supplied target and sends it through O1.

### O516 Loan state change — Undo termination
O425 selects this action for the supplied target and sends it through O1.

### O517 Loan state change — Apply withdrawal
O425 selects this action for the supplied target and sends it through O1.

### O518 Loan state change — Undo withdrawal
O425 selects this action for the supplied target and sends it through O1.

### O519 Loan state change — Recalculate
O425 selects this action for the supplied target and sends it through O1.

### O520 Loan transaction — Repayment
O429 selects this action for the supplied target and sends it through O1.

### O521 Loan transaction — Merchant refund
O429 selects this action for the supplied target and sends it through O1.

### O522 Loan transaction — Payout refund
O429 selects this action for the supplied target and sends it through O1.

### O523 Loan transaction — Goodwill credit
O429 selects this action for the supplied target and sends it through O1.

### O524 Loan transaction — Interest payment waiver
O429 selects this action for the supplied target and sends it through O1.

### O525 Loan transaction — Refund charge
O429 selects this action for the supplied target and sends it through O1.

### O526 Loan transaction — Waive interest portion
O429 selects this action for the supplied target and sends it through O1.

### O527 Loan transaction — Write off
O429 selects this action for the supplied target and sends it through O1.

### O528 Loan transaction — Close as rescheduled
O429 selects this action for the supplied target and sends it through O1.

### O529 Loan transaction — Close
O429 selects this action for the supplied target and sends it through O1.

### O530 Loan transaction — Undo write-off
O429 selects this action for the supplied target and sends it through O1.

### O531 Loan transaction — Recovery payment
O429 selects this action for the supplied target and sends it through O1.

### O532 Loan transaction — Cash refund
O429 selects this action for the supplied target and sends it through O1.

### O533 Loan transaction — Foreclose
O429 selects this action for the supplied target and sends it through O1.

### O534 Loan transaction — Credit balance refund
O429 selects this action for the supplied target and sends it through O1.

### O535 Loan transaction — Charge off
O429 selects this action for the supplied target and sends it through O1.

### O536 Loan transaction — Undo charge-off
O429 selects this action for the supplied target and sends it through O1.

### O537 Loan transaction — Down payment
O429 selects this action for the supplied target and sends it through O1.

### O538 Loan transaction — Re-age
O429 selects this action for the supplied target and sends it through O1.

### O539 Loan transaction — Undo re-aging
O429 selects this action for the supplied target and sends it through O1.

### O540 Loan transaction — Re-amortize
O429 selects this action for the supplied target and sends it through O1.

### O541 Loan transaction — Undo re-amortization
O429 selects this action for the supplied target and sends it through O1.

### O542 Loan transaction — Add capitalized income
O429 selects this action for the supplied target and sends it through O1.

### O543 Loan transaction — Buy-down fee
O429 selects this action for the supplied target and sends it through O1.

### O544 Loan transaction adjustment — Chargeback
O430 selects this action for the supplied target and sends it through O1.

### O545 Loan transaction adjustment — Adjust capitalized income
O430 selects this action for the supplied target and sends it through O1.

### O546 Loan transaction adjustment — Adjust buy-down fee
O430 selects this action for the supplied target and sends it through O1.

### O547 Loan transaction adjustment — Manual interest refund
O430 selects this action for the supplied target and sends it through O1.

### O548 Loan transaction adjustment — Manual fee refund
O430 selects this action for the supplied target and sends it through O1.

### O549 Loan transaction adjustment — Adjust transaction
O430 selects this action for the supplied target and sends it through O1.

### O550 Client action — Activate
O447 selects this action for the supplied target and sends it through O1 with O43 during execution.

### O551 Client action — Assign staff
O447 selects this action for the supplied target and sends it through O1.

### O552 Client action — Unassign staff
O447 selects this action for the supplied target and sends it through O1.

### O553 Client action — Close
O447 selects this action for the supplied target and sends it through O1.

### O554 Client action — Propose transfer
O447 selects this action for the supplied target and sends it through O1.

### O555 Client action — Propose and accept transfer
O447 selects this action for the supplied target and sends it through O1.

### O556 Client action — Withdraw transfer
O447 selects this action for the supplied target and sends it through O1.

### O557 Client action — Accept transfer
O447 selects this action for the supplied target and sends it through O1.

### O558 Client action — Reject transfer
O447 selects this action for the supplied target and sends it through O1.

### O559 Client action — Change savings account
O447 selects this action for the supplied target and sends it through O1.

### O560 Client action — Reject
O447 selects this action for the supplied target and sends it through O1.

### O561 Client action — Withdraw
O447 selects this action for the supplied target and sends it through O1.

### O562 Client action — Reactivate
O447 selects this action for the supplied target and sends it through O1.

### O563 Client action — Undo rejection
O447 selects this action for the supplied target and sends it through O1.

### O564 Client action — Undo withdrawal
O447 selects this action for the supplied target and sends it through O1.

### O565 Update post dated checks — Update check
O448 selects this action for the supplied target and sends it through O1.

### O566 Update post dated checks — Record bounced check
O448 selects this action for the supplied target and sends it through O1.

## Identification

### I1 Command number
A tenant's generated ID selects zero or one record. O6, O9 and O15 require one. O17–O18 skip an absent record. O8 passes the same ID to deletion. O9's request number wins over an execution number and both precede the number reconstructed by O5.

### I2 Waiting change
Match action, entity, waiting status and stored JSON by database equality, substituting {} for null input. With an entity ID also match resource and subresource including an absent subresource. Only without an entity ID and with a transaction ID match loan and transaction instead. With neither, return no match. Of zero to many matches take the greatest ID. Maker, request key and other identifiers are not additional criteria. There is no parsed-object comparison.

### I3 Repeat
Use incoming action, entity and key together. The repository expects zero or one, with uniqueness on that triple. The lookup does not include user, body, target or command number.

### I4 Approval setting
Read the tenant's map by exact property name. Loading retains the first of repeated names. Missing throws. Blank task code throws even before the overall switch. Off returns false. On requires one permission comparing both codes lowercased and trimmed. None throws and the single-result query supplies no tie-break for multiple normalized matches. Use its Boolean. Same-maker is a separate named lookup.

### I5 Authority and assignment
The security context supplies one principal or authentication fails. Test any matching grant on any of its roles, case insensitive without trimming, including ALL_FUNCTIONS. Compare people by ID. User, configuration, report and role IDs each select at most one, with missing required records refused. O26 and O31 prefer an exact code among all permissions, otherwise the first case-insensitive match, otherwise refuse. Role assignments collapse repeated IDs. Role removal counts all associations. O41 takes all roles with the permission.

### I6 Job restriction
Read all running jobs disallowing updates. Any result refuses with the job names. None allows continuation.

### I7 Handler
Legacy selection branches on resource and operation for datatables, notes, surveys, disbursement details and interest pauses, otherwise uses the registered entity and action pair. Unsupported choices throw. Typed selection takes the first matching handler and rejects missing handlers and duplicate request-type registrations.

### I8 Audit matches
Lists return zero to many joined rows. Outside head office require an office hierarchy with the user's prefix. Several role joins can match an entry. Returned fields use the result set when written, else original fields. Submitted fields use original values when preserved, results written or status waiting, rejected or under processing, otherwise null. Single audit uses the same scope and one ID. Template queries take distinct action and entity options.

### I9 Typed repeat
Key and discriminator select an optional single record. Absent replay gives unknown. Compare the serialized request text for completed claims. Response capture updates only matching rows whose response is null. A missing discriminator at capture becomes empty text.

### I10 Related and historical records
O45 takes each supplied name and parent number. O37–O38 act on the generated codes and all matching grants. O44 uses the returned savings ID and requires one account. O55–O57 act on all matching rows. O58 uses existence of any matching command. O59 matches loan, adjustment resource and original transaction URL and inserts only for a single distinct matching charge per orphan.

## Together

### T1 Business transaction
O1–O5 feed O9–O16. O11 and participating O26–O45 writes share a transaction. O60–O566 inherit the steps they cite. Multiple executions can run business logic concurrently. Versioned saves to the same existing change test the version read for that save. A stale write can fail at flush or commit and, outside an enclosing batch, can lead to O13–O15. In an enclosing batch there is no per-command retry or separate failure save. O20 retries the whole transaction for eligible failures. The version does not cover another command number or establish a lock on its business target.

### T2 Other saves on that change
O7, O8, O11, O12, O14–O18 use ordinary entity persistence. Ordinary entity updates use the record version. O8 validates the record then calls deleteById. Which version the provider checks on removal is unconfirmed. O8 includes validation and removal in its own transaction when called alone. O7's validation, save and cleanup have no single surrounding transaction declared there. Only O11 puts the successful command save and participating task writes together.

### T3 Reads before execution
O4's search, O5–O6 validation, O9's reload and O10's lookup are separate. O7 or O8 or another O5 can finish between them. O9 can read a later version than O6. Absence stops the reload, processed at O10 signals stored success, rejected at O10 falls through, and O11 uses the carried approval flag. There is no waiting-status predicate on the final save.

### T4 Second approval
After completion a new O5 fails O6 on processed status. Two O5 calls that both read waiting can both reach the handler. If one commits while the other holds the earlier version, the latter can get a version error. Its retry uses O9–O10 and can encounter processed before running the handler again. O15 separately resolves a conflicting failure save.

### T5 Two submissions
O1's duplicate search reserves nothing. Separate keys allow separate inserts after overlapping searches. The same triple meets the unique constraint at insertion or a later O10 sees its status. A retry with the same request number uses the existing record. Another call sharing request attributes can also take that number before its own input number.

### T6 Unlocked readers and bulk changes
O21–O25 and O58–O59 read without an application reservation. O55 deletes by status and cutoff without a version comparison. O56–O57 use schema and data changes outside the entity save path. A later lookup sees whichever records and names its database view contains.

### T7 Related decisions
O26–O41 can change permissions, users or settings during O1–O6, O11 and O42–O48. No common lock spans principal loading, the settings snapshot, permission lookup, job query and command save. O42–O45 use their parent's work. O46–O48 use the typed handler's transaction. A later task read uses the settings visible then. The saved maker ID continues to identify the original account.

### T8 Batch and response timing
O19 separates subrequest attributes and transactions. O20 shares the transaction across its subrequests and retries the whole unit. O18 can save inside that unit. O17 reads after the web chain and can overlap another caller's decision or purge. Its save uses the version read there. O12's standalone waiting save occurs after business rollback, with an interval in which O10 can read under processing.

### T9 Typed work
O49–O51 can execute separate requests concurrently. O52 relies on a unique claim when enabled. A duplicate takes the replay path. O53 can store before and after a handler and O54 updates afterwards without a legacy version test. A fresh synchronous invocation creates a fresh context. A worker and its waiting caller can be active together.

## Relied on

### R1 Transactions and versions
Sources are CommandSource.java, CommandSourceService.java, CommandSourceRepository.java, RollbackTransactionNotApprovedException.java and migration 0299. The code requests Spring transactions and Jakarta version checks with EclipseLink conflict handling. O8, O11–O12, O14–O18 and T1–T4 rely on joining an existing transaction or opening a new one, runtime failure rolling back participants, and versioned updates detecting stale writes. The PostgreSQL and MySQL migration contexts add a non-null version defaulting to 1 with different schema-lock procedures. No local provider contract for exact isolation, delete races or commit acknowledgement was found. Flush alone does not establish commit. Independent transactions, schema operations, external effects and O55's bulk statement are outside that version test.

### R2 Keys, time and database comparisons
Sources are AbstractPersistableCustom.java, DateUtils.java, IdempotencyKeyGenerator.java and migrations 0061 and 0282. O9 uses database identity and random UUID generation when no key is given. O7, O9, O11 and O55 use the runtime UTC clock. I2 orders by number, independent of time. PostgreSQL and MySQL scripts establish composite uniqueness and widen keys to 63. Recognition of some collisions depends on the reported constraint name. No promise was found of gapless or commit-ordered IDs, synchronized clocks, identical text collations or uniqueness across distinct keys. O16 changes the key.

### R3 Identity and configuration
Sources are SpringSecurityPlatformSecurityContext.java, GlobalConfigurationRepositoryWrapper.java, CacheConfig.java and RuntimeDelegatingCacheManager.java. O1–O7, O9, O11 and O21–O48 use the security principal and selected tenant. The default manager clears supported thread-local caches at transaction begin and completion. Single-node mode uses a shared cache with configured expiry and capacity. Multi-node selection throws. O27 evicts immediately and again after synchronized commit. No promise was found of refreshing a principal already in use or synchronizing separate nodes. O21's role joins and I4's task query are separate database reads.

### R4 Retry and request lifetime
Sources are application.properties, RetryConfigurationAssembler.java, FineractRequestContextHolder.java and BatchApiServiceImpl.java. O9–O20 depend on request attributes being available on the executing thread. Explicit servlet request takes precedence, then batch, then thread-bound web request. With none, reads give null and writes do nothing. The execution retains its own previous record. Defaults give three attempts, one second initial wait and exponential factor two, configurable along with exception classes for concurrency, optimistic locking, processing in progress and a working capital undo error. Enclosing batch uses the command settings for whole-batch retry. No restart replay promise was found.

### R5 Dispatch and effects
Sources are the three dispatchers, DefaultCommandHandlerManager.java, the audit and idempotency hooks and JdbcCommandStore.java. O46–O54 depend on the selected dispatcher, registered handlers, enabled hooks, executor or queue and configured store. The default is synchronous in the absence of another dispatcher. Future and queue variants rely on worker completion. Database claims depend on uniqueness of key plus discriminator. The optional file fallback applies to nonduplicate store failures. No promise was found joining those stores, a worker's transaction, web response, legacy audit save and hook delivery into one commit.

### R6 Callers and maintenance
Sources are the submission callers below, PurgeProcessedCommandsTasklet.java and the tenant migrations. O1, O4 and O9 use caller-provided action, targets, body and repeat key. O55 uses job scheduling and configured retention. O56–O59 depend on the migration contexts actually run. The loan repair has PostgreSQL and MySQL/MariaDB branches, the latter temporarily setting read committed. No local guarantee was found about other database writers, maintenance exclusion, scheduler overlap, caller key reuse or rollback of physical datatable creation on each engine.

## Where read

All paths start at /Users/basicthinker/.cache/sublang-guard-boundary/rollout/fineract-snapshot/. For Java insert src/main/java/org/apache/fineract/ immediately after the module name. C means fineract-core, P fineract-provider, D means C/commands, U means P/useradministration/service, B means P/portfolio, F means C/infrastructure/core/filters. M means fineract-provider/src/main/resources/db/changelog/tenant/parts. Java names below omit .java where abbreviated. References to other entries include their line sources.

- H1, H2, I1, R1, T2 — D/domain/CommandSource:41–274, CommandProcessingResultType:32–60 and CommandSourceRepository:29–43 in the same directory. C/infrastructure/core/domain/AbstractPersistableCustom:51–58. M/0001_initial_schema.xml:3047–3088,7979–7981,8293–8295.
- H3, I4 — P/infrastructure/configuration/domain/ConfigurationDomainServiceJpa:53–66,80–82,404–406,668–676. P/useradministration/domain/PermissionRepository:25–32. C/useradministration/domain/Permission:29–89. O56 and R3.
- H4, I5 — C/useradministration/domain/AppUser:239–244,278–286,424–451,482–507,542–565 and Role:94–103. O26–O36.
- H5, T5 — D/service/SynchronousCommandProcessingService:73–167,345–445. C/infrastructure/core/data/CommandProcessingResult:166–170. O9–O10.
- H6, I9, T9, R5 — fineract-command/command/core/CommandState:22 and CommandContext:36–72. O49–O54.
- O1, O2, O3, O4, I2 — D/service/PortfolioCommandSourceWritePlatformServiceImpl:60–95,158–189. D/domain/CommandWrapper:78–103,228–236,314–323 and CommandSourceRepository:33–37. D/service/CommandWrapperBuilder:267–278,430–455,3127–3132,3159–3165. U/AppUserWritePlatformServiceJpaRepositoryImpl:152–185.
- O5, O6, O7, O8, T3, T4 — P/commands/api/MakercheckersApiResource:92–124. D/service/PortfolioCommandSourceWritePlatformServiceImpl:97–156,191–204. P/infrastructure/dataqueries/service/DatatableRejectionCleanupService:39–53. O9–O15.
- I6 — P/infrastructure/jobs/service/SchedulerJobRunnerReadServiceImpl:173–181.
- O9, O10, I3 — D/service/SynchronousCommandProcessingService:123–168,329–335,345–372,394–396. D/service/IdempotencyKeyResolver:35–42. D/service/CommandSourceService:76–87,161–201,235–261. D/domain/CommandSourceRepository:31.
- O11, I7, T1 — D/service/CommandSourceService:203–230. D/service/SynchronousCommandProcessingService:170–222,447–513,522–593. D/provider/CommandHandlerProvider:51–98. fineract-command/command/implementation/DefaultCommandHandlerManager:41–86.
- O12 — D/service/CommandSourceService:217–229. D/service/SynchronousCommandProcessingService:99–104,180–189. D/exception/RollbackTransactionNotApprovedException:29–43. C/infrastructure/core/exceptionmapper/RollbackTransactionNotApprovedExceptionMapper:44–56.
- O13, O14, O15, O16 — D/service/SynchronousCommandProcessingService:92–121,231–327. D/service/RecoverableErrorClassifier:37–64 and CommandSourceService:96–159. I4 and R4.
- O17, O18, T8 — F/IdempotencyStoreFilter:49–83, F/IdempotencyStoreBatchFilter:41–61, F/IdempotencyStoreHelper:37–62. D/service/CommandSourceService:143–155. O19–O20.
- O19, O20 — C/batch/service/BatchApiServiceImpl:105–185,231–256,291–354,384. O9, O11–O14.
- O21, O22, I8 — P/commands/api/MakercheckersApiResource:55–89,126–179. P/commands/service/AuditReadPlatformServiceImpl:175–211,317–353,601–632,717–735 and AuditColumns:43–100.
- O23, O24, O25 — P/commands/service/AuditReadPlatformServiceImpl:280–310,357–404,636–714.
- O26 — U/PermissionWritePlatformServiceJpaRepositoryImpl:45–103. P/useradministration/handler/UpdateMakerCheckerPermissionsCommandHandler:41.
- O27 — P/infrastructure/configuration/api/GlobalConfigurationApiResource:130–164. P/infrastructure/configuration/service/ConfigurationReadPlatformServiceImpl:80–92, GlobalConfigurationWritePlatformServiceJpaRepositoryImpl:52–77 and GlobalConfigurationPropertyUpdateService:44–91. R3.
- O28, O29, O30 — U/AppUserWritePlatformServiceJpaRepositoryImpl:92–136,188–261,378–381,483–508. H4.
- O31, O32, O33, O34, O35, O36 — U/RoleWritePlatformServiceJpaRepositoryImpl:71–87,132–148,168–243,250–327.
- O37, O38 — P/infrastructure/dataqueries/service/DatatableSchemaServiceImpl:149–179,183–211,554–594.
- O39, O40, O41 — P/infrastructure/dataqueries/service/ReportWritePlatformServiceImpl:96–109,130–144,181–208.
- O42, O43, O44 — B/client/service/ClientCreateUpdateWritePlatformService:263–318, ClientLifecycleWritePlatformService:98–112 and ClientActivationHelper:46–55. fineract-savings/portfolio/savings/service/ClientSavingsActivationServiceImpl:38–46. B/savings/service/SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl:656–686. C/infrastructure/core/data/CommandProcessingResultBuilder:133–135. D/service/SynchronousCommandProcessingService:515–520.
- O45, I10 — P/infrastructure/dataqueries/service/EntityDatatableChecksWritePlatformServiceImpl:203–235. O37–O38, O44, O55–O59, O208, O308, O345, O372, O374, O375.
- O46, O47, O48, T7 — B/group/service/GroupingTypesWritePlatformServiceJpaRepositoryImpl:257–302,379–392,850–874 and GroupMakerCheckerGuard:40–49. B/group/handler/GroupCreateCommandHandler:43–51 and CenterCreateCommandHandler:44–47. O26–O45.
- O49 — fineract-command/command/implementation/SynchronousCommandDispatcher:35–76.
- O50 — fineract-command-async/command/async/implementation/AsyncCommandDispatcher:47–88.
- O51 — fineract-command-disruptor/command/disruptor/implementation/DisruptorCommandDispatcher:51–92,108–135.
- O52 — fineract-command-idempotency/command/idempotency/hook/IdempotencyCheckCommandHook:67–123,142–146,173–193,216–263. fineract-command-jdbc/command/jdbc/store/JdbcCommandStore:65–162.
- O53 — fineract-command-audit/command/audit/hook/AuditCommandHookBefore:47–65, AuditCommandHookAfter:50–54 and AuditCommandHookError:47–65. fineract-command-jdbc/command/jdbc/store/JdbcCommandStore:164–211.
- O54 — fineract-command-idempotency/command/idempotency/web/IdempotencyResponseCaptureFilter:69–117. fineract-command-jdbc/command/jdbc/store/domain/JdbcCommandRepository:28–32,46–53,60–70.
- O55, T6 — D/jobs/PurgeProcessedCommandsTasklet:42–52. D/domain/CommandSourceRepository:39–41. O21–O25 and O56–O59.
- O56, R1, R2 — H1. M/0002_initial_data.xml:31–41,3484. M/0131_add_configuration_maker_checker.xml:26–30. M/0061_add_idempotency_key_to_command_source.xml:26–58. M/0282_idempotency_recoverable_error_codes.xml:36–71. M/0299_add_version_to_command_source.xml:40–105. C/infrastructure/core/service/DateUtils:112–114. D/service/IdempotencyKeyGenerator:25–29.
- O57 — fineract-working-capital-loan/src/main/resources/db/changelog/tenant/module/workingcapitalloan/parts/0084_wc_loan_missing_command_permissions.xml:86–94.
- O58 — M/0288_add_is_force_transaction_to_savings_transaction.xml:33–64.
- O59 — fineract-loan/src/main/resources/db/changelog/tenant/module/loan/parts/1036_link_unlinked_charge_adjustments.xml:53–148.
- R3 — fineract-security/infrastructure/security/service/SpringSecurityPlatformSecurityContext:51–78,109–128,150–179. C/infrastructure/configuration/domain/GlobalConfigurationRepositoryWrapper:57–153. C/infrastructure/cache/service/TransactionBoundCacheManager:39–68 and RuntimeDelegatingCacheManager:51–149. P/infrastructure/core/config/cache/CacheConfig:64–105.
- R4 — fineract-provider/src/main/resources/application.properties:596–600. D/configuration/RetryConfigurationAssembler:34–68,89–130. C/infrastructure/core/domain/FineractRequestContextHolder:70–81,110–129. O19–O20.
- R6 — O55–O59 and the callers below.
- O60 fineract-branch/organisation/teller/api/TellerApiResource.java:104–107 and O1.
- O61 fineract-branch/organisation/teller/api/TellerApiResource.java:117–122 and O1.
- O62 fineract-branch/organisation/teller/api/TellerApiResource.java:129–131 and O1.
- O63 fineract-branch/organisation/teller/api/TellerApiResource.java:202–207 and O1.
- O64 fineract-branch/organisation/teller/api/TellerApiResource.java:218–224 and O1.
- O65 fineract-branch/organisation/teller/api/TellerApiResource.java:234–238 and O1.
- O66 fineract-branch/organisation/teller/api/TellerApiResource.java:250–256 and O1.
- O67 fineract-branch/organisation/teller/api/TellerApiResource.java:268–274 and O1.
- O68 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorsApiResource.java:110–114 and O1.
- O69 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorsApiResource.java:128–134 and O1.
- O70 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorsApiResource.java:152–158 and O1.
- O71 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorsApiResource.java:178–184 and O1.
- O72 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorsApiResource.java:196–200 and O1.
- O73 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorsApiResource.java:213–219 and O1.
- O74 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorsApiResource.java:236–242 and O1.
- O75 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorsApiResource.java:261–267 and O1.
- O76 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorApiResource.java:70–72 and O1.
- O77 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorApiResource.java:135–139 and O1.
- O78 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorApiResource.java:153–159 and O1.
- O79 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorApiResource.java:169–171 and O1.
- O80 fineract-loan-origination/portfolio/loanorigination/api/LoanOriginatorApiResource.java:181–186 and O1.
- O81 fineract-loan-origination/portfolio/loanorigination/api/WorkingCapitalLoanOriginatorsApiResource.java:112–117 and O1.
- O82 fineract-loan-origination/portfolio/loanorigination/api/WorkingCapitalLoanOriginatorsApiResource.java:130–136 and O1.
- O83 fineract-loan-origination/portfolio/loanorigination/api/WorkingCapitalLoanOriginatorsApiResource.java:154–160 and O1.
- O84 fineract-loan-origination/portfolio/loanorigination/api/WorkingCapitalLoanOriginatorsApiResource.java:180–186 and O1.
- O85 fineract-loan-origination/portfolio/loanorigination/api/WorkingCapitalLoanOriginatorsApiResource.java:198–203 and O1.
- O86 fineract-loan-origination/portfolio/loanorigination/api/WorkingCapitalLoanOriginatorsApiResource.java:216–222 and O1.
- O87 fineract-loan-origination/portfolio/loanorigination/api/WorkingCapitalLoanOriginatorsApiResource.java:239–245 and O1.
- O88 fineract-loan-origination/portfolio/loanorigination/api/WorkingCapitalLoanOriginatorsApiResource.java:264–270 and O1.
- O89 fineract-account-transfer/portfolio/account/api/AccountTransfersApiResource.java:92–96 and O1.
- O90 fineract-account-transfer/portfolio/account/api/AccountTransfersApiResource.java:157–160 and O1.
- O91 fineract-account-transfer/portfolio/account/api/AccountTransfersApiResource.java:170–176 and O1.
- O92 fineract-accounting/accounting/accrual/api/AccrualAccountingApiResource.java:61–64 and O1.
- O93 fineract-cob/cob/api/ConfigureBusinessStepApiResource.java:84–90 and O1.
- O94 fineract-investor/investor/api/ExternalAssetOwnersApiResource.java:117–123 and O1.
- O95 fineract-investor/investor/api/ExternalAssetOwnersApiResource.java:135–141 and O1.
- O96 fineract-investor/investor/api/ExternalAssetOwnersApiResource.java:152–157 and O1.
- O97 fineract-investor/investor/api/ExternalAssetOwnersApiResource.java:168–174 and O1.
- O98 fineract-investor/investor/api/ExternalAssetOwnersApiResource.java:274–279 and O1.
- O99 fineract-investor/investor/api/ExternalAssetOwnersApiResource.java:299–303 and O1.
- O100 fineract-investor/investor/api/ExternalAssetOwnerLoanProductAttributesApiResource.java:84–90 and O1.
- O101 fineract-investor/investor/api/ExternalAssetOwnerLoanProductAttributesApiResource.java:122–128 and O1.
- O102 fineract-investor/investor/api/ExternalAssetOwnerLoanProductAttributesApiResource.java:140–146 and O1.
- O103 fineract-accounting/accounting/glaccount/api/GLAccountsApiResource.java:191–194 and O1.
- O104 fineract-accounting/accounting/glaccount/api/GLAccountsApiResource.java:206–210 and O1.
- O105 fineract-accounting/accounting/glaccount/api/GLAccountsApiResource.java:220–223 and O1.
- O106 fineract-fund/portfolio/fund/api/FundsApiResource.java:76–79 and O1.
- O107 fineract-fund/portfolio/fund/api/FundsApiResource.java:99–103 and O1.
- O108 fineract-accounting/accounting/rule/api/AccountingRuleApiResource.java:168–172 and O1.
- O109 fineract-accounting/accounting/rule/api/AccountingRuleApiResource.java:182–188 and O1.
- O110 fineract-accounting/accounting/rule/api/AccountingRuleApiResource.java:196–201 and O1.
- O111 fineract-security/infrastructure/security/api/TwoFactorConfigurationApiResource.java:74–77 and O1.
- O112 fineract-security/infrastructure/security/api/TwoFactorApiResource.java:107–110 and O1.
- O113 fineract-accounting/accounting/provisioning/api/ProvisioningEntriesApiResource.java:89–93 and O1.
- O114 fineract-accounting/accounting/provisioning/api/ProvisioningEntriesApiResource.java:146–150 and O1.
- O115 fineract-accounting/accounting/provisioning/api/ProvisioningEntriesApiResource.java:146–152 and O1.
- O116 fineract-provider/infrastructure/dataqueries/api/ReportsApiResource.java:136–140 and O1.
- O117 fineract-provider/infrastructure/dataqueries/api/ReportsApiResource.java:150–155 and O1.
- O118 fineract-provider/infrastructure/dataqueries/api/ReportsApiResource.java:165–169 and O1.
- O119 fineract-provider/infrastructure/dataqueries/api/EntityDatatableChecksApiResource.java:104–107 and O1.
- O120 fineract-provider/infrastructure/dataqueries/api/EntityDatatableChecksApiResource.java:118–124 and O1.
- O121 fineract-provider/infrastructure/dataqueries/api/DatatablesApiResource.java:152–156 and O1.
- O122 fineract-provider/infrastructure/dataqueries/api/DatatablesApiResource.java:166–172 and O1.
- O123 fineract-provider/infrastructure/dataqueries/api/DatatablesApiResource.java:182–188 and O1.
- O124 fineract-provider/infrastructure/dataqueries/api/DatatablesApiResource.java:202–208 and O1.
- O125 fineract-provider/infrastructure/dataqueries/api/DatatablesApiResource.java:351–357 and O1.
- O126 fineract-provider/infrastructure/dataqueries/api/DatatablesApiResource.java:372–378 and O1.
- O127 fineract-provider/infrastructure/dataqueries/api/DatatablesApiResource.java:396–402 and O1.
- O128 fineract-provider/infrastructure/dataqueries/api/DatatablesApiResource.java:415–421 and O1.
- O129 fineract-provider/infrastructure/dataqueries/api/DatatablesApiResource.java:434–440 and O1.
- O130 fineract-accounting/accounting/financialactivityaccount/api/FinancialActivityAccountsApiResource.java:126–130 and O1.
- O131 fineract-accounting/accounting/financialactivityaccount/api/FinancialActivityAccountsApiResource.java:141–146 and O1.
- O132 fineract-accounting/accounting/financialactivityaccount/api/FinancialActivityAccountsApiResource.java:155–157 and O1.
- O133 fineract-provider/infrastructure/survey/api/SurveyApiResource.java:111–117 and O1.
- O134 fineract-provider/infrastructure/survey/api/SurveyApiResource.java:153–159 and O1.
- O135 fineract-provider/infrastructure/survey/api/SurveyApiResource.java:169–175 and O1.
- O136 fineract-provider/infrastructure/survey/api/LikelihoodApiResource.java:95–101 and O1.
- O137 fineract-tax/portfolio/tax/api/TaxComponentApiResource.java:107–110 and O1.
- O138 fineract-tax/portfolio/tax/api/TaxComponentApiResource.java:122–127 and O1.
- O139 fineract-tax/portfolio/tax/api/TaxGroupApiResource.java:110–113 and O1.
- O140 fineract-tax/portfolio/tax/api/TaxGroupApiResource.java:123–127 and O1.
- O141 fineract-savings/portfolio/savings/api/SavingsAccountChargesApiResource.java:183–189 and O1.
- O142 fineract-savings/portfolio/savings/api/SavingsAccountChargesApiResource.java:204–210 and O1.
- O143 fineract-savings/portfolio/savings/api/SavingsAccountChargesApiResource.java:234–240 and O1.
- O144 fineract-savings/portfolio/savings/api/SavingsAccountChargesApiResource.java:241–247 and O1.
- O145 fineract-savings/portfolio/savings/api/SavingsAccountChargesApiResource.java:248–254 and O1.
- O146 fineract-savings/portfolio/savings/api/SavingsAccountChargesApiResource.java:272–278 and O1.
- O147 fineract-provider/infrastructure/jobs/api/SchedulerJobApiResource.java:244–250 and O1.
- O148 fineract-provider/infrastructure/jobs/api/InlineJobApiResource.java:57–61 and O1.
- O149 fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:318–324 and O1.
- O150 fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:378–384 and O1.
- O151 fineract-savings/portfolio/savings/api/SavingsProductsApiResource.java:114–118 and O1.
- O152 fineract-savings/portfolio/savings/api/SavingsProductsApiResource.java:131–137 and O1.
- O153 fineract-savings/portfolio/savings/api/SavingsProductsApiResource.java:299–303 and O1.
- O154 fineract-savings/portfolio/savings/api/FixedDepositAccountTransactionsApiResource.java:147–153 and O1.
- O155 fineract-savings/portfolio/savings/api/FixedDepositAccountTransactionsApiResource.java:150–156 and O1.
- O156 fineract-savings/portfolio/savings/api/FixedDepositAccountTransactionsApiResource.java:186–192 and O1.
- O157 fineract-savings/portfolio/savings/api/FixedDepositAccountTransactionsApiResource.java:190–196 and O1.
- O158 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:161–165 and O1.
- O159 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:177–181 and O1.
- O160 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:257–261 and O1.
- O161 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:280–286 and O1.
- O162 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:283–289 and O1.
- O163 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:286–292 and O1.
- O164 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:289–295 and O1.
- O165 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:292–298 and O1.
- O166 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:295–301 and O1.
- O167 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:298–304 and O1.
- O168 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:301–307 and O1.
- O169 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:304–310 and O1.
- O170 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:500–506 and O1.
- O171 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:507–513 and O1.
- O172 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:526–532 and O1.
- O173 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:529–535 and O1.
- O174 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:532–538 and O1.
- O175 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:535–541 and O1.
- O176 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:538–544 and O1.
- O177 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:541–547 and O1.
- O178 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:544–550 and O1.
- O179 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:547–553 and O1.
- O180 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:550–556 and O1.
- O181 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:553–559 and O1.
- O182 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:557–563 and O1.
- O183 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:561–567 and O1.
- O184 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:564–570 and O1.
- O185 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:567–573 and O1.
- O186 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:570–576 and O1.
- O187 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:573–579 and O1.
- O188 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:576–582 and O1.
- O189 fineract-savings/portfolio/savings/api/SavingsAccountsApiResource.java:598–604 and O1.
- O190 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:142–145 and O1.
- O191 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:191–197 and O1.
- O192 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:303–309 and O1.
- O193 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:314–320 and O1.
- O194 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:343–349 and O1.
- O195 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:382–388 and O1.
- O196 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:418–424 and O1.
- O197 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanNearBreachActionApiResource.java:88–94 and O1.
- O198 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanDelinquencyActionApiResource.java:93–99 and O1.
- O199 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:273–279 and O1.
- O200 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:434–440 and O1.
- O201 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanBreachActionApiResource.java:134–140 and O1.
- O202 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanChargesApiResource.java:293–299 and O1.
- O203 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanChargesApiResource.java:316–322 and O1.
- O204 fineract-provider/infrastructure/campaigns/email/api/EmailConfigurationApiResource.java:75–79 and O1.
- O205 fineract-provider/infrastructure/reportmailingjob/api/ReportMailingJobApiResource.java:88–92 and O1.
- O206 fineract-provider/infrastructure/reportmailingjob/api/ReportMailingJobApiResource.java:102–108 and O1.
- O207 fineract-provider/infrastructure/reportmailingjob/api/ReportMailingJobApiResource.java:117–123 and O1.
- O208 fineract-working-capital-loan/portfolio/workingcapitalloan/service/WorkingCapitalLoanApplicationWritePlatformServiceImpl.java:200–202 and O45.
- O209 fineract-provider/infrastructure/entityaccess/api/FineractEntityApiResource.java:101–107 and O1.
- O210 fineract-provider/infrastructure/entityaccess/api/FineractEntityApiResource.java:115–121 and O1.
- O211 fineract-provider/infrastructure/entityaccess/api/FineractEntityApiResource.java:129–135 and O1.
- O212 fineract-working-capital-loan/portfolio/workingcapitalloannearbreach/api/WorkingCapitalNearBreachApiResource.java:81–85 and O1.
- O213 fineract-working-capital-loan/portfolio/workingcapitalloannearbreach/api/WorkingCapitalNearBreachApiResource.java:93–98 and O1.
- O214 fineract-working-capital-loan/portfolio/workingcapitalloannearbreach/api/WorkingCapitalNearBreachApiResource.java:106–109 and O1.
- O215 fineract-working-capital-loan/portfolio/workingcapitalloanbreach/api/WorkingCapitalBreachApiResource.java:100–104 and O1.
- O216 fineract-working-capital-loan/portfolio/workingcapitalloanbreach/api/WorkingCapitalBreachApiResource.java:112–117 and O1.
- O217 fineract-working-capital-loan/portfolio/workingcapitalloanbreach/api/WorkingCapitalBreachApiResource.java:125–128 and O1.
- O218 fineract-provider/infrastructure/sms/api/SmsApiResource.java:83–86 and O1.
- O219 fineract-provider/infrastructure/sms/api/SmsApiResource.java:122–125 and O1.
- O220 fineract-provider/infrastructure/sms/api/SmsApiResource.java:132–134 and O1.
- O221 fineract-provider/infrastructure/campaigns/email/api/EmailApiResource.java:166–170 and O1.
- O222 fineract-provider/infrastructure/campaigns/email/api/EmailApiResource.java:195–199 and O1.
- O223 fineract-provider/infrastructure/campaigns/email/api/EmailApiResource.java:209–213 and O1.
- O224 fineract-provider/infrastructure/campaigns/email/api/EmailCampaignApiResource.java:117–121 and O1.
- O225 fineract-provider/infrastructure/campaigns/email/api/EmailCampaignApiResource.java:132–138 and O1.
- O226 fineract-provider/infrastructure/campaigns/email/api/EmailCampaignApiResource.java:151–157 and O1.
- O227 fineract-provider/infrastructure/campaigns/email/api/EmailCampaignApiResource.java:154–160 and O1.
- O228 fineract-provider/infrastructure/campaigns/email/api/EmailCampaignApiResource.java:157–163 and O1.
- O229 fineract-provider/infrastructure/campaigns/email/api/EmailCampaignApiResource.java:216–220 and O1.
- O230 fineract-provider/infrastructure/accountnumberformat/api/AccountNumberFormatsApiResource.java:134–140 and O1.
- O231 fineract-provider/infrastructure/accountnumberformat/api/AccountNumberFormatsApiResource.java:154–160 and O1.
- O232 fineract-provider/infrastructure/accountnumberformat/api/AccountNumberFormatsApiResource.java:170–176 and O1.
- O233 fineract-working-capital-loan/portfolio/workingcapitalloanproduct/api/WorkingCapitalLoanProductApiResource.java:92–96 and O1.
- O234 fineract-working-capital-loan/portfolio/workingcapitalloanproduct/api/WorkingCapitalLoanProductApiResource.java:158–161 and O1.
- O235 fineract-working-capital-loan/portfolio/workingcapitalloanproduct/api/WorkingCapitalLoanProductApiResource.java:175–181 and O1.
- O236 fineract-working-capital-loan/portfolio/workingcapitalloanproduct/api/WorkingCapitalLoanProductApiResource.java:229–233 and O1.
- O237 fineract-provider/infrastructure/creditbureau/api/CreditBureauIntegrationApiResource.java:83–89 and O1.
- O238 fineract-provider/infrastructure/creditbureau/api/CreditBureauIntegrationApiResource.java:116–122 and O1.
- O239 fineract-provider/infrastructure/creditbureau/api/CreditBureauIntegrationApiResource.java:149–155 and O1.
- O240 fineract-provider/infrastructure/creditbureau/api/CreditBureauConfigurationApiResource.java:152–156 and O1.
- O241 fineract-provider/infrastructure/creditbureau/api/CreditBureauConfigurationApiResource.java:165–170 and O1.
- O242 fineract-provider/infrastructure/creditbureau/api/CreditBureauConfigurationApiResource.java:181–187 and O1.
- O243 fineract-provider/infrastructure/creditbureau/api/CreditBureauConfigurationApiResource.java:198–204 and O1.
- O244 fineract-provider/infrastructure/creditbureau/api/CreditBureauConfigurationApiResource.java:215–221 and O1.
- O245 fineract-provider/infrastructure/creditbureau/api/CreditBureauConfigurationApiResource.java:232–238 and O1.
- O246 fineract-loan/portfolio/loanaccount/api/LoanScheduleApiResource.java:89–95 and O1.
- O247 fineract-provider/infrastructure/campaigns/sms/api/SmsCampaignApiResource.java:112–116 and O1.
- O248 fineract-provider/infrastructure/campaigns/sms/api/SmsCampaignApiResource.java:158–162 and O1.
- O249 fineract-provider/infrastructure/campaigns/sms/api/SmsCampaignApiResource.java:198–200 and O1.
- O250 fineract-provider/infrastructure/campaigns/sms/api/SmsCampaignApiResource.java:203–208 and O1.
- O251 fineract-provider/infrastructure/campaigns/sms/api/SmsCampaignApiResource.java:203–209 and O1.
- O252 fineract-provider/infrastructure/campaigns/sms/api/SmsCampaignApiResource.java:205–211 and O1.
- O253 fineract-provider/infrastructure/codes/api/CodesApiResource.java:87–91 and O1.
- O254 fineract-provider/infrastructure/codes/api/CodesApiResource.java:135–140 and O1.
- O255 fineract-provider/infrastructure/codes/api/CodesApiResource.java:150–154 and O1.
- O256 fineract-loan/portfolio/loanaccount/rescheduleloan/api/RescheduleLoansApiResource.java:123–127 and O1.
- O257 fineract-loan/portfolio/loanaccount/rescheduleloan/api/RescheduleLoansApiResource.java:152–158 and O1.
- O258 fineract-provider/infrastructure/codes/api/CodeValuesApiResource.java:110–115 and O1.
- O259 fineract-provider/infrastructure/codes/api/CodeValuesApiResource.java:129–135 and O1.
- O260 fineract-provider/infrastructure/codes/api/CodeValuesApiResource.java:145–150 and O1.
- O261 fineract-provider/infrastructure/codes/api/CodeValuesApiResource.java:191–197 and O1.
- O262 fineract-provider/infrastructure/codes/api/CodeValuesApiResource.java:209–215 and O1.
- O263 fineract-provider/infrastructure/codes/api/CodeValuesApiResource.java:223–229 and O1.
- O264 fineract-provider/organisation/provisioning/api/ProvisioningCategoryApiResource.java:66–69 and O1.
- O265 fineract-provider/organisation/provisioning/api/ProvisioningCategoryApiResource.java:76–81 and O1.
- O266 fineract-provider/organisation/provisioning/api/ProvisioningCategoryApiResource.java:87–90 and O1.
- O267 fineract-provider/organisation/provisioning/api/ProvisioningCriteriaApiResource.java:111–114 and O1.
- O268 fineract-provider/organisation/provisioning/api/ProvisioningCriteriaApiResource.java:125–131 and O1.
- O269 fineract-provider/organisation/provisioning/api/ProvisioningCriteriaApiResource.java:139–143 and O1.
- O270 fineract-provider/batch/command/internal/CreateAccountTransferCommandStrategy.java:51–57 and O1.
- O271 fineract-provider/accounting/journalentry/api/JournalEntriesApiResource.java:213–219 and O1.
- O272 fineract-provider/accounting/journalentry/api/JournalEntriesApiResource.java:217–223 and O1.
- O273 fineract-provider/accounting/journalentry/api/JournalEntriesApiResource.java:220–226 and O1.
- O274 fineract-provider/accounting/journalentry/api/JournalEntriesApiResource.java:241–247 and O1.
- O275 fineract-loan/portfolio/loanaccount/guarantor/api/GuarantorsApiResource.java:137–142 and O1.
- O276 fineract-loan/portfolio/loanaccount/guarantor/api/GuarantorsApiResource.java:149–154 and O1.
- O277 fineract-loan/portfolio/loanaccount/guarantor/api/GuarantorsApiResource.java:160–164 and O1.
- O278 fineract-provider/adhocquery/api/AdHocApiResource.java:88–93 and O1.
- O279 fineract-provider/adhocquery/api/AdHocApiResource.java:110–116 and O1.
- O280 fineract-provider/adhocquery/api/AdHocApiResource.java:125–129 and O1.
- O281 fineract-provider/useradministration/api/PermissionsApiResource.java:107–113 and O1.
- O282 fineract-provider/organisation/office/api/OfficeTransactionsApiResource.java:86–90 and O1.
- O283 fineract-provider/organisation/office/api/OfficeTransactionsApiResource.java:100–104 and O1.
- O284 fineract-provider/useradministration/api/UsersApiResource.java:164–170 and O1.
- O285 fineract-provider/useradministration/api/UsersApiResource.java:186–192 and O1.
- O286 fineract-provider/useradministration/api/UsersApiResource.java:209–215 and O1.
- O287 fineract-provider/useradministration/api/UsersApiResource.java:228–234 and O1.
- O288 fineract-provider/interoperation/service/InteropServiceImpl.java:518–524 and O1.
- O289 fineract-provider/interoperation/service/InteropServiceImpl.java:531–537 and O1.
- O290 fineract-provider/useradministration/api/PasswordPreferencesApiResource.java:91–97 and O1.
- O291 fineract-provider/useradministration/api/RolesApiResource.java:106–112 and O1.
- O292 fineract-provider/useradministration/api/RolesApiResource.java:155–161 and O1.
- O293 fineract-provider/useradministration/api/RolesApiResource.java:158–164 and O1.
- O294 fineract-provider/useradministration/api/RolesApiResource.java:179–185 and O1.
- O295 fineract-provider/useradministration/api/RolesApiResource.java:219–225 and O1.
- O296 fineract-provider/useradministration/api/RolesApiResource.java:240–246 and O1.
- O297 fineract-provider/interoperation/api/InteropApiResource.java:173–179 and O1.
- O298 fineract-provider/interoperation/api/InteropApiResource.java:194–200 and O1.
- O299 fineract-provider/interoperation/api/InteropApiResource.java:211–217 and O1.
- O300 fineract-provider/interoperation/api/InteropApiResource.java:229–235 and O1.
- O301 fineract-provider/interoperation/api/InteropApiResource.java:262–267 and O1.
- O302 fineract-provider/interoperation/api/InteropApiResource.java:294–297 and O1.
- O303 fineract-provider/interoperation/api/InteropApiResource.java:334–340 and O1.
- O304 fineract-provider/organisation/holiday/api/HolidaysApiResource.java:85–89 and O1.
- O305 fineract-provider/organisation/holiday/api/HolidaysApiResource.java:111–117 and O1.
- O306 fineract-provider/organisation/holiday/api/HolidaysApiResource.java:156–161 and O1.
- O307 fineract-provider/organisation/holiday/api/HolidaysApiResource.java:172–174 and O1.
- O308 fineract-provider/portfolio/loanproduct/service/LoanProductWritePlatformServiceJpaRepositoryImpl.java:161–167 and O45.
- O309 fineract-provider/infrastructure/bulkimport/importhandler/client/ClientEntityImportHandler.java:187–193 and O1.
- O310 fineract-provider/infrastructure/bulkimport/importhandler/client/ClientPersonImportHandler.java:176–182 and O1.
- O311 fineract-provider/infrastructure/bulkimport/importhandler/sharedaccount/SharedAccountImportHandler.java:169–175 and O1.
- O312 fineract-provider/infrastructure/bulkimport/importhandler/guarantor/GuarantorImportHandler.java:143–149 and O1.
- O313 fineract-provider/infrastructure/bulkimport/importhandler/users/UserImportHandler.java:124–130 and O1.
- O314 fineract-provider/infrastructure/bulkimport/importhandler/chartofaccounts/ChartOfAccountsImportHandler.java:168–174 and O1.
- O315 fineract-provider/infrastructure/bulkimport/importhandler/chartofaccounts/ChartOfAccountsImportHandler.java:189–195 and O1.
- O316 fineract-provider/infrastructure/bulkimport/importhandler/fixeddeposits/FixedDepositTransactionImportHandler.java:164–170 and O1.
- O317 fineract-provider/infrastructure/bulkimport/importhandler/fixeddeposits/FixedDepositImportHandler.java:359–365 and O1.
- O318 fineract-provider/infrastructure/bulkimport/importhandler/fixeddeposits/FixedDepositImportHandler.java:384–390 and O1.
- O319 fineract-provider/infrastructure/bulkimport/importhandler/fixeddeposits/FixedDepositImportHandler.java:397–403 and O1.
- O320 fineract-provider/infrastructure/bulkimport/importhandler/fixeddeposits/FixedDepositImportHandler.java:412–418 and O1.
- O321 fineract-provider/infrastructure/bulkimport/importhandler/loanrepayment/LoanRepaymentImportHandler.java:135–141 and O1.
- O322 fineract-provider/portfolio/collateral/api/CollateralsApiResource.java:126–132 and O1.
- O323 fineract-provider/portfolio/collateral/api/CollateralsApiResource.java:142–148 and O1.
- O324 fineract-provider/portfolio/collateral/api/CollateralsApiResource.java:156–160 and O1.
- O325 fineract-provider/infrastructure/bulkimport/importhandler/savings/SavingsImportHandler.java:363–369 and O1.
- O326 fineract-provider/infrastructure/bulkimport/importhandler/savings/SavingsImportHandler.java:378–384 and O1.
- O327 fineract-provider/infrastructure/bulkimport/importhandler/savings/SavingsImportHandler.java:394–400 and O1.
- O328 fineract-provider/infrastructure/bulkimport/importhandler/savings/SavingsTransactionImportHandler.java:191–197 and O1.
- O329 fineract-provider/infrastructure/bulkimport/importhandler/journalentry/JournalEntriesImportHandler.java:239–245 and O1.
- O330 fineract-provider/infrastructure/bulkimport/importhandler/loan/LoanImportHandler.java:496–502 and O1.
- O331 fineract-provider/infrastructure/bulkimport/importhandler/loan/LoanImportHandler.java:514–520 and O1.
- O332 fineract-provider/infrastructure/bulkimport/importhandler/loan/LoanImportHandler.java:522–528 and O1.
- O333 fineract-provider/infrastructure/bulkimport/importhandler/loan/LoanImportHandler.java:539–545 and O1.
- O334 fineract-provider/infrastructure/bulkimport/importhandler/loan/LoanImportHandler.java:573–579 and O1.
- O335 fineract-provider/infrastructure/bulkimport/importhandler/recurringdeposit/RecurringDepositTransactionImportHandler.java:161–167 and O1.
- O336 fineract-provider/infrastructure/bulkimport/importhandler/recurringdeposit/RecurringDepositImportHandler.java:363–369 and O1.
- O337 fineract-provider/infrastructure/bulkimport/importhandler/recurringdeposit/RecurringDepositImportHandler.java:378–384 and O1.
- O338 fineract-provider/infrastructure/bulkimport/importhandler/recurringdeposit/RecurringDepositImportHandler.java:394–400 and O1.
- O339 fineract-provider/portfolio/rate/api/RateApiResource.java:82–86 and O1.
- O340 fineract-provider/portfolio/rate/api/RateApiResource.java:105–109 and O1.
- O341 fineract-provider/portfolio/accounts/api/AccountsApiResource.java:129–134 and O1.
- O342 fineract-provider/portfolio/accounts/api/AccountsApiResource.java:164–170 and O1.
- O343 fineract-provider/portfolio/accounts/api/AccountsApiResource.java:181–187 and O1.
- O344 fineract-provider/portfolio/collectionsheet/api/CollectionSheetApiResource.java:82–88 and O1.
- O345 fineract-provider/portfolio/group/service/GroupingTypesWritePlatformServiceJpaRepositoryImpl.java:866–872 and O45.
- O346 fineract-loan/portfolio/interestpauses/api/LoanInterestPauseApiResource.java:72–78 and O1.
- O347 fineract-loan/portfolio/interestpauses/api/LoanInterestPauseApiResource.java:91–97 and O1.
- O348 fineract-loan/portfolio/interestpauses/api/LoanInterestPauseApiResource.java:134–140 and O1.
- O349 fineract-loan/portfolio/interestpauses/api/LoanInterestPauseApiResource.java:152–158 and O1.
- O350 fineract-loan/portfolio/interestpauses/api/LoanInterestPauseApiResource.java:173–179 and O1.
- O351 fineract-loan/portfolio/interestpauses/api/LoanInterestPauseApiResource.java:193–199 and O1.
- O352 fineract-provider/portfolio/shareproducts/api/ShareDividendApiResource.java:121–126 and O1.
- O353 fineract-provider/portfolio/shareproducts/api/ShareDividendApiResource.java:141–147 and O1.
- O354 fineract-provider/portfolio/shareproducts/api/ShareDividendApiResource.java:156–160 and O1.
- O355 fineract-provider/portfolio/group/handler/GroupDisassociateClientsCommandHandler.java:44–46 and O48.
- O356 fineract-provider/portfolio/group/handler/GroupAssignStaffCommandHandler.java:44–46 and O48.
- O357 fineract-provider/portfolio/group/handler/CenterCreateCommandHandler.java:44–46 and O48.
- O358 fineract-provider/portfolio/group/handler/GroupTransferClientsCommandHandler.java:44–46 and O48.
- O359 fineract-provider/portfolio/group/handler/GroupUnassignStaffCommandHandler.java:44–46 and O48.
- O360 fineract-provider/portfolio/group/handler/GroupAssociateClientsCommandHandler.java:44–46 and O48.
- O361 fineract-provider/portfolio/group/handler/GroupUpdateRoleCommandHandler.java:44–46 and O48.
- O362 fineract-provider/portfolio/group/handler/GroupSaveCollectionSheetCommandHandler.java:45–47 and O48.
- O363 fineract-provider/portfolio/group/handler/GroupDeleteCommandHandler.java:43–45 and O48.
- O364 fineract-provider/portfolio/group/handler/GroupUnassignRoleCommandHandler.java:44–46 and O48.
- O365 fineract-provider/portfolio/group/handler/CenterDisassociateGroupsCommandHandler.java:44–46 and O48.
- O366 fineract-provider/portfolio/group/handler/CenterAssociateGroupsCommandHandler.java:44–46 and O48.
- O367 fineract-provider/portfolio/group/handler/GroupCreateCommandHandler.java:43–45 and O48.
- O368 fineract-provider/portfolio/group/handler/GroupAssignRoleCommandHandler.java:44–46 and O48.
- O369 fineract-provider/portfolio/group/handler/GroupActivateCommandHandler.java:44–46 and O48.
- O370 fineract-provider/portfolio/group/handler/GroupUpdateCommandHandler.java:43–45 and O48.
- O371 fineract-provider/portfolio/group/handler/GroupCloseCommandHandler.java:45–47 and O48.
- O372 fineract-provider/portfolio/loanaccount/service/LoanApplicationWritePlatformServiceJpaRepositoryImpl.java:163–169 and O45.
- O373 fineract-provider/portfolio/group/handler/CenterUpdateCommandHandler.java:44–46 and O48.
- O374 fineract-provider/portfolio/savings/service/SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java:228–234 and O45.
- O375 fineract-provider/portfolio/client/service/ClientCreateUpdateWritePlatformService.java:290–296 and O45.
- O376 fineract-provider/infrastructure/configuration/api/ExternalServicesConfigurationApiResource.java:91–97 and O1.
- O377 fineract-provider/infrastructure/configuration/api/GlobalConfigurationApiResource.java:132–138 and O1.
- O378 fineract-provider/infrastructure/configuration/api/GlobalConfigurationApiResource.java:158–164 and O1.
- O379 fineract-loan/portfolio/delinquency/api/DelinquencyApiResource.java:101–106 and O1.
- O380 fineract-loan/portfolio/delinquency/api/DelinquencyApiResource.java:118–124 and O1.
- O381 fineract-loan/portfolio/delinquency/api/DelinquencyApiResource.java:133–138 and O1.
- O382 fineract-loan/portfolio/delinquency/api/DelinquencyApiResource.java:192–197 and O1.
- O383 fineract-loan/portfolio/delinquency/api/DelinquencyApiResource.java:210–216 and O1.
- O384 fineract-loan/portfolio/delinquency/api/DelinquencyApiResource.java:226–231 and O1.
- O385 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:180–185 and O1.
- O386 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:276–282 and O1.
- O387 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:327–333 and O1.
- O388 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:330–336 and O1.
- O389 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:333–339 and O1.
- O390 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:336–342 and O1.
- O391 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:339–345 and O1.
- O392 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:342–348 and O1.
- O393 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:346–352 and O1.
- O394 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:349–355 and O1.
- O395 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:352–358 and O1.
- O396 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:355–361 and O1.
- O397 fineract-provider/portfolio/savings/api/RecurringDepositAccountsApiResource.java:392–396 and O1.
- O398 fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:202–207 and O1.
- O399 fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:355–361 and O1.
- O400 fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:400–406 and O1.
- O401 fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:403–409 and O1.
- O402 fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:406–412 and O1.
- O403 fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:409–415 and O1.
- O404 fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:412–418 and O1.
- O405 fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:415–421 and O1.
- O406 fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:418–424 and O1.
- O407 fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:421–427 and O1.
- O408 fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:424–430 and O1.
- O409 fineract-provider/portfolio/savings/api/FixedDepositAccountsApiResource.java:460–464 and O1.
- O410 fineract-loan/portfolio/loanproduct/api/LoanProductsApiResource.java:206–210 and O1.
- O411 fineract-loan/portfolio/loanproduct/api/LoanProductsApiResource.java:351–355 and O1.
- O412 fineract-provider/portfolio/loanaccount/api/LoanChargesApiResource.java:434–440 and O1.
- O413 fineract-provider/portfolio/loanaccount/api/LoanChargesApiResource.java:468–474 and O1.
- O414 fineract-provider/portfolio/loanaccount/api/LoanChargesApiResource.java:472–478 and O1.
- O415 fineract-provider/portfolio/loanaccount/api/LoanChargesApiResource.java:476–482 and O1.
- O416 fineract-provider/portfolio/loanaccount/api/LoanChargesApiResource.java:495–501 and O1.
- O417 fineract-provider/portfolio/loanaccount/api/LoanChargesApiResource.java:498–504 and O1.
- O418 fineract-provider/portfolio/loanaccount/api/LoanChargesApiResource.java:501–507 and O1.
- O419 fineract-provider/portfolio/loanaccount/api/LoanChargesApiResource.java:524–530 and O1.
- O420 fineract-provider/portfolio/loanaccount/api/BulkLoansApiResource.java:106–110 and O1.
- O421 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:589–595 and O1.
- O422 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:704–710 and O1.
- O423 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1342–1348 and O1.
- O424 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1353–1357 and O1.
- O425 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1402–1408 and O1.
- O426 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1430–1436 and O1.
- O427 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1440–1445 and O1.
- O428 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1455–1461 and O1.
- O429 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:633–639 and O1.
- O430 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:769–775 and O1.
- O431 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:783–789 and O1.
- O432 fineract-provider/portfolio/loanaccount/api/LoanDisbursementDetailApiResource.java:64–70 and O1.
- O433 fineract-provider/portfolio/loanaccount/api/LoanDisbursementDetailApiResource.java:78–84 and O1.
- O434 fineract-provider/portfolio/savings/api/FixedDepositProductsApiResource.java:130–135 and O1.
- O435 fineract-provider/portfolio/savings/api/FixedDepositProductsApiResource.java:148–154 and O1.
- O436 fineract-provider/portfolio/savings/api/FixedDepositProductsApiResource.java:347–351 and O1.
- O437 fineract-provider/portfolio/savings/api/RecurringDepositProductsApiResource.java:126–131 and O1.
- O438 fineract-provider/portfolio/savings/api/RecurringDepositProductsApiResource.java:145–151 and O1.
- O439 fineract-provider/portfolio/savings/api/RecurringDepositProductsApiResource.java:327–331 and O1.
- O440 fineract-provider/portfolio/savings/api/RecurringDepositAccountTransactionsApiResource.java:171–177 and O1.
- O441 fineract-provider/portfolio/savings/api/RecurringDepositAccountTransactionsApiResource.java:174–180 and O1.
- O442 fineract-provider/portfolio/savings/api/RecurringDepositAccountTransactionsApiResource.java:212–218 and O1.
- O443 fineract-provider/portfolio/savings/api/RecurringDepositAccountTransactionsApiResource.java:216–222 and O1.
- O444 fineract-provider/portfolio/client/api/ClientsApiResource.java:179–185 and O1.
- O445 fineract-provider/portfolio/client/api/ClientsApiResource.java:537–543 and O1.
- O446 fineract-provider/portfolio/client/api/ClientsApiResource.java:548–554 and O1.
- O447 fineract-provider/portfolio/client/api/ClientsApiResource.java:567–573 and O1.
- O448 fineract-provider/portfolio/repaymentwithpostdatedchecks/api/RepaymentWithPostDatedChecksApiResource.java:105–111 and O1.
- O449 fineract-provider/portfolio/repaymentwithpostdatedchecks/api/RepaymentWithPostDatedChecksApiResource.java:122–126 and O1.
- O450 fineract-provider/portfolio/client/api/ClientTransactionsApiResource.java:292–297 and O1.
- O451 fineract-provider/portfolio/client/api/ClientChargesApiResource.java:161–167 and O1.
- O452 fineract-provider/portfolio/client/api/ClientChargesApiResource.java:188–194 and O1.
- O453 fineract-provider/portfolio/client/api/ClientChargesApiResource.java:194–200 and O1.
- O454 fineract-provider/portfolio/client/api/ClientChargesApiResource.java:213–218 and O1.
- O455 fineract-provider/portfolio/products/api/ProductsApiResource.java:143–148 and O1.
- O456 fineract-provider/portfolio/products/api/ProductsApiResource.java:158–164 and O1.
- O457 fineract-provider/portfolio/products/api/ProductsApiResource.java:177–183 and O1.
- O458 fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:308–324 and O149.
- O459 fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:308–324 and O149.
- O460 fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:308–324 and O149.
- O461 fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:308–324 and O149.
- O462 fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:308–324 and O149.
- O463 fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:308–324 and O149.
- O464 fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:359–384 and O150.
- O465 fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:359–384 and O150.
- O466 fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:359–384 and O150.
- O467 fineract-savings/portfolio/savings/api/SavingsAccountTransactionsApiResource.java:359–384 and O150.
- O468 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:323–349 and O194.
- O469 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:323–349 and O194.
- O470 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:323–349 and O194.
- O471 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:323–349 and O194.
- O472 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanApiResource.java:323–349 and O194.
- O473 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:247–279 and O199.
- O474 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:247–279 and O199.
- O475 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:247–279 and O199.
- O476 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:247–279 and O199.
- O477 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:247–279 and O199.
- O478 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:247–279 and O199.
- O479 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:247–279 and O199.
- O480 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:247–279 and O199.
- O481 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:247–279 and O199.
- O482 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:247–279 and O199.
- O483 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:247–279 and O199.
- O484 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:406–440 and O200.
- O485 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:406–440 and O200.
- O486 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:406–440 and O200.
- O487 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:406–440 and O200.
- O488 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:406–440 and O200.
- O489 fineract-working-capital-loan/portfolio/workingcapitalloan/api/WorkingCapitalLoanTransactionsApiResource.java:406–440 and O200.
- O490 fineract-loan/portfolio/loanaccount/api/LoanScheduleApiResource.java:77–95 and O246.
- O491 fineract-loan/portfolio/loanaccount/api/LoanScheduleApiResource.java:77–95 and O246.
- O492 fineract-loan/portfolio/loanaccount/rescheduleloan/api/RescheduleLoansApiResource.java:140–158 and O257.
- O493 fineract-loan/portfolio/loanaccount/rescheduleloan/api/RescheduleLoansApiResource.java:140–158 and O257.
- O494 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:687–710 and O422.
- O495 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:687–710 and O422.
- O496 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:687–710 and O422.
- O497 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:687–710 and O422.
- O498 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:687–710 and O422.
- O499 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:687–710 and O422.
- O500 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1336–1348 and O423.
- O501 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1336–1348 and O423.
- O502 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O503 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O504 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O505 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O506 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O507 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O508 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O509 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O510 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O511 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O512 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O513 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O514 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O515 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O516 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O517 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O518 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O519 fineract-provider/portfolio/loanaccount/api/LoansApiResource.java:1361–1408 and O425.
- O520 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O521 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O522 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O523 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O524 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O525 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O526 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O527 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O528 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O529 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O530 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O531 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O532 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O533 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O534 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O535 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O536 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O537 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O538 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O539 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O540 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O541 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O542 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O543 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:575–639 and O429.
- O544 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:748–775 and O430.
- O545 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:748–775 and O430.
- O546 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:748–775 and O430.
- O547 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:748–775 and O430.
- O548 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:748–775 and O430.
- O549 fineract-provider/portfolio/loanaccount/api/LoanTransactionsApiResource.java:748–775 and O430.
- O550 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O551 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O552 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O553 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O554 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O555 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O556 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O557 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O558 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O559 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O560 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O561 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O562 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O563 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O564 fineract-provider/portfolio/client/api/ClientsApiResource.java:480–511, 566–573 and O447.
- O565 fineract-provider/portfolio/repaymentwithpostdatedchecks/api/RepaymentWithPostDatedChecksApiResource.java:98–111 and O448.
- O566 fineract-provider/portfolio/repaymentwithpostdatedchecks/api/RepaymentWithPostDatedChecksApiResource.java:98–111 and O448.

### Limits of the reading

- I followed the shared approval decisions and command writes. The caller index records direct calls in production Java and the action branches I traced. I did not trace every route alias, validator, task-specific business record, nested transaction, import row outcome, security filter, generated handler or extension.
- I did not establish every typed task's permission mapping, which hooks and stores run in a deployment, or every route from a schedule, startup, message, file replay or recovery worker to business writes. I did not follow downstream event consumers or external service effects.
- I did not enumerate every permission seed, sample-data insert, maintenance script or customer module. I found a sample command insert in fineract-provider/src/main/resources/sql/migrations/sample_data/load_sample_data.sql:3949 and did not trace its use.
- I did not inspect a running tenant, installed dependencies, database collation or isolation, or external provider documentation. The snapshot does not establish the live configuration, request ordering, final outcome of an ambiguous commit or activity by outside writers.
