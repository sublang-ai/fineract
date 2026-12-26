<!-- SPDX-License-Identifier: Apache-2.0 -->

# Review note: binding maker-checker-approval

## What runs

`commands` runs `java/Build.java` on the copy. It reads the 36 Fineract sources named in `files` with `JavacTask` and does the following:

- It compiles 34 of them **whole and unchanged**: the three services, `CommandSource`, `CommandWrapper`, `Role`, `Permission`, the exceptions and the result types. Lombok members are generated in place of the annotation processor, and any Lombok form the build does not handle stops it.
- From `AppUser.java` it copies the permission members **verbatim**: `hasPermissionTo`, `hasAllFunctionsPermission`, `hasNotPermissionForAnyOf`, `validateHasPermissionTo`, `validateHasCheckerPermissionTo` and `isCheckerSuperUser`. They sit over the real `roles` field.
- From `ConfigurationDomainServiceJpa.java` it copies `isMakerCheckerEnabledForTask`, `isSameMakerCheckerEnabled` and `getGlobalConfigurationPropertyData` **verbatim**. Each copied member must be found exactly once.
- For each of the three services it generates a subclass that stands for Spring's proxy. That subclass runs each method the source marks `@Transactional` in a transaction of `Tx`. Self-calls bypass it, as they bypass Spring's proxy.

A kept fault therefore changes the classes that actually run. Any compile error fails the binding.

`java/stubs.txt` holds stand-ins for the collaborators: Spring/JPA annotations, Gson for hook payloads only, the request context, a single-attempt retry, the error mapper's status codes and `JsonCommand`'s fields. `java/driver` holds:

- `Store`: committed rows plus one persistence context per transaction. Repositories are transactional and `@Version` is checked.
- `Tx`: propagation REQUIRED, with rollback on unchecked exceptions and rollback-only when a joined call fails.
- `Driver`: the line protocol.

`binding.mjs` starts one JVM for each sequence, so no state is shared between sequences.

## World and events

The driver uses ana (id 1), ben (id 2) and client 7. Global maker-checker is on, and the permission `UPDATE_CLIENT` has maker-checker enabled. The change is `UPDATE CLIENT 7` with body `{"firstname":"After"}`. Its handler writes the client's first name through `Store`, inside the transaction it runs in.

| Event | Actor and path | Params, source and time |
| --- | --- | --- |
| `submit` | The maker, through `PortfolioCommandSourceWritePlatformServiceImpl.logCommandSource` | The maker holds `UPDATE_CLIENT`, plus `CHECKER_SUPER_USER` where `superUser`. Roles are set just before the call |
| `approve` | The approver. `resend=false` calls `approveEntry(id)`, which is what `MakercheckersApiResource` calls. `resend=true` calls `logCommandSource` with the same wrapper, and the code itself routes that through `isCheckerOnly`, `findPendingCommand` and `approveEntry` | The approver holds no task permission, plus `UPDATE_CLIENT_CHECKER` and `CHECKER_SUPER_USER` as the params state. `sameMaker` sets `enable-same-maker-checker` just before the call |

`approveEntry` has no other caller in production code; `grep` finds only the two routes above.

## Observations

The driver reads every observation after the call returns, with no transaction open, from what was committed.

| Field | Where it comes from |
| --- | --- |
| `applied` | The client's committed first name |
| `state`, `checker` | The committed command-source row, with its status read through `CommandProcessingResultType` |
| `dispatched` | Whether the handler ran during the call |
| `refused` | An expected refusal reached the caller because the command was no longer pending, the resend lacked a pending change, the actor lacked permission or the maker could not check the change. A rollback to await approval is a normal submission. Unexpected exceptions fail the binding. |

What each observation exposes:

- **A self-approval:** a commit with the maker recorded as checker (fault `same-maker-approves`, which restores the FINERACT-1977 defect).
- **An unqualified approver:** a commit by an approver without checker permission (`checker-permission-unchecked`).
- **A change not held at submission:** it is committed and processed when submitted (`submission-not-held`).
- **A held write that was not rolled back:** `applied` turns true while the row still waits (`held-write-not-rolled-back`). This would stay hidden if only the status were read.

## Reauthentication while the change waits

`PortfolioCommandSourceWritePlatformServiceImplTest` mocks command execution.
`MakercheckerTest.testMakerCheckerOn` needs a running server and checks other tasks through the inbox.
`DetachedApprovalTest.reauthenticateAcrossRefusals` uses the copied services and the same committed reads as the driver.
Each login creates a fresh principal for Ana (1001) or Ben (1002). Ana's ID has equal value and a distinct boxed instance on each call.
The test follows four refusals across both routes and a setting change, then Ben's qualified resend and Ana's refused attempt after release.
TLC matched all seven records. Six were inside the rule. Both sources caught the four faults above.
With `boxed-maker-id`, comparing IDs by reference left all 483 driver records unchanged.
Only the test exposed Ana's own resend committing the update and recording her as checker at record 2.

## Tracing the model to the code

Translation `a` is the one checked against the code.

**Submit:**

- `CommandSourceService.validateMakerChecker` marks the change as checked by a super-user maker, so it commits.
- Otherwise it marks the change as awaiting approval and throws `RollbackTransactionNotApprovedException`, which rolls back the handler's write.
- `SynchronousCommandProcessingService.executeCommandInTransaction` then saves the row as awaiting.

**Approve:** `validateMakerCheckerTransaction` checks the following in order. A refusal is thrown before `executeCommand`, so the handler never runs.

1. The row must still await approval.
2. `validateHasCheckerPermissionTo` must pass.
3. Unless the same-maker setting is on or the approver is a super-user, the approver must not be the maker.

For a resend by someone who is not checker-only, `validateHasPermissionTo` refuses first. A resend of a change that is already processed finds no pending row and gets `MakerCheckerCheckerOnlyInitiationException`.

**The rule operators:** `When`, `While` and `Shall` follow maker-checker-1. The rule applies until the change is committed or processed. The later approval in "a released change is not released again" lies outside it, and Ben approves both times, so separation of duties cannot be what refuses it.

## Paths not covered, so the claim is narrower

- **Batch API.** It runs an enclosing transaction, `BatchRequestContextHolder` is stubbed to false, and `getInitialCommandSource` is not persisted. Approvals made through batch are not exercised.
- **Rejecting or deleting a waiting change** (`rejectEntry`, `deleteEntry`).
- **`isChangeOfOwnUserDetails`**, which bypasses maker-checker for a user's own details.
- **Sanitized commands.**
- **Retry and recoverable errors.** The stub makes a single attempt.
- **Concurrent approvals of one row.** These are serialized only by the row's `@Version`, which `Store` checks but no sequence overlaps.
- **`ALL_FUNCTIONS`.** It implies every permission, including the checker super-user permission.
- **Other tasks and handlers.**
- **Real JPA, Spring and the database.** They are emulated by `Store` and `Tx`, so the transaction boundaries come from the `@Transactional` annotations in the source.

## maker-checker-2

This revision changes nothing the guard checks. It follows one protected client update, one submission and successive approval attempts. The comparison with [the account](account.md) leaves work outstanding.

### Outstanding

The questions below are for the person deciding what `maker-checker-1` means. Each concerns a possible outcome **as read, no run has shown it**.

- **Own account.** If `UPDATE_USER` or `CHANGEPWD_USER` requires approval, does passing approval as true for one's own details or password let an ordinary maker commit or record the change as processed without either release?
- **Typed commands.** Can an ordinary maker create a protected payment type without either release? The handler saves it and the synchronous dispatcher sets processed. The guard misses both business commit and stored audit state, including skips, replays and worker failures.
- **Which change?** Does a resend identify the same business data and target, the same stored text or one particular waiting row? Changed or missing fields, remapped external IDs and competing matches can change whose approval is needed.
- **Which release?** If one checker passes validation, another rejects the row and the first reloads it and proceeds with approval still true, does the earlier decision stand? Deletion and overlapping approvals also leave unchecked whether the change still waits when acted on.
- **When?** Which read decides whether protection applies and when must authority and the same-maker exception hold if settings or grants change during the call or before a retry?
- **Related tasks.** Does a parent's release cover protected activation, savings, association and datatable writes? Could discarding or replacing a child's approval flag let it take effect without its own release?
- **Physical tables.** What counts as commitment if registration rolls back but the table survives until rejection cleanup?

The following histories also lack a case and a model step.

- With both task and checker grants, inbox authority and resend routing go unchecked. With no prior submission the guard cannot check that a checker-only request releases nothing.
- Duplicate searches, reused request numbers, key collisions, imports, purge and task renaming can separate the approved row from the write or processed record. The guard cannot tell which change a release covers.
- Masking, job restrictions, other handlers, failed saves, recovery and retry can change whether a write runs, commits or leaves a processed row even after rollback. The guard cannot tell which effect came first or whether it had a release.
- Batch subrequests, response saves and competing versions can change which effects survive and which release precedes them. A second call after completion does not exercise overlap.

### Gaps in the evidence

`Store` and `Tx` supply the committed observations above. The guard uses Java equality and ordering for resends. It exercises neither the real Spring and EclipseLink transactions nor selection, version checks, rollback and commit on PostgreSQL or MySQL. The handler writes a constant and the driver reads row 1, so a wrong target or body can go unseen.
The driver calls services directly with fresh request state, supplied principals, roles and settings, updates allowed and one attempt. Web routing, authentication, `ALL_FUNCTIONS`, caches and real configuration changes are unexercised.
Only `DetachedApprovalTest` supplies probe records. No case specifies its full sequence of fresh logins and refusals, or an ordinary submission marked processed with its write rolled back. The rule reads both effects, but the forbidden submission case specifies only `applied`.

### Where the entries fit

**In the model** means what the guard holds today. **Outstanding** means a difference still to put in the model. **Open** marks what the reading could neither establish nor exclude. The entry numbers refer to the account and its source list.

#### In the model

- H1–H2, H5, O11–O12, T1, R1. For the one unmasked update, `submit` and `approve` report handler entry, refusal, committed write, row status and checker separately. Ordinary submission rolls back and leaves a waiting row. Super-user submission and successful approval commit and process it. These are outcomes at return. The model has no intermediate saves.
- H3–H4, I4–I5, O1, O6. The task requires approval and the maker has task permission. The events keep maker and approver IDs, checker and super-user grants and the same-maker switch. The switch excuses identity alone. A refusal leaves the next attempt possible.
- O4–O5, I1–I2, T3–T4. `approve` distinguishes inbox from identical resend by an actor without task permission. With one row, finding it waiting leads to the same authority check. After processing, a resend finds no waiting match and the inbox refuses the row. The case checks that refusal after the rule has stopped applying.
- O445, I7. `submit` stands for the service call for client 7 with the fixed update body. The driver supplies the wrapper directly. `ClientsApiResource.java:468–476,534–543` resolves the client first. `UpdateClientCommandHandler.java:37–41` passes the actual ID and command on, unlike the handler in `Driver.java:119–129`.

#### Outstanding in the model

- H1, H5, O1, O4–O6, I1–I2, T3, T5, R2. Keep tenant, actual request, maker, number and version separately. O1's duplicate check and O4's resend share a search. A task holder can pass the permission test above and reach duplicate handling or submit anew, even with checker permission. A checker alone needs a match before O5. Two searches can finish before either insertion with distinct keys. Greatest matching ID decides whose maker ID O6 tests, regardless of commit order.
- I2 uses action, entity, waiting status and database comparison of JSON (`{}` for null input), then resource and subresource if a resource is present, otherwise loan and transaction if a transaction is present, otherwise no match. O4 passes the number to O5, which reads again and rebuilds from storage. Keep absence, one and several matches and any intervening change (`PortfolioCommandSourceWritePlatformServiceImpl.java:74–83,98–118,173–188`).
- O2–O3, O285–O286. Both own-user branches join O9 with approval true, skipping the ordinary task and duplicate checks. Keep the target ID, password-renewal exemption, masking and the restriction on changing one's roles or office. Both permissions start with approval disabled and fall outside the exclusions in `PermissionWritePlatformServiceJpaRepositoryImpl.java:58–72`. See `CommandWrapper.java:228–230`, `PortfolioCommandSourceWritePlatformServiceImpl.java:65–72,94` and `CommandSourceService.java:213–229`.
- O7–O8, T2–T4, R1. Both reuse O6. Rejection saves a checker and rejected status before cleanup. Deletion calls `deleteById` in a transaction. Neither by itself records processing. Keep validation, reload, repeat lookup and save apart. A missing row stops reload, processed stops execution at the key check and rejected falls through. Two calls can validate and enter the handler before either commits. `CommandSource.java:206–209` checks stale updates without serializing those earlier steps.
- H1, H5, O9–O10, I1, I3, T5, R2, R4. The request number wins over a remembered number, then the input number. The selected row supplies a key, while the incoming action and entity select the repeat with that key. Keep the reconstructed input even if another row wins. Without a number, key source, prior failure, status and insertion conflict can decide whether execution starts (`SynchronousCommandProcessingService.java:130–166,175–176,351–371`).
- H2, H5, O11–O16, T1–T2, T4, T8, R1, R4. Keep handler rollback requests, masking refusal, the interval before the waiting save and failure to store a missing number after business return. A failed waiting save can be retried. Retry keeps the original approval but can read a new version or repeat initial selection if no number was retained. A final error save uses the object's current fields and sets error only for a non-200 code. Keep possible processing separately from business commit, recovery by changing the key, and the conflict reread with or without a retained commit result.
- O17–O20, T2, T8, R4. Web and batch response writers share a conditional reread and versioned save. Web response tests differ from the batch header and return path. Both batch modes have subrequest attributes. O19 permits earlier commits to stand. O20 shares earlier work and flushes, defers insertion, omits separate waiting and failure saves and retries the outer transaction (`BatchApiServiceImpl.java:105–125,138–165`).
- H3–H4, O26–O27, I4, T7, R3. Keep the tenant, global and task reads before and after the handler, the distinct same-maker read, missing or ambiguous lookups, cache mode and eviction. A handler can change the settings it will be judged under.
- O28–O36, I5, T7, R3. Keep user and role availability, assignment restrictions, grant changes, exact then case-insensitive permission selection and the principal seen at each check. `ALL_FUNCTIONS` gives the modeled super-user submission but also gives task permission at approval (`AppUser.java:486–507,555–565`).
- I6–I7, O5, O11. Blocking jobs can stop a validated call. Resource-specific routing, registered handlers, unsupported requests and their transaction and rollback decisions determine what reaches storage.
- O37–O41, I10, T7. Keep registration, table creation, generated permissions, revocation, cache changes and the report writes themselves. A changed grant matters wherever a later lookup can use it.
- O42–O44, I10, T7. Creation and activation share savings opening. Keep the activating user, savings account chosen and both durable effects. Creation combines activation and savings requests for rollback by OR (`CommandProcessingResultBuilder.java:133–135`). O6 checks the parent permission.
- O45–O48, I7, I10, T7. Keep each related target, grant and effect. O45 writes entries and returns the combined flag (`EntityDatatableChecksWritePlatformServiceImpl.java:220–235`). O48 refuses a protected typed group or center task for an ordinary user before the handler's business call. O46 checks activation. In O47 association can replace the activation decision (`GroupingTypesWritePlatformServiceJpaRepositoryImpl.java:273–285`).
- H6, O49–O53, I9, T9, R5. Synchronous, future and queue dispatch share handler selection but differ in worker completion and caller waits. Keep key plus discriminator, claim age, payload comparison, skip, replay, failure, business commit and separate audit writes or fallback. `PaymentTypeCreateCommand.java:30–38` names the task. `PaymentTypeCreateCommandHandler.java:39–43` calls `PaymentTypeWriteServiceImpl.java:48–53`, which saves and flushes. `SynchronousCommandDispatcher.java:60–66` sets processed before after-hooks. The permission can be enabled under the same exclusions as O2–O3. No equivalent of `GroupMakerCheckerGuard.java:40–48` is visible in these steps.
- O54, T9, R5. Keep any contention with another write that can change its outcome.
- O55–O57, I10, T6, R2, R6. Keep initial switches, schema, identity, unique keys and versions. Purging by status and cutoff can remove a key or row another attempt reads. It does not restart a completed obligation. Renaming a task includes waiting rows and can change the permission checked later. Keep earlier reads where they fix a transaction's view.

#### Paths sharing an operation

These differences are outstanding except for the fixed O445 request above. Sharing O1 means sharing its routing decision. No client-update run exercises another caller's checks.

- O60–O115, O119–O120, O130–O197, O199–O200, O202–O207, O209–O211, O218–O269, O271–O280, O282–O283, O290, O297–O307, O322–O324, O339–O344, O352–O354, O376, O385–O425, O427–O443, O446–O457 enter O1. Keep the chosen action and entity for authority, resolved and supplied targets and body for matching, key for repeats, prior reads and the selected handler's actual effect.
- O116–O118 enter O1 for O39–O41. Keep each report write and the grant changes it causes. O121–O129 enter O1 for schema, registration or entry work. Keep O37–O38 where applicable and distinguish table, parent and entry IDs for I2 and I7.
- O198, O201, O212–O217, O346–O351, O379–O384, O426 can refuse permission before O1 even for a checker. Interest pauses check read authority and carry a loan number or external ID. O426 resolves the target before submission.
- O208, O308, O345, O372, O374, O375 call O45 for working capital loan, loan product, group, loan, savings and client creation respectively. All discard its return. Keep each parent's decision and commit, including the typed group path.
- O270 enters O1 from O19 or O20. Keep the subrequest's attributes and earlier work in the batch.
- O281, O377–O378 enter O1 for O26–O27. O378 looks up the configuration number by name first (`GlobalConfigurationApiResource.java:151–164`). Keep the selected number through any later change.
- O284–O287, O291–O296 enter O1 for O28–O36. Keep self-targeting in O285–O286 as above, and the user, role and permission changes later calls see.
- O288–O289 select a non-closed loan by account number before O1. Keep the selected ID even if the account changes before disbursement or repayment (`InteropServiceImpl.java:517–537,550–555`).
- O309–O321, O325–O338 enter O1 per import operation. Keep earlier submissions, their returned targets, the transaction, key and any surviving request attributes. A loan application, approval and disbursement can feed one another (`LoanImportHandler.java:496–579`).
- O355–O371, O373 take O48 within typed dispatch O49–O53. Keep group versus center and the action checked. O357 adds O46 and O367 adds O47, including O345 where applicable.
- O444 enters O1 with O42's activation and savings decisions. O445 shares O1 only after client resolution. Neither that resolution nor a different target is exercised.
- The following branches pass through their parent to O1. Keep each branch's task, permission, target shape, lookup and handler effect through to O11.

| Action branches | Parent |
| --- | --- |
| O458–O463, O464–O467 | O149, O150 respectively |
| O468–O472, O473–O483 | O194, O199 respectively |
| O484–O489 | O200. O485–O487 resolve the transaction number first. O484 and O488–O489 can carry an external transaction ID instead, changing the I2 lookup and allowing resolution on each attempt (`CommandWrapperBuilder.java:813–855`). |
| O490–O491, O492–O493 | O246, O257 respectively |
| O494–O499, O500–O501, O502–O519 | O422, O423, O425 respectively |
| O520–O543, O544–O549 | O429, O430 respectively |
| O550–O564 | O447. O550 adds O43 and any savings opening under O44. |
| O565–O566 | O448 |

#### Left out

- H1–H2, O11–O12, O17–O18. Client address, display times, returned IDs, flags, response and hook formatting supply no release decision. O5 rebuilds from the submitted fields (`PortfolioCommandSourceWritePlatformServiceImpl.java:102–116`). Keep routing fields, purge eligibility, response class and save effects as above.
- H3–H4, O32–O36. Names and descriptions add no grant once identity and eligibility are fixed. `Role.java:94–103` tests the permissions without consulting the disabled flag. Restrictions on assignment and changes to the grant set still matter.
- O21–O25, I8, T6. Standalone inbox, template and audit queries display choices without reserving the row. The caller supplies a number and O6 reads and authorizes it afresh (`PortfolioCommandSourceWritePlatformServiceImpl.java:133–151`).
- O39–O41. A report read grant alone supplies neither a task checker code nor checker super-user authority (`AppUser.java:555–565`).
- H6, O54. Formatting and timestamps beyond expiry and storage effects do not decide dispatch. The response update sets only status code and body on a matching null response (`JdbcCommandRepository.java:46–53`). It changes neither claim identity nor processed state.
- O56, O58–O59, I10. Once the starting schema and values are fixed, installation steps add no approval. The backfills read command history to change savings or loan data without updating the approval row.
- O60–O566. Endpoint spelling and presentation alone add no decision where earlier work, request, transaction and handler effect coincide. This leaves caller-specific work open below.
- R2, R4. Exact UUID characters, wall time and retry delay add no release condition once key equality, collisions, cutoffs, expiry and intervening work are kept.

#### Open

- O60–O566, I1–I7, R4, R6. The index does not settle every validator, alias, external lookup, import's request lifetime or nested transaction. Which task and row are acted on, and whether the authorized write survives, remain unchecked there.
- T1–T9, R1–R6. Local sources do not settle deployed isolation, comparisons, views after waits, deletion versions, physical schema rollback, ambiguous commits, principal refresh, cache visibility, installed hooks, stores or worker context. Which obligation is live, which grants apply and which effect lands first remain unchecked under those conditions.
- O55–O59, I10, T6, R6. Live migration overlap and the effect of backfilled business data on a later handler remain unknown. The guard cannot establish the target or outcome in those histories.
- O11–O12, O49–O54, R1, R5–R6. Independent transactions, extensions, outside writers and downstream consumers were not traced far enough to say whether a protected effect survives rollback or precedes approval.

### Histories behind the guard

The R5 study in `docs/guard-selection/evidence.md:65` names pending matching (FINERACT-2753) and disbursement (FINERACT-2688). The identical resend and qualified colleague are covered for the client fixture. Changed requests, competing matches and real loan status are outstanding. `MakercheckerTest` and `MakerCheckerLoanDisbursementTest` exercise other tasks, including activation, rejection cleanup and loan disbursement. The service unit tests supply repository results or failures. None of those tests feeds this guard.

The [FINERACT-1977 replay](../../../docs/guard-selection/replay/FINERACT-1977.md) reports partial detection. The early commit while the row waited ended the obligation before the observed self-approval. A super-user waiting differed from the case. The historical code lacked checker-only resend on both sides of the fix, so the unchanged resend case failed and no fault reproduced the forbidden resend there.

On the fixed historical code, `same-maker-approves` exposed self-approval through both commitment and processing. `checker-permission-unchecked` exposed the unqualified colleague and the unqualified maker with the override. `submission-not-held` and `held-write-not-rolled-back` separately exposed early commitment. The detached probe caught `boxed-maker-id` at record 3 there and at record 2 with resend as reported above. These are earlier observations. No guard run was made for this note.
