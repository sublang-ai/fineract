# FINERACT-2304 · the handler run again after a failed result save

| | |
| --- | --- |
| Rule | [R2a · command retries](../../../specs/packages/command-retries.md), guard `command-retries-2` |
| Defect | [FINERACT-2304](https://issues.apache.org/jira/browse/FINERACT-2304). The handler call and the result save shared one retried supplier. When the result save failed after the business write had committed, the internal retry ran the handler again. |
| Upstream fix | [`2c77f6a277`](https://github.com/apache/fineract/commit/2c77f6a277) |
| Replay branch | [`guard-history/FINERACT-2304`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2304) |
| Outcome | **Detected in part.** The guard as it stands on `develop` does not detect this: it reports `Code differs from the model`, at a step the rule does not forbid. A guard revised for this revision's transaction structure reports the defect before the fix and `Rule proved, code validated` after it. Its cases are changed and no person has approved them, so it passes at no stage. Read the [limits](#limits-of-this-replay). |

## What the guard reported

Each stage is one commit on the replay branch with its full report beside it.

| Stage | Commit | Code under test | Guard | Result | Report |
| --- | --- | --- | --- | --- | --- |
| Before, `develop`'s guard | `898c11a3d3` | parent of the fix, `e77f783609` | rule, cases, translations and proofs as on `develop` | `Code differs from the model` | `docs/guard-replay/FINERACT-2304/before-develop-model.txt` |
| Before, model follows the code | `4bf9c6d732` | the same | cases and translations revised, no proof files | `Rule broken on the model` | `…/before-model-follows-code.txt` |
| Before, model keeps the rule at one step | `e78f563d80` | the same | as above, one arm of each translation stated from the rule | `Violated on the code` | `…/before-model-keeps-rule.txt` |
| After | `dded37d76c` | with `2c77f6a277` merged (`86ba9abfcc`) | revised, model follows the code | `Rule proved, code validated`, **does not pass**: not approved | `…/after.txt` |

There is no repair stage. Every report ends `0 of 1 guards pass.`

The first report was committed at `898c11a3d3` as `before.txt` and renamed at `4bf9c6d732`.

### Before the fix, with `develop`'s guard

On `develop` the handler's business write and the receipt commit in one transaction. A failed receipt save rolls both back, and `develop`'s permitted case “rolled back save” lets the internal retry run the handler. At the parent of the fix they commit apart, so the first step already differs:

```text
Code differs from the model — found at step 1 of this sequence
  1. submit target=original failure=2
     the model gives invoked=true wrote=false receipt=false
     the code gave   invoked=true wrote=true receipt=false
     not forbidden by the rule
Case failed — case "rolled back save", step 1, field wrote: stated false, observed true
```

This is not a detection. The difference is `not forbidden by the rule`, and the guard never reaches the retry. Of the model's 272 steps, 118 matched, 8 gave another effect and 146 were not reached. Of 858 records in 281 sequences, 446 matched, 157 were not the model's and 255 were not judged. The approval was still current here (`Approval: approved`).

### Before the fix, with the model following the code

The model is revised for this step structure: a failed result save leaves a committed write without a receipt, and such a scope counts as guarded. The retry there says what the code does.

```text
On the model: Rule broken on the model — TLC 2.19 found it at step 2 of this sequence, in the model of translation a
  1. submit target=original failure=2 -> invoked=true wrote=true receipt=false
  2. retry
     the model gives invoked=true wrote=true receipt=true
     forbidden by the rule
Proofs: not checked — the rule is broken on the model
On the code: not validated — the rule is broken on the model
Result: Rule broken on the model
```

This is the result a model that follows the code gives, and the primary before result. It rests on a reading of the code alone: Spex checked no proof and ran no code. The commit has no proof files. All three kept faults are `not tried` and all four forbidden cases are `reproduced by no kept fault`.

### Before the fix, on the code

To have the real call judged, the next commit changes one arm in each translation. It is marked in both files as stating what `command-retries-1` requires and not what this revision's code does: the internal retry after a failed result save is refused. Every other step still follows the pre-fix code.

```text
On the code: 272 steps tested, each after a shortest sequence from a fresh start: 264 gave the model's effect, 8 an effect the rule forbids, 0 another effect, 0 not reached
  the 4 permitted cases went as their steps state
  the project's tests ran with the probes on: 2 sequences of records, each whole
  880 records in 282 sequences: 871 matched, 9 gave an effect the rule forbids, 0 not the model's, 0 not judged; the rule applied at 219; they reached 265 of the model's 272 steps; 20 matched beyond the declared values
  Violated on the code — found at step 2 of the forbidden case "replay after failed save"
    1. submit target=original failure=2 -> invoked=true wrote=true receipt=false
    2. retry
       the model gives invoked=false wrote=false receipt=false
       the code gave   invoked=true wrote=true receipt=true
       forbidden by the rule
Result: Violated on the code
```

The write commits and the receipt save fails. The retry then runs the handler again and commits a second write. That is the reported defect. Before the fix, `processCommand` (its own transaction) and `saveResultSameTransaction` both sit inside the supplier that `retryWrapper` retries. On the retry the `UNDER_PROCESSING` branch of `exceptionWhenTheRequestAlreadyProcessed` throws only when the last exception is absent or the under-processing exception. A recorded storage failure passes.

The model has 32 states and 272 steps, and the rule applied at 172. The proof system accepted both proof files: each model keeps the rule and `b` agrees with `a`.

The three kept faults of this stage are caught. Under “replay after failed save” the report lists `free-success-key`, `premature-purge` and `retry-skips-status` as reproducing the case. Those three lines are not evidence about the faults, because the unfaulted tree does that itself.

An independent verifier reran `verify --full` at `e78f563d80`. Its report matched the stored one except for the revision line and the `Check record` line.

### After the upstream fix

The fix moves the result save into a retry of its own, `persistenceRetry.executeSupplier`, outside the handler call. The model follows that: after a failed result save the released retry stores the result without entering the handler.

```text
On the code: 272 steps tested, each after a shortest sequence from a fresh start: each gave the model's effect
  the 4 permitted cases went as their steps state
  the project's tests ran with the probes on: 2 sequences of records, each whole
  880 records in 282 sequences: 880 matched, 0 not judged; the rule applied at 219; they reached 272 of the model's 272 steps; 20 matched beyond the declared values
Result: Rule proved, code validated
```

All four kept faults are caught and every forbidden case is reproduced by a kept fault. The reverse of the fix in the service file, kept as the fault `result-save-in-retried-supplier`, brings back the before stage's sequence and effect:

```text
Kept fault result-save-in-retried-supplier: caught at step 2 of the forbidden case "replay after failed save"
  1. submit target=original failure=2 -> invoked=true wrote=true receipt=false
  2. retry
     the model gives invoked=false wrote=false receipt=true
     the code gave   invoked=true wrote=true receipt=true
     forbidden by the rule
```

The hunks of that patch equal `git diff 2c77f6a277 2c77f6a277^` of `SynchronousCommandProcessingService.java`. “replay after failed save” is reproduced by it and by `retry-skips-status`, which carries the same reverse.

The guard still does not pass:

```text
Does not pass — not approved
```

The verifier's rerun at `dded37d76c` matched the stored report in the same way as the before stage. It also drove the fixed tree with the before stage's driver, without the pause on the result-save retry. By hand, `original 2` gives `{true,true,true}` and then `original 0` gives `{false,false,true}`, and the same holds for failure 1. Spex itself reports `Result: Inconclusive` there (`a failing binding: retry threw: Java observer exited during retry`), since no outer retry is offered. So the absence of the defect after the fix does not depend on that pause.

## What stayed and what changed

The guard is **not** byte-identical to `develop`. Of the files a replay should leave alone, only the approval record is:

```sh
git diff --stat develop guard-history/FINERACT-2304 -- specs/packages/command-retries.md \
  guards/command-retries-2/{approval.json,guard.yaml,translations,proofs}
```

```text
 guards/command-retries-2/guard.yaml          | 14 ++++-
 guards/command-retries-2/proofs/a_proofs.tla |  5 +-
 guards/command-retries-2/proofs/b_proofs.tla |  7 ++-
 guards/command-retries-2/translations/a.tla  | 87 ++++++++++++++++------------
 guards/command-retries-2/translations/b.tla  | 58 ++++++++++---------
 specs/packages/command-retries.md            |  3 +-
 6 files changed, 101 insertions(+), 73 deletions(-)
```

At `898c11a3d3` the same command prints nothing. The differences begin at `4bf9c6d732`.

- **Rule item.** `command-retries-1` is byte-identical: 486 bytes from its heading to `## Verification`, the same sha256 `b2a612f5…7f0ef3` on both sides. The spec diff touches two case bullets of `command-retries-2` only.
- **Cases** (item `command-retries-2` and `guard.yaml`). The permitted case “rolled back save” is restated. Its step “leaving neither a business write nor a successful receipt” cannot occur when the two commit apart. It now reads: the write commits, the receipt save fails and rolls back, and a fresh request is refused. Its steps leave `receipt` unstated. The forbidden case “replay after failed save” is new. The other six cases are unchanged. A case was therefore added, not only restated, and the detection is reported at that added case.
- **Approval.** `approval.json` is untouched and `spex approve` was not run. Every report from `4bf9c6d732` on says `Approval: not approved — changed: item command-retries-2`.
- **Translations.** Both changed, and were kept in agreement. A fresh `submit` now gives `wrote=TRUE` for every failure value, with `receipt` false only for failure 2. A new set holds the scopes with a committed write and no receipt, and the guarded scopes become the processed ones plus that set. This matches the rule's words “has committed a business write”, but it is a change to the rule operators. The retry arm in that set differs by stage: replay at `4bf9c6d732`, refused at `e78f563d80`, result saved without the handler at `dded37d76c`.
- **Proofs.** Removed at `4bf9c6d732`, where no proof that the model keeps the rule can exist. Present and accepted at `e78f563d80` and `dded37d76c`, with unfolded definitions and comments changed against `develop`.
- **Declaration** (`binding.yaml`). `values` and `events` are unchanged. `files` drops `CommandWrapperConstants.java` and gains `CommandResultPersistenceException.java`.
- **Kept faults.** `premature-purge` is unchanged. `result-save-in-retried-supplier` is new at the after stage. `free-success-key` is rewritten as a direct key rename, because `renamedIdempotencyKey` does not exist in this tree. `retry-skips-status` after the fix bundles the full reverse of the fix with its own change, because a lost acknowledgement no longer reaches the status check on a retry. `retry-without-attributes` is removed.
- **Driver.** `Attempt.java`, `binding.mjs`, `build.mjs` and `binding.yaml` are identical at `898c11a3d3`, `4bf9c6d732` and `e78f563d80`, so nothing in the driver was changed to obtain the violation. Against `develop` it uses the ten-argument constructor, merges without a version check (`CommandSource` has no version field at this revision) and fires failure 1 only on the commit of the transaction that saved the result. The after stage adds a pause at the backoff of the result-save retry.
- **`RetryHistoryTest`.** Its expectations were rewritten per stage.
- The branch prunes the other guards and their spec packages. `guards/command-retries-2/checked.json`, `jars.sha256` and `review.md` differ too.

## Limits of this replay

- **`develop`'s guard does not detect this.** Unchanged, it reports `Code differs from the model` at step 1, `not forbidden by the rule` (`898c11a3d3`). Its own case “rolled back save” permits the retry to run the handler after failure 2.
- **The detection rests on a revised formal rule.** The guarded scopes were widened in both translations. The rule item's words did not change. Its operators did.
- **The cases changed and are unapproved.** One permitted case is restated and one forbidden case is added. No person has reviewed either wording. Nothing here supports a claim of `Passes`.
- **The model that gives `Violated on the code` is bent.** At `e78f563d80` one arm in each translation states what the rule requires, not what the code does. A guard in ordinary use may not do that. The model that follows the code (`4bf9c6d732`) gives `Rule broken on the model`, with no code run and no proofs.
- **The translations are not independent.** One agent drafted both, and each file says so in its first line. Their agreement is weak evidence.
- **`retry` means different code in the two stages.** Before, it is the outer command retry. After, it is the new result-save retry. On the unfaulted fixed tree the outer retry is never offered and never exercised. Only kept faults reach it.
- **One injected failure only.** The fixture has `maxAttempts` 2 and its retry list holds only the injected `StorageFailure`. Exhaustion of the result-save retry is not driven. Nor is a retry list containing a supertype of `CommandResultPersistenceException`. On the verifier's reading of the code, the outer retry would then rerun the handler.
- **Before-stage kept-fault lines are not evidence** where they name “replay after failed save”. The tree breaches that case without any fault.
- **Two faults were rewritten.** `retry-skips-status` is a combination that depends on the reverse of the fix, and it changed although its `develop` patch still applied. `free-success-key` is a different patch from `develop`'s.
- **`RetryHistoryTest` does not exercise the defect.** Its caller keeps no request attributes. There the pre-fix retry reads no last exception and is refused, so the test passes before the fix. Only the driver's calls, whose request keeps attributes, reach the defect. The declaration does not say so.
- **Stale prose on the branch.** The tail of `review.md` at `dded37d76c` still describes `develop`: “Spring rolls back the business and result changes”, `processCommandAndSaveResult`, `throwIfCommitted`, `retry-without-attributes`. The package Intent still says “A rollback leaves the business effect absent”. The declaration comment “2 fail the result flush and roll back” no longer says what rolls back.
- **Fixture mix.** Spring Batch 5.2.2 jars sit on a Spring 7 classpath.
- **Check record.** The `Violated on the code` run prints `Check record: written`. That line records what was checked. It approves nothing.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-2304 e78f563d80
cd ../replay-2304
npx @sublang/spex@8.0.0-beta.2 verify --full command-retries-2
```

Repeat at `898c11a3d3` and `4bf9c6d732` for the other before results and at `dded37d76c` for the after stage.
