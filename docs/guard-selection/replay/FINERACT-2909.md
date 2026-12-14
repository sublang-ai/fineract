# FINERACT-2909 · job interest credited whole to savings control

| | |
| --- | --- |
| Rule | [G1 · journal routing](../../../specs/packages/savings-journal-routing.md), guard `savings-journal-routing-3` |
| Defect | [FINERACT-2909](https://issues.apache.org/jira/browse/FINERACT-2909), Major. The Post Interest job credited all interest paid to an overdrawn account to Savings Control. On accrual products the accounting processor also debited Interest on Savings instead of Interest Payable for a manual posting or a reversal, booking the expense a second time. |
| Upstream fix | [`d4493e4e43`](https://github.com/apache/fineract/commit/d4493e4e43) |
| Replay branches | [`guard-history/FINERACT-2909-job`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2909-job), the full line with a probe for the job's interest writer, and [`guard-history/FINERACT-2909`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2909), the first replay without it |
| Outcome | **Detected**, both halves, before the fix. The violation Spex prints is the accrual processor's half. The job's half, the one the fix is named for, is observed only with an added probe test and shows in the probe's records, the counts and one forbidden-case line, not in the printed violation. After the fix both are gone. The guard still does not pass: it reports [FINERACT-3347](FINERACT-3347.md) and [FINERACT-3393](https://issues.apache.org/jira/browse/FINERACT-3393), which this fix does not touch. |

## What the guard reported

Each stage is one commit with its full report beside it under `docs/guard-replay/FINERACT-2909/`.

| Stage | Commit | Code under test | Result | Report |
| --- | --- | --- | --- | --- |
| Before | `c72dfacefd` | parent of the fix | `Violated on the code` | `before.txt` |
| Before, job probe | `de806c59d8` | the same, with the probe commit `a9a8b6c165` | `Violated on the code`, same printed violation | `before-job-probe.txt`, `before-job-probe-records.jsonl` |
| After | `3d4f59afbf` | with `d4493e4e43` merged | `Violated on the code`, at another case | `after.txt` |
| After, job probe | `f0f3213d69` | the same, with the probe | `Violated on the code`, same printed violation as After | `after-job-probe.txt`, `after-job-probe-records.jsonl` |

`guard-history/FINERACT-2909-job` is the line to read: `c72dfacefd`, the probe, `de806c59d8`, the merge of the fix, `f0f3213d69`. `guard-history/FINERACT-2909` shares `c72dfacefd` and holds the first replay's After stage, `3d4f59afbf`. The probe was later added on its tip as well (`a21c0882df`, report in `148c5155fa`). Outside `docs/` that tip is the same tree as `f0f3213d69`, the two `after-job-probe.txt` reports differ only in the revision and the record file name Spex prints, and the two record files are identical.

There is no passing stage. The tree after this fix still has the two later defects, and the branches do not pick their repairs.

### Before the fix

An accrual product posts interest of 7 to an account overdrawn by 5. The credit should be 5 to overdraft portfolio control and 2 to savings control, and the whole 7 should come out of interest payable, because the interest was expensed when it accrued.

```text
Violated on the code — found at step 1 of the permitted case "interest pays down part of an overdraft"
  1. postInterest accrual=true amount=7 overdrawn=5
     the model gives overdraftControl=-5 savingsControl=-2 contra=4 contraAmount=7
     the code gave   overdraftControl=-5 savingsControl=-2 contra=3 contraAmount=7
     forbidden by the rule
Case failed — case "interest pays down part of an overdraft", step 1, field contra: stated 4, observed 3
Case failed — case "overdraft interest partly paid from the balance", step 1, field overdraftControl: stated 5, observed 0
Case failed — case "overdraft interest partly paid from the balance", step 1, field savingsControl: stated 2, observed 0
Case failed — case "overdraft interest partly paid from the balance", step 1, field contra: stated 5, observed 7
Case failed — case "overdraft interest partly paid from the balance", step 1, field contraAmount: stated -7, observed 0
Case failed — case "accrued overdraft interest settled", step 1, field overdraftControl: stated 5, observed 7
Case failed — case "accrued overdraft interest settled", step 1, field savingsControl: stated 2, observed 0
Case failed — case "cash charge exhausts the balance", step 1, field savingsControl: stated 7, observed 0
Case failed — case "cash charge exhausts the balance", step 1, field contra: stated 5, observed 7
Case failed — case "cash charge exhausts the balance", step 1, field contraAmount: stated -7, observed 0
```

The only differing field of the printed breach is `contra`. The split is already right (`overdraftControl=-5 savingsControl=-2`). The debit went to account 3, interest on savings, where the model gives 4, interest payable. That is the accrual processor's overdraft branch, which `d4493e4e43` changes in exactly those two debit arguments. The journal balances and both control accounts are right, so neither a total nor a check of the control accounts can see it. The comparison of the opposite side does.

This is the second paragraph of the fix's message, not its title. Three things limit what the block shows:

- **The job's half is not in it.** The binding as first replayed sends `postInterest` only through the accounting bridge to the processors, and its probe test calls the job's writer only with overdraft interest charges. `before.txt` therefore says `Forbidden case "all interest credited to savings control": reproduced by no kept fault`. The same is true of the binding on `develop`, where the job's half is covered only through the code both paths share, which does not exist at this revision. The [next section](#the-jobs-half-before-the-fix) adds the probe that observes it.
- **`overdrawn` is an input.** The fixture hands the processor, and the probe hands the job's writer, a transaction whose overdraft amount is 5. The guard checks routing given that amount, not how the savings domain derives it.
- **Only the first violation is printed.** The other failed cases belong to other defects:

| Case failed | Fields | Defect |
| --- | --- | --- |
| “interest pays down part of an overdraft” | `contra` 4 → 3 | FINERACT-2909, the accrual processor's half: the debit goes to interest on savings instead of interest payable |
| “overdraft interest partly paid from the balance” | `overdraftControl`, `savingsControl`, `contra`, `contraAmount` | [FINERACT-3347](FINERACT-3347.md): accrual overdraft interest debits savings reference 7 against income 7 |
| “cash charge exhausts the balance” | `savingsControl`, `contra`, `contraAmount` | [FINERACT-3347](FINERACT-3347.md), the same on a cash product |
| “accrued overdraft interest settled” | `overdraftControl` 5 → 7, `savingsControl` 2 → 0 | [FINERACT-3393](https://issues.apache.org/jira/browse/FINERACT-3393): the scheduled settlement debits the whole 7 to overdraft |

Of the model's 455 steps, 329 matched and 126 gave a forbidden effect. Of 479 records in 476 sequences, 338 matched, 138 gave a forbidden effect and 3 were not judged. 7 of 11 permitted cases went as stated.

The kept-fault lines of this report are not catches. All three faults are “caught” at the breach above, which every copy of this tree carries, with the same effect as the unchanged code. For the same reason “accrued interest expensed again”, “overdraft interest debited to savings reference” and “scheduled debit ignores the savings balance” are listed as reproduced by faults that have nothing to do with them. Spex does not compare a fault's copy with the unpatched tree, so on a tree that already breaks the rule unrelated faults get the credit.

The model check and the proofs were run at this stage: 455 steps, 2 translations in agreement, proofs accepted.

### The job's half before the fix

The probe commit `a9a8b6c165` changes only `ScheduledChargeTest`, already one of the binding's probes, and `review.md`. Two new sequences build `INTEREST_POSTING` transactions, call the tree's own `selectAccountId` and `SavingsSchedularInterestPoster.batchUpdateJournalEntries`, and record what the writer inserts as `postInterest`, the event and effect the module already uses. `binding.yaml`, the rule and the cases are untouched, and the check record holds.

On the parent of the fix the job's writer gives, from `before-job-probe-records.jsonl`:

```text
{"spex":"start","seq":"4","n":0,"test":"scheduled accrual interest pays down part of an overdraft"}
{"spex":"record","seq":"4","n":1,"event":"postInterest","params":{"accrual":true,"amount":7,"overdrawn":5},"effect":{"overdraftControl":0,"savingsControl":-7,"contra":4,"contraAmount":7}}
{"spex":"record","seq":"4","n":2,"event":"postInterest","params":{"accrual":true,"amount":7,"overdrawn":0},"effect":{"overdraftControl":0,"savingsControl":-7,"contra":4,"contraAmount":7}}
{"spex":"end","seq":"4","n":3}
{"spex":"start","seq":"5","n":0,"test":"scheduled cash interest pays down part of an overdraft"}
{"spex":"record","seq":"5","n":1,"event":"postInterest","params":{"accrual":false,"amount":7,"overdrawn":5},"effect":{"overdraftControl":0,"savingsControl":-7,"contra":3,"contraAmount":7}}
{"spex":"record","seq":"5","n":2,"event":"postInterest","params":{"accrual":false,"amount":3,"overdrawn":3},"effect":{"overdraftControl":0,"savingsControl":-3,"contra":3,"contraAmount":3}}
{"spex":"end","seq":"5","n":3}
```

Interest of 7 with 5 overdrawn credits nothing to overdraft and all 7 to savings control, on accrual and on cash products. The accrual record is the guard's forbidden case “all interest credited to savings control”, the defect in the fix's title. In `before-job-probe.txt`, the counts and, further down, the forbidden-case lines:

```text
    the project's tests ran with the probes on: 5 sequences of records, each whole
    483 records in 478 sequences: 338 matched, 140 gave an effect the rule forbids, 0 not the model's, 5 not judged; the rule applied at 478; they reached 329 of the model's 455 steps
  Forbidden case "all interest credited to savings control": reproduced by kept faults overdraft-transfer-in-as-deposit, overdraft-transfer-out-reversed, scheduled-settlement-as-income
    overdraft-transfer-in-as-deposit: "scheduled accrual interest pays down part of an overdraft" (96256.jsonl, seq "4")
    overdraft-transfer-out-reversed: "scheduled accrual interest pays down part of an overdraft" (96634.jsonl, seq "4")
    scheduled-settlement-as-income: "scheduled accrual interest pays down part of an overdraft" (97296.jsonl, seq "4")
```

Against `before.txt`, forbidden records rise from 138 to 140 and records not judged from 3 to 5: the first record of each new sequence is forbidden, and the one after it is not judged. Matched records stay at 338. Spex prints only the counts; which records they are is read from the record lines above. Read these with care:

- **The printed violation did not change.** `before-job-probe.txt` prints the same `Violated on the code` block as `before.txt`, the processor's `contra=3`, and the same ten `Case failed` lines. Spex prints one violation and does not name the test of a forbidden probe record, so the job's half appears only in the lines quoted here.
- **The three faults named did not reproduce the case.** None of them touches the job's interest writer. The tree's own code books 0 and −7, and every fault's copy carries it.
- **The record lines are not part of Spex's report.** Spex reads the probe's lines but prints only their counts. The `.jsonl` files were written by the binding's own build and test commands, run on the stage's tree with `SPEX_RECORDS` set.
- **The scheduled DTOs are stand-ins.** The probe fills the harness's `SavingsAccountData` and `SavingsAccountTransactionData`, as the scheduled charge tests do. The selector and the writer are the tree's code.
- This run took the model check and the proofs from the check record `before.txt` wrote.

### After the upstream fix

Interest of 7 with 5 paying down an overdraft now matches the model on an accrual product: interest payable 7 against overdraft 5 and savings control 2. Forbidden steps fall from 126 to 98. The 28 that left are the accrual `postInterest` steps with an overdrawn part, and the 98 that remain are all `chargeOverdraftInterest`. The reverse of the processor hunk, kept as the fault `accrual-interest-as-cash`, is caught at “interest pays down part of an overdraft” with the effect the first report printed, and is the only fault that reproduces “accrued interest expensed again”.

The guard still does not pass. It stops at the next defect:

```text
Violated on the code — found at step 1 of the permitted case "overdraft interest partly paid from the balance"
  1. chargeOverdraftInterest accrual=true settlement=false amount=7 overdrawn=5
     the model gives overdraftControl=5 savingsControl=2 contra=5 contraAmount=-7
     the code gave   overdraftControl=0 savingsControl=0 contra=7 contraAmount=0
     forbidden by the rule
Case failed — case "overdraft interest partly paid from the balance", step 1, field overdraftControl: stated 5, observed 0
Case failed — case "overdraft interest partly paid from the balance", step 1, field savingsControl: stated 2, observed 0
Case failed — case "overdraft interest partly paid from the balance", step 1, field contra: stated 5, observed 7
Case failed — case "overdraft interest partly paid from the balance", step 1, field contraAmount: stated -7, observed 0
Case failed — case "accrued overdraft interest settled", step 1, field overdraftControl: stated 5, observed 7
Case failed — case "accrued overdraft interest settled", step 1, field savingsControl: stated 2, observed 0
Case failed — case "cash charge exhausts the balance", step 1, field savingsControl: stated 7, observed 0
Case failed — case "cash charge exhausts the balance", step 1, field contra: stated 5, observed 7
Case failed — case "cash charge exhausts the balance", step 1, field contraAmount: stated -7, observed 0
```

This is FINERACT-3347, fixed upstream later by `40cdb5cac5`; [its replay](FINERACT-3347.md) starts from the same block. “accrued overdraft interest settled” is FINERACT-3393. `d4493e4e43` touches neither. The first report already showed both as failed cases beside the 2909 breach.

In `after.txt`, 357 of 455 steps matched and 98 gave a forbidden effect. Of 479 records in 476 sequences, 369 matched, 107 gave a forbidden effect and 3 were not judged. 8 of 11 permitted cases went as stated. The model check and the proofs are taken from the check record.

With the probe the job's writer now splits the credit, from `after-job-probe-records.jsonl`:

```text
{"spex":"start","seq":"4","n":0,"test":"scheduled accrual interest pays down part of an overdraft"}
{"spex":"record","seq":"4","n":1,"event":"postInterest","params":{"accrual":true,"amount":7,"overdrawn":5},"effect":{"overdraftControl":-5,"savingsControl":-2,"contra":4,"contraAmount":7}}
{"spex":"record","seq":"4","n":2,"event":"postInterest","params":{"accrual":true,"amount":7,"overdrawn":0},"effect":{"overdraftControl":0,"savingsControl":-7,"contra":4,"contraAmount":7}}
{"spex":"end","seq":"4","n":3}
{"spex":"start","seq":"5","n":0,"test":"scheduled cash interest pays down part of an overdraft"}
{"spex":"record","seq":"5","n":1,"event":"postInterest","params":{"accrual":false,"amount":7,"overdrawn":5},"effect":{"overdraftControl":-5,"savingsControl":-2,"contra":3,"contraAmount":7}}
{"spex":"record","seq":"5","n":2,"event":"postInterest","params":{"accrual":false,"amount":3,"overdrawn":3},"effect":{"overdraftControl":-3,"savingsControl":0,"contra":3,"contraAmount":3}}
{"spex":"end","seq":"5","n":3}
```

All four records match the model. In `after-job-probe.txt`, the counts and, further down, the forbidden-case lines:

```text
    483 records in 478 sequences: 373 matched, 107 gave an effect the rule forbids, 0 not the model's, 3 not judged; the rule applied at 480; they reached 357 of the model's 455 steps
  Forbidden case "all interest credited to savings control": reproduced by kept fault interest-ignores-overdraft
    interest-ignores-overdraft: "scheduled accrual interest pays down part of an overdraft" (5499.jsonl, seq "4")
```

Matched records rise from 369 to 373; the 107 forbidden and the 3 not judged are the ones `after.txt` had. The printed violation and the `Case failed` lines are those of `after.txt`.

Of the five kept faults, three are caught at their own case: `accrual-interest-as-cash`, `overdraft-transfer-in-as-deposit` and `overdraft-transfer-out-reversed`. The other two `Kept fault … caught at` lines are not evidence of what they name:

- `interest-ignores-overdraft` is the reverse of the fix's job hunk, restoring the unsplit credit to savings control. Spex reports it caught at the FINERACT-3347 breach every copy has, with or without the probe. Its own evidence is the forbidden-case line above, which exists only with the probe: it alone reproduces “all interest credited to savings control”, on the probe's sequence 4. In `after.txt` that case is reproduced by no kept fault. It is also not the fault of that name on `develop`, which edits `SavingsInterestPostingLegs`; the header it keeps from there, with the words “under either accounting”, describes that other patch.
- `scheduled-settlement-as-income` is caught at the same FINERACT-3347 breach. It cannot land on its own case, “accrued overdraft interest counted twice”, because this tree's writer already books the settlement 7 and 0, the FINERACT-3393 defect. That case is reproduced by no kept fault at any stage and blocks the pass on its own, beside the result.

“overdraft interest debited to savings reference” and “scheduled debit ignores the savings balance” are again credited to faults that have nothing to do with them, because the tree still has FINERACT-3347 and FINERACT-3393.

## What stayed and what changed

The rule, its cases, both translations, their proofs and the approval record are byte-identical to `develop`. The diff below is empty at every stage of both branches:

```sh
git diff develop guard-history/FINERACT-2909-job -- specs/packages/savings-journal-routing.md \
  guards/savings-journal-routing-3/{approval.json,guard.yaml,translations,proofs}
```

In this guard only the binding and the faults follow the older tree:

- `SavingsInterestPostingLegs` does not exist yet, and the processors book interest in their own branches. It leaves `files` and `code` in `binding.yaml`, the classes `Build` compiles whole and the path in `review.md`.
- The helper saves each entry with `saveAndFlush` and notifies loan entry events. The repository stand-in gains `saveAndFlush` as save then flush. The `JournalEntry` stand-in keeps the loan transaction id and reports itself new. Stand-ins are added for `BusinessEventNotifierService` and the two loan event classes, and `Driver` wires a notifier that refuses any call. No savings movement reaches it.
- `ScheduledChargeTest` looks up `batchUpdateJournalEntries(List, HashMap)`. On `develop` the parameter is a `Map`.
- The probe commit adds the two interest sequences to `ScheduledChargeTest`, moves its JDBC stand-in and reflective call into one `write` method both paths use, and says so in `review.md`. `develop`'s binding has no such probe.
- `overdraft-transfer-out-reversed` and `scheduled-settlement-as-income` keep their changed lines. Only context lines and one hunk header follow this revision.
- `accrual-interest-as-cash` and `interest-ignores-overdraft` depend on `SavingsInterestPostingLegs` on `develop`: the first changes the accrual processor's call to it, the second edits it. Before the fix they are left out. After it they are rewritten as the reverse of the fix's two hunks, in the accrual processor and in `SavingsSchedularInterestPoster`, under the headers of their `develop` counterparts.
- `overdraft-interest-to-savings-reference` and `scheduled-unsplit-charge` restore defects this tree still has, so they cannot apply and are left out of both stages.
- `checked.json` holds only the model's digest. Neither stage passes, so no code digest is recorded.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-2909 c72dfacefd
cd ../replay-2909
npx @sublang/spex@8.0.0-beta.2 verify --full savings-journal-routing-3
```

Repeat at `de806c59d8`, `3d4f59afbf` and `f0f3213d69` for the other stages. Their kept reports were run without `--full`, so they show the model check and proofs as taken from the check record.

For the probe's record lines, at a stage with the probe:

```sh
java guards/bindings/savings-journal-routing/harness/Build.java
SPEX_RECORDS=$(mktemp -d) java -cp "build/spex-guard-savings-journal-routing/classes:build/spex-guard-savings-journal-routing/*" ScheduledChargeTest
```
