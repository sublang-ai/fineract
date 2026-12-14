<!-- SPDX-License-Identifier: Apache-2.0 -->

# Review note: binding maker-checker-approval

## This replay

This note is the binding as adapted to replay FINERACT-1977 on the history around `16eac933d6`.
The rule, the cases, the translations, the proof files and the approval record are develop's, byte for byte.
Only the harness and the file list differ from develop's:

- **The handler's write.** The driver's handler is develop's. Its write goes through `Store.writeClientFirstname`, which joins the transaction the pipeline has open and commits on its own where the pipeline has none, as the `@Transactional` `UpdateClientCommandHandler.processCommand` does. Before the fix the pipeline opens none around the handler (`SynchronousCommandProcessingService.executeCommand` carries no `@Transactional` and calls the handler directly), so the write commits at submission. The fix moves the call into `CommandSourceService.processCommand`, which is `@Transactional` and throws inside it.
- **The retry fallback.** `executeCommand` carries Resilience4j's `@Retry(fallbackMethod = "fallbackExecuteCommand")`. The generated proxy makes one attempt and gives the exception it ends with to the fallback on the target, as the aspect does. Before the fix the fallback turns `RollbackTransactionAsCommandIsNotApprovedByCheckerException` into `logCommand`, which saves the row as awaiting and returns a result; from the fix on it rethrows.
- **`REQUIRES_NEW`.** The proxy runs it as `REQUIRED` and stops the driver if a transaction is already active. No sequence calls one inside a transaction.
- **The build.** It compiles whichever of the two held-change exceptions the copy has, copies `isCheckerSuperUser` and `isSameMakerCheckerEnabled` only where the source has them, and builds each service through its one constructor from the driver's collaborators, so one harness builds both sides of the fix. `CommandSource.checker` is read by reflection, since the entity has no getter before the fix. `@Version` is checked only where the entity has the field; here it has none.
- **The same-maker setting before the fix.** The driver still writes the row `enable-same-maker-checker` into its stand-in for `c_configuration`. Before the fix no code reads it and Liquibase holds no such row.
- **The resend route.** The model is develop's, where a qualified colleague's resend approves the change (`isCheckerOnly`, `findPendingCommand`). This revision has no such route, before or after the fix: `validateHasPermissionTo` in `logCommandSource` refuses a sender without the task permission. Those steps are reported as `Code differs from the model`, and the permitted case "a colleague releases it by sending it again" fails. `DetachedApprovalTest` is adapted to what this revision does: Ben's resend is refused and he releases the change from the inbox.

## What runs

`commands` runs `java/Build.java` on the copy. It reads the Fineract sources named in `files` with `JavacTask` and does the following:

- It compiles all but two of them **whole and unchanged**: the three services, `CommandSource`, `CommandWrapper`, `Role`, `Permission`, the exceptions and the result types. Lombok members are generated in place of the annotation processor, and any Lombok form the build does not handle stops it.
- From `AppUser.java` it copies the permission members **verbatim**: `hasPermissionTo`, `hasNotPermissionTo`, `hasAllFunctionsPermission`, `hasNotPermissionForAnyOf`, `validateHasPermissionTo`, `validateHasCheckerPermissionTo` and, where the source has it, `isCheckerSuperUser`. They sit over the real `roles` field.
- From `ConfigurationDomainServiceJpa.java` it copies `isMakerCheckerEnabledForTask`, `getGlobalConfigurationPropertyData` and, where the source has it, `isSameMakerCheckerEnabled` **verbatim**. Each copied member must be found exactly once.
- For each of the three services it generates a subclass that stands for Spring's proxy. That subclass runs each method the source marks `@Transactional` in a transaction of `Tx`. Self-calls bypass it, as they bypass Spring's proxy.

A kept fault therefore changes the classes that actually run. Any compile error fails the binding.

`java/stubs.txt` holds stand-ins for the collaborators: Spring/JPA annotations, Gson for hook payloads only, the request context, the error mapper's status codes and `JsonCommand`'s fields. `java/driver` holds:

- `Store`: committed rows plus one persistence context per transaction. Repositories are transactional.
- `Tx`: propagation REQUIRED, with rollback on unchecked exceptions and rollback-only when a joined call fails.
- `Driver`: the line protocol.

`binding.mjs` starts one JVM for each sequence, so no state is shared between sequences.

## World and events

The driver uses ana (id 1), ben (id 2) and client 7. Global maker-checker is on, and the permission `UPDATE_CLIENT` has maker-checker enabled. The change is `UPDATE CLIENT 7` with body `{"firstname":"After"}`. Its handler writes the client's first name through `Store`, in a transaction it joins or begins.

| Event | Actor and path | Params, source and time |
| --- | --- | --- |
| `submit` | The maker, through `PortfolioCommandSourceWritePlatformServiceImpl.logCommandSource` | The maker holds `UPDATE_CLIENT`, plus `CHECKER_SUPER_USER` where `superUser`. Roles are set just before the call |
| `approve` | The approver. `resend=false` calls `approveEntry(id)`, which is what `MakercheckersApiResource` calls. `resend=true` calls `logCommandSource` with the same wrapper, which at this revision checks the task permission like any submission | The approver holds no task permission, plus `UPDATE_CLIENT_CHECKER` and `CHECKER_SUPER_USER` as the params state. `sameMaker` sets `enable-same-maker-checker` just before the call |

`approveEntry` is called by `MakercheckersApiResource` alone at this revision.

## Observations

The driver reads every observation after the call returns, with no transaction open, from what was committed.

| Field | Where it comes from |
| --- | --- |
| `applied` | The client's committed first name |
| `state`, `checker` | The committed command-source row, with its status read through `CommandProcessingResultType` |
| `dispatched` | Whether the handler ran during the call |
| `refused` | An expected refusal reached the caller because the command was no longer pending (`CommandNotAwaitingApprovalException`), the actor lacked permission (`NoAuthorizationException`) or the maker could not check the change (`UnsupportedCommandException`). A rollback to await approval is a normal submission. Any other exception fails the binding. |

What each observation exposes:

- **A self-approval:** a commit with the maker recorded as checker (fault `same-maker-approves`, the reverse of the comparison the FINERACT-1977 fix added).
- **An unqualified approver:** a commit by an approver without checker permission (`checker-permission-unchecked`).
- **A change not held at submission:** it is committed and processed when submitted (`submission-not-held`).
- **A held write that was not rolled back:** `applied` turns true while the row still waits (`held-write-not-rolled-back`). This would stay hidden if only the status were read. It is the other defect the FINERACT-1977 fix removed, and the one the before-stage report prints.

## Reauthentication while the change waits

`DetachedApprovalTest.reauthenticateAcrossRefusals` uses the copied services and the same committed reads as the driver.
Each login creates a fresh principal for Ana (1001) or Ben (1002). Ana's ID has equal value and a distinct boxed instance on each call.
The test follows five refusals across both routes and a setting change, then Ben's qualified approval from the inbox and Ana's refused attempt after release: eight records.
Before the fix its first assertion fails, because the submission's write is already committed.

## Tracing the model to the code

Translation `a` is the one checked against the code. The model is develop's. It follows this revision's code from the fix on, except for approval through a resend.

**Submit:**

- `SynchronousCommandProcessingService.executeCommand` saves the row, and marks it checked by a super-user maker.
- `CommandSourceService.processCommand` runs the handler in one transaction. For a super-user it commits. Otherwise it marks the change as awaiting approval and throws `RollbackTransactionNotApprovedException`, which rolls back the handler's write.
- The catch in `executeCommand` then saves the row as awaiting.

**Approve:** `validateMakerCheckerTransaction` checks the following in order. A refusal is thrown before `executeCommand`, so the handler never runs.

1. The row must still await approval.
2. `validateHasCheckerPermissionTo` must pass.
3. Unless the same-maker setting is on or the approver is a super-user, the approver must not be the maker.

A resend is refused by `validateHasPermissionTo` in `logCommandSource`, since the approver holds no task permission. The model expects a resend to be judged as an approval, so it differs from the code wherever such a resend would release the change.

**The rule operators:** `When`, `While` and `Shall` follow maker-checker-1. The rule applies until the change is committed or processed. The later approval in "a released change is not released again" lies outside it.

**Before the fix** the code differs from this model at four places: an ordinary maker's write commits at submission, a super-user's change waits like any other, the approver is never compared with the maker, and a resend approves nothing. Every sequence starts with a submission, so the before-stage report prints only the first two; the third shows there as failed fields of the case "the maker is refused".

## Paths not covered, so the claim is narrower

- **Batch API.** It runs an enclosing transaction, `BatchRequestContextHolder` is stubbed to none, and `getInitialCommandSource` is not persisted. Approvals made through batch are not exercised.
- **Handlers that are not `@Transactional`.** The driver's handler stands for `UpdateClientCommandHandler`.
- **Rejecting or deleting a waiting change** (`rejectEntry`, `deleteEntry`).
- **`isChangeOfOwnUserDetails`**, which bypasses maker-checker for a user's own details.
- **Sanitized commands.**
- **Retry and recoverable errors.** The proxy makes a single attempt.
- **Concurrent approvals of one row.** No sequence overlaps two.
- **`ALL_FUNCTIONS`.** It implies every permission, including the checker super-user permission.
- **Other tasks and handlers.**
- **Real JPA, Spring and the database.** They are emulated by `Store` and `Tx`, so the transaction boundaries come from the `@Transactional` annotations in the source.
