# FINERACT-1449 · the first due date lost after advance payments

| | |
| --- | --- |
| Rule | [S · loan due dates](../../../specs/packages/loan-dates.md), guard `loan-dates-2` |
| Defect | [FINERACT-1449](https://issues.apache.org/jira/browse/FINERACT-1449). After advance payments, a partial rebuild of the schedule dropped the explicit first due date and put the first installment a month after disbursement. |
| Upstream fix | [`6d4e731ff9`](https://github.com/apache/fineract/commit/6d4e731ff9) |
| Replay branch | [`guard-history/FINERACT-1449`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-1449), tip `78f53109be` |
| Outcome | **Detected** before the fix, at the sequence of the fix's own regression test. The `Result:` line does not change across the fix: it is `Violated on the code` before and after, at different sequences. What remains after the fix is another defect, repaired upstream under FINERACT-1748. The guard passes at no stage. Read the [limits](#limits-of-this-replay). |

## What the guard reported

Each stage is one commit on the replay branch with its full report beside it.

| Stage | Commit | Code under test | Result | Report |
| --- | --- | --- | --- | --- |
| Before | `481cc771fc` | parent of the fix, `9d212ba471` | `Violated on the code` | `docs/guard-replay/FINERACT-1449/before.txt` |
| After | `aac0d7e41d` | with `6d4e731ff9` merged (`e1c11842fd`) | `Violated on the code`, at another sequence | `…/after.txt` |
| After FINERACT-1748 | `78f53109be` | with upstream [`ba1d0ce66c`](https://github.com/apache/fineract/commit/ba1d0ce66c) picked (`cea331e5ce`) | `Rule proved, code validated`, **does not pass** | `…/after-FINERACT-1748.txt` |

The evidence for the fix is the printed sequence and the counts, not the result line. Steps that match the model rise from 0 of 18 to 12 of 18, and the before-stage sequence is among them.

### Before the fix

The loan is disbursed November 29 with an explicit first due date of January 3 and three monthly installments. One-unit advances arrive on December 2 and 3. A rebuild from December 4 should leave January 3, February 3 and March 3.

```text
Violated on the code — found at step 1 of the permitted case "two advances"
  1. rebuild advances=2 cutoff=0 change=0
     the model gives retained=2 originals={} first=2 second=3 third=5 applications=0
     the code gave   retained=2 originals={} first=1 second=0 third=0 applications=0
     forbidden by the rule
Case failed — case "two advances", step 1, field first: stated 2, observed 1
Case failed — case "two advances", step 1, field second: stated 3, observed 0
Case failed — case "two advances", step 1, field third: stated 5, observed 0
```

`first=1` is December 29 where the model gives January 3 (`2`). `second=0` and `third=0` are not missing installments. They are real dates outside the binding's value table, January 29 and February 28. The preview test of the same run names all three:

```text
the tests ended with status 1: Exception in thread "main" java.lang.AssertionError: Unexpected previews: Preview[periods=[2021-12-29, 2022-01-29, 2022-02-28], installments=[2021-12-29, 2022-01-29, 2022-02-28]], Preview[periods=[], installments=[]], Preview[periods=[], installments=[]]
```

That is the reported defect and the forbidden case “advance consumes first date”. The inputs are those of `testMultipleAdvancePaymentWithReschedule`, the regression test the fix adds. At this revision `generate` runs `isFirstRepayment = false;` on every partial update, so the date generator adds a month to the November 29 cursor. The fix changes exactly that line.

The counts of the report:

```text
On the code: 18 steps tested, each after a shortest sequence from a fresh start: 0 gave the model's effect, 18 an effect the rule forbids, 0 another effect, 0 not reached
  0 of 4 permitted cases went as their steps state
  29 records in 29 sequences: 0 matched, 29 gave an effect the rule forbids, 0 not the model's, 0 not judged; the rule applied at 29; they reached 0 of the model's 18 steps
```

The 18 forbidden steps are not all the 1449 defect:

- **Twelve steps, cutoff December 4 or January 3.** December 29 comes first. These are the 1449 defect and the one changed line fixes them.
- **Six steps, cutoff February 3.** The copied `generate` refuses the rebuild with the production `ScheduleDateException`, “Due date can't be before period start date: 2021-12-29”. This is where the rollback of the second FINERACT-1450 commit, `bc0b5c00bb`, meets the unfixed line. The binding reports a refusal as no schedule (`retained=0`, every date `0`), which is a [driver choice](#what-stayed-and-what-changed). The fix does not make these steps conform.

The one kept fault of this stage, `exclude-equality`, is reported at the same sequence, and the report says `Forbidden case "advance consumes first date": reproduced by kept fault exclude-equality`. Both lines show the tree's own breach. The unfaulted code fails that sequence identically, so they are not evidence about the fault.

### After the upstream fix

The before-stage sequence now gives the model's effect, as do all twelve steps with the cutoff on December 4 or January 3. The reverse of the fix's generator hunk, kept as the fault `consume-first`, restores the before-stage block exactly and reproduces “advance consumes first date”:

```text
Kept fault consume-first: caught at step 1 of the permitted case "two advances"
  1. rebuild advances=2 cutoff=0 change=0
     the model gives retained=2 originals={} first=2 second=3 third=5 applications=0
     the code gave   retained=2 originals={} first=1 second=0 third=0 applications=0
     forbidden by the rule
```

The result is still `Violated on the code`. The guard stops at another sequence:

```text
Violated on the code — found at step 1 of the permitted case "one installment moves"
  1. rebuild advances=1 cutoff=2 change=1
     the model gives retained=2 originals={1} first=2 second=4 third=5 applications=1
     the code gave   retained=2 originals={1} first=2 second=2 third=4 applications=1
     forbidden by the rule
Case failed — case "one installment moves", step 1, field second: stated 4, observed 2
Case failed — case "one installment moves", step 1, field third: stated 5, observed 4
```

```text
On the code: 18 steps tested, each after a shortest sequence from a fresh start: 12 gave the model's effect, 6 an effect the rule forbids, 0 another effect, 0 not reached
  3 of 4 permitted cases went as their steps state
  29 records in 29 sequences: 18 matched, 11 gave an effect the rule forbids, 0 not the model's, 0 not judged; the rule applied at 29; they reached 12 of the model's 18 steps
```

The six steps with the cutoff on February 3 changed from a refusal to a duplicate. The retained January 3 row is followed by a regenerated January 3, then February 3 or 4, and March is missing. The rollback added by `bc0b5c00bb` puts the cursor back to November 29 behind the retained January row, and with the fix `generate` then correctly returns January 3 again. This is not what `6d4e731ff9` changes. On the FINERACT-1450 replay branch these six steps matched the model before `bc0b5c00bb` and broke once it was in.

`exclude-equality` is reported caught only at this same sequence, which the unfaulted code also fails. “equality skips first date”, “move lost” and “move leaks” are reproduced by no kept fault.

### After FINERACT-1748

`git log -S'hasDueDateVariation' develop` on the generator gives one commit, upstream `ba1d0ce66c`, “FINERACT-1748: Loan prepayment issue after advance payment” (September 2022). It adds `hasDueDateVariation &&` to the rollback condition, so the cursor is put back only where a due-date variation is pending.

```text
On the code: 18 steps tested, each after a shortest sequence from a fresh start: each gave the model's effect
  the 4 permitted cases went as their steps state
  29 records in 29 sequences: 29 matched, 0 not judged; the rule applied at 29; they reached 18 of the model's 18 steps
Result: Rule proved, code validated
```

Both kept faults are now caught where the unfaulted code passes. `consume-first` is caught at `advances=2 cutoff=0` and reproduces “advance consumes first date”. `exclude-equality` is caught at `advances=2 cutoff=1` with `first=3 second=5 third=0` and reproduces “equality skips first date”.

The guard still does not pass:

```text
Does not pass — forbidden case "move lost" reproduced by no kept fault; forbidden case "move leaks" reproduced by no kept fault
```

The faults that reproduce those cases on `develop` (`lose-move`, `propagate-once`) patch `develop`'s text and do not apply here. They were not rewritten for this tree.

This stage is optional evidence. The cherry-pick was not clean, see the [limits](#limits-of-this-replay).

## Which defect each stage shows

The guard's rule was chosen against FINERACT-1316, 1449 and 1450.

- **Before:** FINERACT-1449 at the twelve steps with the cutoff on December 4 or January 3. The six February 3 steps are refused where `bc0b5c00bb`'s rollback meets the unfixed line. The 1450 defect is not visible, since both its commits are already in this tree.
- **After the fix:** 1449 is gone. What remains is a regression from the FINERACT-1450 follow-up `bc0b5c00bb`, a duplicate January 3. It is not the 1450 defect itself (the equality skip).
- **After FINERACT-1748:** nothing on the unfaulted code. 1449 and 1450 each show only through their kept fault.
- **FINERACT-1316 at no stage.** Its generator change predates every tree here, no fault reverses it, and its main defect lies in the transaction processor, outside the effect the binding observes.

## What stayed and what changed

The rule, its cases, both translations, their proofs and the approval record are byte-identical to `develop` at all three stage commits. This diff was rerun for this report and is empty at `481cc771fc`, `aac0d7e41d` and `78f53109be`:

```sh
git diff develop guard-history/FINERACT-1449 -- specs/packages/loan-dates.md \
  guards/loan-dates-2/{approval.json,guard.yaml,translations,proofs}
```

`binding.mjs` and `guard-tests/spex` are also identical to `develop`. `binding.yaml` differs only in six `files` and `code` paths; its `values` and `events` are untouched. The branch prunes the other guards and their spec packages. `guards/loan-dates-2/checked.json` differs. `spex approve` was not run, and every report says `Approval: approved`.

The binding follows the older tree and is the one carried to this generator for the FINERACT-1450 replay (branch tip `b2dc34ca27`, whose three production files are the same as at `481cc771fc`):

- The generator is `AbstractLoanScheduleGenerator` in `fineract-provider`, not yet `AbstractCumulativeLoanScheduleGenerator` in `fineract-loan`. `files` and `code` name the three files there. `Build.java` is unchanged from the 1450 branch.
- **A refused rebuild is read as no schedule.** This is the one new change. `Fixture.java.in` catches the fixture's `ScheduleDateException`, which only the copied `generate` throws, and returns `retained=0 originals={}` with every date `0`. `SchedulePreviewTest.java` records the same effect and an empty preview. Every other exception and assertion still fails the binding. The fixture and the preview test are identical at all three stages.
- Without that change Spex reports the same violation. The stored `after-follow-up.txt` of the 1450 branch prints the same `advances=2 cutoff=0` block with `Result: Violated on the code`, but also `a failing binding: rebuild threw` and `0 of 18 steps tested`. The catch changes the before-stage counts, not the verdict or the printed sequence. After the fix it is never reached.
- `review.md` describes the refusal reading and the rollback history.
- Kept faults. `exclude-equality` is the reverse of `eade76ab25`, kept from the 1450 branch, and applies at every stage. `consume-first` is added at the after stage: `develop`'s header over `git diff 6d4e731ff9 6d4e731ff9^` for the generator. A fault that restores a defect the tree still has cannot be evidence, so the before stage keeps only `exclude-equality`. The other five faults of `develop` do not apply to this text.

## Limits of this replay

- **The result line does not move.** It is `Violated on the code` before and after `6d4e731ff9`. Only the FINERACT-1748 pick gives `Rule proved, code validated`.
- **The guard passes at no stage.** At the last stage the only blockers are “move lost” and “move leaks”, reproduced by no kept fault.
- **Twelve steps, not eighteen.** Only the steps with the cutoff on December 4 or January 3 are the 1449 defect and are fixed by the one line. The fix turns the six February 3 refusals into a duplicate January 3, not into the model's effect.
- **The refusal encoding is a driver choice.** A refused rebuild could as well be read as an unchanged loan. Either reading differs from the model. The encoding affects only the six February 3 steps, the “one installment moves” lines and two of the three preview records of the before stage.
- **The before stage already holds both FINERACT-1450 commits.** No run isolates their effect on the printed sequence.
- **Before-stage kept-fault lines are not evidence.** `exclude-equality` is “caught” there, and credited with “advance consumes first date”, at a sequence the unfaulted code fails identically. The same holds for its catch at the after stage. The `481cc771fc` commit message does not say this.
- **`before.txt` names a commit that does not exist.** Its revision line reads `revision f2f8986f74 with changes, copied files sha256 f3ae168f9fbe`, from before an amend. An independent verifier reran `spex verify` on a clean checkout of `481cc771fc` and got the same report and the same digest `f3ae168f9fbe`.
- **`after.txt` says `revision e1c11842fd` with no “with changes”.** The run included the then-uncommitted `consume-first.patch`.
- **The FINERACT-1748 stage is optional evidence.** The cherry-pick conflicted in `LoanProductTestBuilder.java`, a test helper, and was resolved by hand. The production hunk is the upstream one. The integration tests were not compiled or run. That `ba1d0ce66c` repairs the duplicate January 3 is inferred from the guard's inputs; upstream titles it a prepayment issue.
- **The driver is a fixture, not the running system.** It copies selected generator methods and stands in for everything else. The claims are about the copied `generate` and `rescheduleNextInstallments` text of each revision.
- **Each stage was run once.** `before.txt` came from `verify --full`. The two later reports take the model check and the proofs from the check record.
- **Commit trailers** on the three stage commits read `Claude Fable 5.2`.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-1449 481cc771fc
cd ../replay-1449
npx @sublang/spex@8.0.0-beta.2 verify --full loan-dates-2
```

Repeat at `aac0d7e41d` and `78f53109be` for the later stages. The stored reports of those two came from runs without `--full`. With `--full` the model check and the proofs run again.
