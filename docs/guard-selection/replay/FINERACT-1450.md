# FINERACT-1450 · the installment due on the cutoff skipped

| | |
| --- | --- |
| Rule | [S · loan due dates](../../../specs/packages/loan-dates.md), guard `loan-dates-2` |
| Defect | [FINERACT-1450](https://issues.apache.org/jira/browse/FINERACT-1450). A partial rebuild of the schedule from a date equal to an installment's due date skipped that installment. With the cutoff on January 3 the first installment became February 3. |
| Upstream fix | [`eade76ab25`](https://github.com/apache/fineract/commit/eade76ab25), with a follow-up [`bc0b5c00bb`](https://github.com/apache/fineract/commit/bc0b5c00bb) |
| Replay branch | [`guard-history/FINERACT-1450`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-1450), tip `b2dc34ca27` |
| Outcome | **Not shown by the result.** The `Result:` line, the printed sequence and every count are the same before and after the fix. The printed sequence is the FINERACT-1449 defect at every stage. The 1450 symptom is visible only in `Case failed` lines (case “first due today”, field `first`: stated 2, observed 3 before; that value is gone after) and in the text of a failing preview test. The guard passes at no stage. Read the [limits](#limits-of-this-replay). |

This guard's printed violation is the defect that the FINERACT-1449 fix removes. [FINERACT-1449.md](FINERACT-1449.md) is the replay where the printed sequence changes across a fix.

## What the guard reported

Each stage is one commit on the replay branch with its full report beside it.

| Stage | Commit | Code under test | Result | Report |
| --- | --- | --- | --- | --- |
| Before | `42e034eb6d` | parent of the fix, `5dbde0f2ed` | `Violated on the code` | `docs/guard-replay/FINERACT-1450/before.txt` |
| After | `6a960011b5` | with `eade76ab25` merged (`0d8fef5c03`) | `Violated on the code`, at the same sequence | `…/after.txt` |
| After the follow-up | `b2dc34ca27` | with `bc0b5c00bb` merged (`9014500369`) | `Violated on the code`, with a failing binding | `…/after-follow-up.txt` |

### Before the fix

The loan is disbursed November 29 with an explicit first due date of January 3 and three monthly installments. One-unit advances arrive on December 2 and 3. The values of `first`, `second` and `third` are: 1 December 29, 2 January 3, 3 February 3, 4 February 4, 5 March 3, 6 March 4, 0 any other date or none.

```text
Violated on the code — found at step 1 of the permitted case "two advances"
  1. rebuild advances=2 cutoff=0 change=0
     the model gives retained=2 originals={} first=2 second=3 third=5 applications=0
     the code gave   retained=2 originals={} first=1 second=0 third=0 applications=0
     forbidden by the rule
Case failed — case "two advances", step 1, field first: stated 2, observed 1
Case failed — case "two advances", step 1, field second: stated 3, observed 0
Case failed — case "two advances", step 1, field third: stated 5, observed 0
Case failed — case "first due today", step 1, field first: stated 2, observed 3
Case failed — case "first due today", step 1, field second: stated 3, observed 5
Case failed — case "first due today", step 1, field third: stated 5, observed 0
Case failed — case "change continues", step 1, field first: stated 2, observed 4
Case failed — case "change continues", step 1, field second: stated 4, observed 6
Case failed — case "change continues", step 1, field third: stated 6, observed 0
```

The printed sequence has the cutoff on December 4 (`cutoff=0`) and `first=1`, December 29. That is the FINERACT-1449 defect. The line `eade76ab25` changes cannot matter on this input: a generated January 3 is after a December 4 cutoff and is already rolled back.

The 1450 symptom is in the six lines below it. “first due today” and “change continues” both rebuild from January 3 (`cutoff=1`) with two advances.

- “first due today”: `first` stated 2, observed 3. The first installment is February 3 where the case states January 3. Then March 3, then a date outside the table.
- “change continues”: `first` stated 2, observed 4. The first installment is February 4. January is skipped here too.

The preview test of the same run fails, and its first preview is the “first due today” input:

```text
the tests ended with status 1: Exception in thread "main" java.lang.AssertionError: Unexpected previews: Preview[periods=[2022-02-03, 2022-03-03, 2022-04-03], installments=[2022-02-03, 2022-03-03, 2022-04-03]], Preview[periods=[2022-01-03, 2022-02-04, 2022-03-03], installments=[2022-01-03, 2022-02-04, 2022-03-03]], Preview[periods=[2022-01-03, 2022-02-04, 2022-03-04], installments=[2022-01-03, 2022-02-04, 2022-03-04]]
```

The counts:

```text
On the code: 18 steps tested, each after a shortest sequence from a fresh start: 6 gave the model's effect, 12 an effect the rule forbids, 0 another effect, 0 not reached
  1 of 4 permitted cases went as their steps state
  the project's tests ran with the probes on: 3 sequences of records, each whole
  29 records in 29 sequences: 11 matched, 18 gave an effect the rule forbids, 0 not the model's, 0 not judged; the rule applied at 29; they reached 6 of the model's 18 steps
```

The report does not say which 12 steps are forbidden or why. The forbidden case that names this defect is not credited:

```text
Forbidden case "equality skips first date": reproduced by no kept fault
```

This stage keeps no fault.

### After the upstream fix

The result, the printed sequence and the four count lines are identical to the before stage. Only the `Case failed` lines for the two January 3 cases and the first preview differ:

```text
Case failed — case "first due today", step 1, field first: stated 2, observed 0
Case failed — case "first due today", step 1, field second: stated 3, observed 0
Case failed — case "first due today", step 1, field third: stated 5, observed 0
Case failed — case "change continues", step 1, field first: stated 2, observed 0
Case failed — case "change continues", step 1, field second: stated 4, observed 0
Case failed — case "change continues", step 1, field third: stated 6, observed 0
Case failed — case "change continues", step 1, field applications: stated 1, observed 0
```

```text
the tests ended with status 1: Exception in thread "main" java.lang.AssertionError: Unexpected previews: Preview[periods=[2022-01-29, 2022-02-28, 2022-03-28], installments=[2022-01-29, 2022-02-28, 2022-03-28]], Preview[periods=[2022-01-03, 2022-02-04, 2022-03-03], installments=[2022-01-03, 2022-02-04, 2022-03-03]], Preview[periods=[2022-01-03, 2022-02-04, 2022-03-04], installments=[2022-01-03, 2022-02-04, 2022-03-04]]
```

February 3 as the first date is gone. Both cases still fail: the dates are now January 29, February 28 and March 28, all outside the table. The replay agent and the verifier both read this as the FINERACT-1449 defect reaching the January 3 cutoff once the cursor is rolled back. That reading comes from the code, not from the report.

The reverse of the fix is kept as the fault `exclude-equality`. Its lines are not evidence:

```text
Kept fault exclude-equality: caught at step 1 of the permitted case "two advances"
  1. rebuild advances=2 cutoff=0 change=0
     the model gives retained=2 originals={} first=2 second=3 third=5 applications=0
     the code gave   retained=2 originals={} first=1 second=0 third=0 applications=0
     forbidden by the rule
Forbidden case "advance consumes first date": reproduced by kept fault exclude-equality
  exclude-equality: the module, the forbidden case "advance consumes first date"
Forbidden case "equality skips first date": reproduced by kept fault exclude-equality
  exclude-equality: the module, the forbidden case "equality skips first date"
```

The fault is “caught” at the sequence the unfaulted code fails identically. “advance consumes first date” is that same breach of the tree, so the fault did not earn it. “equality skips first date” reproduced by the fault is the one line of this stage that points at 1450. No stored report shows what the unfaulted code gives on that case's input (`advances=1 cutoff=1`) at either stage.

### After the follow-up

```text
On the code: 0 of 18 steps tested
  0 of 4 permitted cases went as their steps state
  2 records in 2 sequences: 0 matched, 2 gave an effect the rule forbids, 0 not the model's, 0 not judged; the rule applied at 2; they reached 0 of the model's 18 steps
```

```text
Result: Violated on the code
  a failing binding: rebuild threw: Command failed: java -cp schedule-build Fixture 1 2 1
```

The printed sequence is again `advances=2 cutoff=0` with `first=1`. “first due today” now observes `first=1`, December 29. The driver stopped at the input `advances=1 cutoff=2 change=1`. The report does not print the cause. The replay agent reran that input by hand and found the production `ScheduleDateException`, “Due date can't be before period start date”, at all six inputs with the cutoff on February 3. That hand run is not stored. No forbidden case is reproduced by a kept fault at this stage.

## What is visible and what is not

| | Before | After |
| --- | --- | --- |
| `Result:` | `Violated on the code` | the same |
| Printed sequence | `advances=2 cutoff=0`, `first=1` | the same |
| Steps | 6 match, 12 forbidden | the same |
| Permitted cases | 1 of 4 | the same |
| Records | 11 matched, 18 forbidden | the same |
| “first due today”, field `first` | stated 2, observed 3 | stated 2, observed 0 |
| “change continues”, field `first` | stated 2, observed 4 | stated 2, observed 0 |
| First preview | February 3, March 3, April 3 | January 29, February 28, March 28 |
| “equality skips first date” | reproduced by no kept fault (none kept) | reproduced by `exclude-equality` |

Visible: before the fix a rebuild from January 3 starts in February; after it, it does not.

Not visible:

- A printed sequence for the 1450 defect, at any stage.
- Any difference in the result or the counts across the fix.
- A January 3 step that matches the model after the fix. The two cases fail at both stages.
- The forbidden case “equality skips first date” on the unfaulted before-stage code. The agent's direct driver run `1 1 0 → first:3` is not stored.

The reason is that Spex prints only the first violation. Twelve steps are forbidden before the fix and one sequence is printed, the one FINERACT-1449 owns. A Spex improvement is in review as [sublang-ai/spex#482](https://github.com/sublang-ai/spex/pull/482); run on this before stage, that build reports "equality skips first date" as done by the code as it stands. See [../replay.md](../replay.md).

An adversarial verifier read the branch and refused this replay as a detection of FINERACT-1450, for the first two reasons above. It did confirm, by reading the code at `42e034eb6d`, that the February 3 symptom comes from the line the fix changes and that the fixture is the same file at both stages.

## What stayed and what changed

The rule, its cases, both translations, their proofs and the approval record are byte-identical to `develop` at all three stage commits. This diff was rerun for this report and is empty at `42e034eb6d`, `6a960011b5` and `b2dc34ca27`:

```sh
git diff develop guard-history/FINERACT-1450 -- specs/packages/loan-dates.md \
  guards/loan-dates-2/{approval.json,guard.yaml,translations,proofs}
```

`binding.mjs`, `SchedulePreviewTest.java` and `guard-tests/spex` are also identical to `develop`. `binding.yaml` differs only in six `files` and `code` paths; its `events` and their value ranges are untouched. `guards/loan-dates-2/checked.json` differs. Every report says `Approval: approved`.

The binding follows the older tree:

- The generator is `AbstractLoanScheduleGenerator` in `fineract-provider`, not yet `AbstractCumulativeLoanScheduleGenerator` in `fineract-loan`.
- `Build.java` uses this revision's arities, `createLoanScheduleModelPeriod/2` and `updateEarlyPaidAmountsToMap/9`. It also copies the generator's nested `LoanTermVariationParams` and `ScheduleCurrentPeriodParams` classes and the date generator's real working-day and holiday checks.
- `Fixture.java.in` keeps the snapshots, the driver logic and the reading of the result. Its stand-ins follow the old names and signatures. It is the same file at the before and after stages.
- At the follow-up stage the fixture gains three stand-ins the generator now calls, and `ScheduleDateException` becomes the generator's own exception where it was an outside-the-fixture failure. The step fails either way.
- `review.md` names this revision's callers.
- Kept faults. All seven faults of `develop` patch `develop`'s text and none applies here. The before stage keeps none. `exclude-equality` is added at the after stage: `develop`'s header over `git diff eade76ab25 eade76ab25^` for the generator. No fault was added for `bc0b5c00bb`.

## Limits of this replay

- **The result does not distinguish before from after.** See [what is visible](#what-is-visible-and-what-is-not).
- **The guard passes at no stage.** FINERACT-1449 is unfixed in every tree here, and “move lost” and “move leaks” are reproduced by no kept fault.
- **The evidence for 1450 is indirect.** It is field values in `Case failed` lines and the assertion text of a failing test. Which code line causes them is read from the source, not from a report.
- **Kept-fault lines are not evidence** at the after and follow-up stages, except the one credit for “equality skips first date”. The catch is at a sequence the unfaulted code fails identically.
- **The follow-up stage tests nothing.** One failing step left `0 of 18 steps tested` and two records. The report omits the child's error output.
- **Value `0` hides dates.** After the fix the January 3 cases observe `0` in every date field. Only the preview text names the dates.
- **`after.txt` says `revision 0d8fef5c03` with no “with changes”.** The run included the then-uncommitted `exclude-equality.patch`.
- **`checked.json` was written at a violated stage.** `before.txt` says `Check record: written`. The two later reports take the model check and the proofs from it. The model files did not change.
- **The driver is a fixture, not the running system.** It copies selected generator methods and stands in for everything else.
- **Each stage was run once.**
- **Commit trailers** on the three stage commits read `Claude Opus 5.5`.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-1450 42e034eb6d
cd ../replay-1450
npx @sublang/spex@8.0.0-beta.2 verify --full loan-dates-2
```

Repeat at `6a960011b5` and `b2dc34ca27` for the later stages. The stored reports of those two came from runs without `--full`.
