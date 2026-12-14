# FINERACT-3004 · one failing loan that took its chunk's healthy loans with it

| | |
| --- | --- |
| Rule | [C · daily close](../../../specs/packages/daily-close.md), guard `daily-close-2` |
| Defect | [FINERACT-3004](https://issues.apache.org/jira/browse/FINERACT-3004), Major. A single loan failure rolled back healthy close work and stranded locks. |
| Upstream fix | [`da0714fe5e`](https://github.com/apache/fineract/commit/da0714fe5e), with follow-ups [`241492c20a`](https://github.com/apache/fineract/commit/241492c20a) and [`023da8e1ea`](https://github.com/apache/fineract/commit/023da8e1ea) |
| Replay branch | [`guard-history/FINERACT-2995`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2995), the later stages of the [FINERACT-2995 replay](FINERACT-2995.md) |
| Outcome | **Detected** before the fix, with the item listener stubbed. The guard passes with `da0714fe5e` alone merged. |

## What the guard reported

Each stage is one commit on the replay branch with its full report beside it.

| Stage | Commit | Code under test | Result | Report |
| --- | --- | --- | --- | --- |
| Before | `44cd109a41` | `85a3b134df` merged, an ancestor of the fix | `Violated on the code` | `docs/guard-replay/FINERACT-2995/after-transactional.txt` |
| After | `7e9d500774` | with `da0714fe5e` merged | `Rule proved, code validated`, **Passes** | `…/after-3004.txt` |

The Before stage is not the parent of the fix: `da0714fe5e` lies 359 commits after `85a3b134df`. It is the After stage of the 2995 replay, the nearest revision the branch already drove.

### Before the fix

Two partitions run one scheduled close. Loan 2 always fails in its business step and one skip is available. Both partitions report completion.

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

`completed` agrees and the other three fields differ. Loans 1 and 3 share a chunk with loan 2. The business steps ran in the item processor inside the chunk transaction, and loan 2's failure marked that transaction rollback-only. Spring Batch 6 skipped loan 2 inside the same transaction, counted the chunk as written and never replayed it. Loans 1 and 3 ended with no work, the old last-closed date and their locks. That is the mechanism `da0714fe5e` describes.

Of the model's 16 steps, 12 matched and 4 gave a forbidden effect: the four with `fails=true skip=true`. 2 of the 3 permitted cases went as stated. Of the run's 26 records, 18 matched and 8 gave a forbidden effect.

The guard's own test ended with status 1. Only the fault `shared-reader` is kept at this stage, so “work omitted”, “stale progress” and “stranded lock” are reproduced by no kept fault.

### After the upstream fix

The business steps run in the writer. A failed write rolls the chunk back and Batch writes each loan again in a transaction of its own. All 16 steps match the model, the 3 permitted cases go as stated and all 26 records match, 1 of them beyond the declared values. Both scenarios of the guard's test pass.

All seven `develop` faults are kept and caught. `skip-scan`, which makes the writer treat the single-loan replay as already handled, is caught at the step of the report above and reproduces the forbidden case “lost neighbor”. Each of the 5 forbidden cases is reproduced by a kept fault.

The follow-ups `241492c20a` and `023da8e1ea` are not merged. The guard does not need them to pass.

## Limits of this replay

- **The item listener is a no-op stand-in.** `da0714fe5e` says the real listener's error write threw `UnexpectedRollbackException` on the chunk's connection and failed the step. Production at the Before revision may therefore have reported the worker FAILED, where the harness reports `completed=true`. The rule judges only completed closes, so with the real listener Spex might report `Code differs from the model` in place of `Violated on the code`. No listener variant was run. The replay shows the lost neighbors. It may overstate that the close reported success.
- **The listener half of the fix is not exercised.** The fix also makes the listener save errors without throwing. Neither stage observes that.
- **The business step is a stand-in.** It inserts one dated row per configured step in a REQUIRED transaction, standing in for `@Transactional` on `COBBusinessStepServiceImpl.run`. Without that boundary the harness committed loan 2's chunk and this breach did not show. See the [2995 limits](FINERACT-2995.md#limits-of-this-replay).
- **Small fixture.** Four loans in two partitions (1–3 and 4), chunk size 3, with stand-ins for the repository, locking and id lookup and a local `StepBuilder` in place of remote partitioning. The configuration class, reader, reader helper, processor or writer classes, retry factory and Spring Batch 6.0.5 are real.
- **Not what the follow-ups fixed.** Failed reads and the timing of the lock error, the subjects of `241492c20a` and `023da8e1ea`, are outside this driver.
- **No reverse of the fix as a fault.** The reverse of `da0714fe5e` would restore processor files outside the binding's `code`. `skip-scan` reproduces the same forbidden case by another change.
- **Report details.** `after-3004.txt` names the merge revision “with changes”, because the run was made on the stage's tree before it was committed. No `checked.json` is committed, so every run is a full run.

## What stayed and what changed

The rule, its cases, all three translations, their proofs and the approval record are byte-identical to `develop`:

```sh
git diff develop guard-history/FINERACT-2995 -- specs/packages/daily-close.md \
  guards/daily-close-2/{approval.json,guard.yaml,translations,proofs}
```

Only the `daily-close` binding changes between the two stages:

- `files` and `code` take `AbstractCOBItemWriter` in place of `AbstractItemProcessor` and the two working-capital processor classes. `RemainingDataFilter` does not exist yet. The pinned libraries drop `spring-data-commons`.
- The driver is `develop`'s with what this revision still needs. The reader loads each loan in the chunk transaction and the writer loads it again and calls `saveAll`, so the repository stand-in returns the same instance for a second load in one transaction and takes `saveAll` as a no-op on managed loans. The reader's two exception types stay.
- `changed-day` and `yesterday` apply as on `develop`. `last-step-only`, `omit-release`, `omit-work`, `skip-scan` and `shared-reader` are re-anchored on this revision's text with the same change.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-3004 44cd109a41
cd ../replay-3004
npx @sublang/spex@8.0.0-beta.2 verify --full daily-close-2
```

Repeat at `7e9d500774` for the later stage.
