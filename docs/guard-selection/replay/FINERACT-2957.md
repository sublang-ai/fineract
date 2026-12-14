# FINERACT-2957 · the month paid again after a manual posting

| | |
| --- | --- |
| Rule | [I · monthly savings interest](../../../specs/packages/interest.md), guard `interest-4` |
| Defect | [FINERACT-2957](https://issues.apache.org/jira/browse/FINERACT-2957), Critical. The batch reader discarded manual markers. The job then paid again the days a manual posting had already covered. |
| Upstream fix | [`f2607a37f9`](https://github.com/apache/fineract/commit/f2607a37f9) |
| Replay branch | [`guard-history/FINERACT-2957`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2957) |
| Outcome | **Detected** before the fix, once the binding reloads the account the way the batch reader does. The binding on `develop` does not reach the reader; unextended it reports another violation at that revision, the second half of the fix. The guard passes after the fix. Read the [limits](#limits-of-this-replay). |

## What the guard reported

Each stage is one commit on the replay branch with its full report beside it.

| Stage | Commit | Code under test | Result | Report |
| --- | --- | --- | --- | --- |
| Before | `fe51afd423` | parent of the fix, `d63beed7cc` | `Violated on the code` | `docs/guard-replay/FINERACT-2957/before.txt` |
| After | `58156f0d22` | with `f2607a37f9` merged | `Rule proved, code validated`, **Passes** | `…/after.txt` |

There is no repair stage. The upstream fix is enough for this guard. The branch tip `26c8e72dbd` adds one more report, `…/before-unextended.txt`, described [below](#the-binding-without-the-reader-mirror).

### Before the fix

The fixture earns 1 unit a day. A manual posting as of March 25 pays March 1 to 24. The month-end job should then pay only March 25 to 31.

```text
Violated on the code — found at step 2 of the permitted case "manual then job"
  1. manual -> creditDays1to24=1 creditDays25to31=0 creditDays1to31=0 debitDays1to31=0 other=0 balance=24 amountChanged=false
  2. monthly
     the model gives creditDays1to24=1 creditDays25to31=1 creditDays1to31=0 debitDays1to31=0 other=0 balance=31 amountChanged=false
     the code gave   creditDays1to24=1 creditDays25to31=0 creditDays1to31=1 debitDays1to31=0 other=0 balance=55 amountChanged=false
     forbidden by the rule
Case failed — case "manual then job", step 2, field creditDays25to31: stated 1, observed 0
Case failed — case "manual then job", step 2, field creditDays1to31: stated 0, observed 1
Case failed — case "manual then job", step 2, field balance: stated 31, observed 55
```

Three fields differ. The job left no posting for March 25 to 31 and one for the whole month, beside the live manual posting for March 1 to 24. The balance is 55 where 31 days earn 31: the first 24 days are paid twice. That is the reported defect. The reloaded manual posting had lost its marker, so the job saw no cutoff and cut the month as one period. It is the forbidden case “overlap”.

This is one half of the fix. The fix also moves period-end manual dates to the next day in the posting service. With the marker lost there is no date to move, so this report does not show that half.

Of the model's 31 steps, 29 matched, 1 gave a forbidden effect and 1 was not reached. Of 82 records in 43 sequences, 76 matched, 4 gave a forbidden effect and 2 were not judged. 3 of the 4 permitted cases went as stated. The step not reached and the failed case follow from the violation.

The seven kept faults of this stage are all reported at this same step, and “overlap” is “reproduced by” all seven. These lines show the tree's own breach. They are not evidence about the faults. Only the kept-fault lines of the after stage are.

### The binding without the reader mirror

An independent verifier ran `develop`'s binding at `d63beed7cc`, with no reader mirror, retargeted to `SavingsHelper` and without `forget-cutoff`. It also reports `Violated on the code`, at the same step:

```text
Violated on the code — found at step 2 of the permitted case "manual then job"
  1. manual -> creditDays1to24=1 creditDays25to31=0 creditDays1to31=0 debitDays1to31=0 other=0 balance=24 amountChanged=false
  2. monthly
     the model gives creditDays1to24=1 creditDays25to31=1 creditDays1to31=0 debitDays1to31=0 other=0 balance=31 amountChanged=false
     the code gave   creditDays1to24=1 creditDays25to31=0 creditDays1to31=0 debitDays1to31=0 other=2 balance=55 amountChanged=false
     forbidden by the rule
Case failed — case "manual then job", step 2, field creditDays25to31: stated 1, observed 0
Case failed — case "manual then job", step 2, field balance: stated 31, observed 55
```

The balance is again 55, but this is not the reported defect and not “overlap”. The rows stay in memory with their markers. The job sees the manual posting, cuts at March 24 for want of the shift and leaves two misdated rows (`other=2`). So a violation needed no extension. The mirror is what exposes the reader half, the defect in the issue's title.

### After the upstream fix

The reloaded manual posting keeps its marker and the job pays only March 25 to 31. All 31 steps and 82 records match and the 4 permitted cases go as stated. The model check and the proofs are taken from the check record.

All nine kept faults are caught. The reader half of the reverse of `f2607a37f9` (the data class and the reader), kept as the fault `reader-drops-manual`, gives the same violation as the before stage:

```text
Kept fault reader-drops-manual: caught at step 2 of the permitted case "manual then job"
  1. manual -> creditDays1to24=1 creditDays25to31=0 creditDays1to31=0 debitDays1to31=0 other=0 balance=24 amountChanged=false
  2. monthly
     the model gives creditDays1to24=1 creditDays25to31=1 creditDays1to31=0 debitDays1to31=0 other=0 balance=31 amountChanged=false
     the code gave   creditDays1to24=1 creditDays25to31=0 creditDays1to31=1 debitDays1to31=0 other=0 balance=55 amountChanged=false
     forbidden by the rule
```

“overlap” is reproduced by `forget-cutoff` and `reader-drops-manual`. Nothing blocks the pass.

The shift half is not a kept fault. Reversed alone it gives `other=2 balance=55` at this step, and a rerun leaves a third misdated row. The binding declares `other` as 0 to 2, so Spex does not count it as caught and the guard would not pass with it:

```text
Kept fault manual-cutoff-unshifted: not caught — the binding failed: monthly returned what is not its declared effect: other: expected 0..2, found 3
```

Keeping it would need a wider `other`, a change to the binding's declared values, which a replay may not make. The patch and that report are stored as `…/manual-cutoff-unshifted.patch` and `…/after-shift-fault.txt`. No passing report therefore isolates the shift.

## What stayed and what changed

The rule, its cases, the three translations, their proofs and the approval record are byte-identical to `develop`:

```sh
git diff develop guard-history/FINERACT-2957 -- specs/packages/interest.md \
  guards/interest-4/{approval.json,guard.yaml,translations,proofs}
```

The branch prunes the other guards and their spec packages. `guards/interest-4/checked.json` differs, as the code and the generated model text do.

The binding changed in two ways. One follows the older tree. The other is new evidence, without which the reader half of the defect is not seen:

- The period helpers were instance methods of `SavingsHelper`, not yet `SavingsInterestCalculationUtil`. `Build.java`, the fixture, `files` and `code` name that file.
- **A mirror of the batch reader.** On `develop` the review note says that losing a manual flag in the reader “would bypass this observation”. Here every job event (`monthly`, `net`, `split`) first reloads the account through `Driver.readAsJob`. Each stored row, reversed ones included, passes through the reader's factory `SavingsAccountTransactionData.create` (the overload with `cumulativeBalance`) and the `createData` overloads it delegates to, copied from the source. The manual argument is the expression `SavingAccountMapperForInterestPosting` itself passes, copied from its call and evaluated on a row holding only `tr.is_manual` under the query's alias. `Build.java` fails if the mapper has no single such call or alias.
- Limits of the mirror, from `guards/bindings/interest/review.md`: the copied factory ends in a constructor substitute that keeps type, date, amount, reversal and the manual marker. The SQL filter, paging, other columns, charges and the job writer's persistence of a posting's marker are assumed, not checked. No database runs.
- `SavingsAccountTransactionData.java` and `SavingsAccountReadPlatformServiceImpl.java` join `files` and `code`, so a kept fault may change them.
- The fault `forget-cutoff` cannot apply before the fix: its context includes the fix's lines and the tree already loses the cutoff. The before stage keeps seven faults. The after stage restores it and adds `reader-drops-manual`, nine in all.

## Limits of this replay

- **Two halves, one shown.** The fix restores the marker in the reader and shifts period-end manual dates. The before stage shows the reader half. The shift is masked there, the after stage needs it, and it could not be kept as a fault.
- **The extension was not needed for a violation.** `develop`'s binding already reports one at `d63beed7cc` (`other=2 balance=55`), from the missing shift. It must not be read as the reader defect.
- **Period-end dating only.** The driver always posts with `isSavingsInterestPostingAtCurrentPeriodEnd` set. Fineract's default is unset, and the upstream regression test runs both. Under the default the reader half is the whole defect, and the replay does not run it.
- **The mirror is a copy, not the reader.** Besides the assumptions listed above, the `assembleSavings` pivot pruning, the job writer's write-back of `is_manual` and the job's gate on a positive interest rate are not run. The stored marker comes from the DTO engine's in-memory row. The real manual posting is written by the entity path, which the binding does not drive.
- **Before-stage kept-fault lines are not evidence.** Every fault and every “reproduced by” line there reports the tree's own violation.
- **One half per fault only for the reader.** `reader-drops-manual` reverses two of the three files. Each of the three files reverted alone violates in the verifier's direct driver runs, but only the reader half is kept evidence on the branch.
- **Before-stage counts.** “1 not reached” and “3 of 4 permitted cases” follow from the violation.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-2957 fe51afd423
cd ../replay-2957
npx @sublang/spex@8.0.0-beta.2 verify --full interest-4
```

Repeat at `58156f0d22` for the later stage. The stored `after.txt` came from a run without `--full`, which is why it takes the model check and the proofs from the check record. With `--full` both run again.
