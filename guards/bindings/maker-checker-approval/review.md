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
