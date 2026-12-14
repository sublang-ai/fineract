# FINERACT-2995 · a completed close that left assigned loans unprocessed

| | |
| --- | --- |
| Rule | [C · daily close](../../../specs/packages/daily-close.md), guard `daily-close-2` |
| Defect | [FINERACT-2995](https://issues.apache.org/jira/browse/FINERACT-2995), Critical. One partition overwrote another's worker state. A completed working-capital close left assigned loans unprocessed and locked. |
| Upstream fix | [`85a3b134df`](https://github.com/apache/fineract/commit/85a3b134df) |
| Replay branch | [`guard-history/FINERACT-2995`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2995) |
| Outcome | **Detected** before the fix, for partitions that overlap in one worker JVM. After it the reported sequence matches the model and the guard reports a second defect, [FINERACT-3004](FINERACT-3004.md), still open at that revision. It passes once that fix is merged. |

## What the guard reported

Each stage is one commit on the replay branch with its full report beside it.

| Stage | Commit | Code under test | Result | Report |
| --- | --- | --- | --- | --- |
| Before | `5dd94cf00e` | parent of the fix | `Violated on the code` | `docs/guard-replay/FINERACT-2995/before.txt` |
| After | `44cd109a41` | with `85a3b134df` merged | `Violated on the code`, at another case | `…/after-transactional.txt` |
| After 3004 | `7e9d500774` | with `da0714fe5e` merged | `Rule proved, code validated`, **Passes** | `…/after-3004.txt` |

The After stage first ran at `2d6fe8e937` with a stand-in business step that had no transaction, and reported `Inconclusive` (`…/after.txt`). An independent check found that result rested on the stand-in, see [limits](#limits-of-this-replay). `44cd109a41` corrects the stand-in and supersedes that run and the reason its commit message gives. `…/before-transactional.txt` is the Before stage with the corrected stand-in. It equals `before.txt` except for the revision line.

### Before the fix

Two partitions of one scheduled close run at the same time. Nothing fails. Both report completion.

```text
Violated on the code — found at step 1 of the permitted case "both queues drained"
  1. closeDay day=2026-10-06 fails=false skip=true reverse=false
     the model gives completed=true worked=true advanced=true unlocked=true
     the code gave   completed=true worked=false advanced=false unlocked=false
     forbidden by the rule
Case failed — case "both queues drained", step 1, field worked: stated true, observed false
Case failed — case "both queues drained", step 1, field advanced: stated true, observed false
Case failed — case "both queues drained", step 1, field unlocked: stated true, observed false
Case failed — case "recovery around a failure", step 1, field worked: stated true, observed false
Case failed — case "recovery around a failure", step 1, field advanced: stated true, observed false
Case failed — case "recovery around a failure", step 1, field unlocked: stated true, observed false
Case failed — case "recovery exhausted", step 1, field completed: stated false, observed true
```

`completed` agrees and the other three fields differ. The close reported success while an assigned healthy loan had no work committed, kept its old last-closed date and stayed locked. At this revision the step is a singleton that builds one reader inline, so the second partition's `beforeStep` replaces the queue the first partition was still reading. That is the reported defect: the job status alone cannot see it, and the per-loan work, progress and lock can.

Of the model's 16 steps, 2 matched and 14 gave a forbidden effect. None of the 3 permitted cases went as stated. Of the run's 26 records, 2 matched and 24 gave a forbidden effect. All of these are the same defect: one partition's loans are never read. In “recovery exhausted” that partition holds loan 2, so loan 2 cannot fail, which is why the case observed `completed=true`. The fix does not clear all 14: 4 steps stay forbidden after it for a second reason, below.

The guard's own test also ended with status 1 at this stage. No fault is kept here, so all 5 forbidden cases are reproduced by no kept fault.

### After the upstream fix

With the reader, processor and writer scoped to their step, “both queues drained” goes as stated. The reverse of `85a3b134df`, kept as the fault `shared-reader`, is caught at the same step as the report above and reproduces the forbidden cases “lost partition” and “lost neighbor”.

The guard still does not pass. It stops at the next case:

```text
Violated on the code — found at step 1 of the permitted case "recovery around a failure"
  1. closeDay day=2026-10-07 fails=true skip=true reverse=false
     the model gives completed=true worked=true advanced=true unlocked=true
     the code gave   completed=true worked=false advanced=false unlocked=false
     forbidden by the rule
Case failed — case "recovery around a failure", step 1, field worked: stated true, observed false
Case failed — case "recovery around a failure", step 1, field advanced: stated true, observed false
Case failed — case "recovery around a failure", step 1, field unlocked: stated true, observed false
```

Loan 2 fails with a skip left. The step reports completion while loans 1 and 3 of its chunk have no work, keep the old date and stay locked. This is FINERACT-3004, fixed later by `da0714fe5e`; see [its replay](FINERACT-3004.md).

Of the 16 steps, 12 matched and 4 gave a forbidden effect. 2 of the 3 permitted cases went as stated. Of the 26 records, 18 matched and 8 gave a forbidden effect. Only the eight `fails=false` steps are evidence that 2995 is fixed.

The guard's test ended with status 1 again, and “work omitted”, “stale progress” and “stranded lock” are reproduced by no kept fault. The `develop` faults for them patch a writer structure this revision does not have yet.

### After FINERACT-3004

With `da0714fe5e` merged, all 16 steps and 26 records match and the 3 permitted cases go as stated. All seven `develop` faults are kept and caught, `shared-reader` at the step of the first report, and each of the 5 forbidden cases is reproduced.

## Limits of this replay

- **Overlap in one JVM.** The detection is for partitions that overlap in one worker JVM. The harness pauses one partition to force the worst overlap. A check with an unforced race showed the breach in 8 of 12 runs, and sequential execution showed none. That production can overlap is argued from the code, not run: two polling consumers on the default spring-events path. JMS and Kafka delivery are serial per JVM.
- **Small fixture.** Four loans in two partitions (1–3 and 4), chunk size 3. The repository, locking, id lookup and business step are stand-ins, and a local `StepBuilder` replaces remote partitioning. The real parts are the configuration class, reader, reader helper, processor and writer classes, retry factory and Spring Batch 6.0.5.
- **The business step's transaction.** The real `COBBusinessStepServiceImpl.run` is `@Transactional`. At `2d6fe8e937` the stand-in had no such boundary, so the failure steps matched the model only because of the stand-in. That commit's message says loan 2's first step “commits with the chunk at this revision”, which describes the stand-in, not Fineract. From `44cd109a41` the stand-in runs in a REQUIRED transaction.
- **The item listener is a no-op stand-in.** See [FINERACT-3004](FINERACT-3004.md#limits-of-this-replay) for what that leaves open at the After stage.
- **Kept faults.** Before the fix none is kept, after it only `shared-reader`. The last stage keeps all seven `develop` faults, five of them re-anchored on that revision's text with the same change.
- **Review note and comment.** `guards/bindings/daily-close/review.md` is `develop`'s text under a replay note that says what differs at each stage. The event comment in `binding.yaml` still points at `AbstractCOBItemWriter`, which does not exist before the last stage. It sits under `events:`, which a replay may not change.
- **No check record.** Each report says `Check record: written, commit guards/daily-close-2/checked.json`. The branch commits none, so every run is a full run.
- **One test line for two failures.** `before.txt` and `after-transactional.txt` print the same last line of the guard's test, `Worker exit codes for October and leap day were 1 and 1`. The child assertions behind it are not printed.

## What stayed and what changed

The rule, its cases, all three translations, their proofs and the approval record are byte-identical to `develop`:

```sh
git diff develop guard-history/FINERACT-2995 -- specs/packages/daily-close.md \
  guards/daily-close-2/{approval.json,guard.yaml,translations,proofs}
```

The branch drops the other spec packages and bindings. Only the `daily-close` binding follows the older tree:

- Before `da0714fe5e`, `AbstractCOBItemWriter` and `RemainingDataFilter` did not exist, so `files` and `code` drop them. They gain `AbstractItemProcessor` and the two working-capital processor classes, where the business steps ran.
- The writer was a `RepositoryItemWriter`. The pinned libraries add `spring-data-commons` 4.1.1, and the repository stand-in implements `CrudRepository` with `save` and `saveAll` in place of a tracked `flush`.
- The stand-ins also gain a `JobRepository` bean, the retry limit default of 5, the `businessSteps` key and the reader's two exception types. The violating step of the Before stage has no failure, so the retry limit is not reached there.
- The last stage returns to `develop`'s binding, less `RemainingDataFilter`. The follow-ups `241492c20a` and `023da8e1ea` are not merged, so the reader still loads each loan and the writer still calls `saveAll`; the repository stand-in covers both.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-2995 5dd94cf00e
cd ../replay-2995
npx @sublang/spex@8.0.0-beta.2 verify --full daily-close-2
```

Repeat at `44cd109a41` and `7e9d500774` for the later stages.
