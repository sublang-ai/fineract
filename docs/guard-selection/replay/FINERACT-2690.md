# FINERACT-2690 · an undo that reversed every run of a standing instruction

| | |
| --- | --- |
| Rule | [U · transfer undo](../../../specs/packages/transfer-undo.md), guard `transfer-undo-2` |
| Defect | [FINERACT-2690](https://issues.apache.org/jira/browse/FINERACT-2690), Major. Undo used the wrong ID namespace and reversed multiple executions of a standing instruction. |
| Upstream fix | [`1d397e528d`](https://github.com/apache/fineract/commit/1d397e528d) |
| Replay branch | [`guard-history/FINERACT-2690`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2690) |
| Outcome | **Detected** before the fix. After it the rule is proved and the code validated, but the guard does not pass at that revision: one forbidden case has no kept fault there. |

## What the guard reported

Each stage is one commit on the replay branch with its full report beside it.

| Stage | Commit | Code under test | Result | Report |
| --- | --- | --- | --- | --- |
| Before | `29a986c3ab` | parent of the fix | `Violated on the code` | `docs/guard-replay/FINERACT-2690/before.txt` |
| After | `21a7f87565` | with `1d397e528d` merged | `Rule proved, code validated`, **Does not pass** | `…/after.txt` |

There is no repaired stage.

### Before the fix

One standing instruction has run twice on the same day between the same two savings accounts. The operator undoes one run by the transfer ID the API lists. Only that run's withdrawal and deposit should be reversed.

```text
Violated on the code — found at step 1 of the permitted case "undo the second run"
  1. undo target=second shared=true sameDay=true descending=true
     the model gives reversed={second} withdrawals={second} deposits={second} reversedWithdrawals={second} reversedDeposits={second} extra=false intact=true
     the code gave   reversed={first, second} withdrawals={first, second} deposits={first, second} reversedWithdrawals={first, second} reversedDeposits={first, second} extra=false intact=true
     forbidden by the rule
Case failed — case "undo the second run", step 1, field reversed: stated {second}, observed {first, second}
Case failed — case "undo the second run", step 1, field withdrawals: stated {second}, observed {first, second}
Case failed — case "undo the second run", step 1, field deposits: stated {second}, observed {first, second}
Case failed — case "undo the second run", step 1, field reversedWithdrawals: stated {second}, observed {first, second}
Case failed — case "undo the second run", step 1, field reversedDeposits: stated {second}, observed {first, second}
Case failed — case "undo the first run", step 1, field reversed: stated {first}, observed {}
Case failed — case "undo the first run", step 1, field withdrawals: stated {first}, observed {}
Case failed — case "undo the first run", step 1, field deposits: stated {first}, observed {}
Case failed — case "undo the first run", step 1, field reversedWithdrawals: stated {first}, observed {}
Case failed — case "undo the first run", step 1, field reversedDeposits: stated {first}, observed {}
```

Five fields differ, and each holds `first` beside `second`. The undo of the second run marked both runs reversed, asked savings to undo all four movements and reversed all four. That is the reported defect. The code looked the execution's ID up among instructions. Here the second run's ID equals the instruction's own ID, so the lookup found the instruction and swept every run under it. The first run's ID matches no instruction, so its undo was refused as not found and changed nothing.

Of the model's 16 steps, 4 gave the model's effect and 12 an effect the rule forbids. Of 25 records, 5 matched and 20 gave a forbidden effect. 1 of 3 permitted cases went as stated.

The report also lists all six forbidden cases as reproduced by no kept fault. At this stage only the fault `live` is kept. It is caught, but the defect sweeps both runs beside it, so its effect is not the one its forbidden case states. See [the binding changes](#what-stayed-and-what-changed).

### After the upstream fix

All 16 steps give the model's effect, all 25 records match and the 3 permitted cases go as stated. The result is `Rule proved, code validated`. The model check and the proofs are taken from the check record and not run again.

All seven kept faults are caught. The reverse of `1d397e528d`, kept as the fault `sweep`, reproduces the forbidden case “sweep both runs”:

```text
Kept fault sweep: caught at step 1 of the permitted case "undo the second run"
  1. undo target=second shared=true sameDay=true descending=true
     the model gives reversed={second} … reversedWithdrawals={second} reversedDeposits={second} extra=false intact=true
     the code gave   reversed={first, second} … reversedWithdrawals={first, second} reversedDeposits={first, second} extra=false intact=true
     forbidden by the rule
```

The guard still does not pass:

```text
Forbidden case "same day collateral reversal": reproduced by no kept fault
Does not pass — forbidden case "same day collateral reversal" reproduced by no kept fault
```

Five of the six forbidden cases are reproduced by a kept fault. The faults kept for the sixth on `develop` are `same-date` and `accrual-sweep`. `accrual-sweep` patches a later accrual scan that `SavingsAccount` does not have in this tree. `same-date` changes the reversal in `SavingsAccount.undoTransaction`, which this tree has, but its patch also matches the call to that scan, so it does not apply as written and the replay did not port it. This is a gap in the replay's evidence at this revision, not a breach found in the code.

## What stayed and what changed

The rule, its cases, both translations, their proofs and the approval record are byte-identical to `develop`:

```sh
git diff develop guard-history/FINERACT-2690 -- specs/packages/transfer-undo.md \
  guards/transfer-undo-2/{approval.json,guard.yaml,translations,proofs}
```

The branch drops the other nine spec packages and their bindings. Only the binding follows the older tree:

- The transfer domain classes `AccountTransferDetails` and `AccountTransferTransaction` still live in `fineract-provider`, so `Build.java` and the binding's `files` and `code` name them there.
- The driver still passes the chosen run's listed transfer ID as the command's entity ID. It adds a details repository keyed by the instruction's own ID, which the old undo looks up.
- The driver catches only the not-found and already-reversed refusals. Both are thrown before any change, so it reads the state at return.
- `SavingsAccount` still undoes charges inline. The stand-ins gain a charge type, a currency and an amount getter that fail if reached. No fixture movement is a charge or waiver, so none of them runs.
- A fault that restores a defect the tree still has cannot apply, so the before stage has no `sweep`. `cross`, `detach`, `duplicate`, `omit` and `unmarked` patch the single-run undo that the fix introduces, so that stage keeps only `live`. The after stage keeps `cross`, `detach`, `duplicate`, `live`, `omit`, `sweep` and `unmarked`, with `sweep` rewritten as the reverse of the fix. `same-date` and `accrual-sweep` are absent at both stages.
- `checked.json` holds the model's digest for this declaration and no code digest.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-2690 29a986c3ab
cd ../replay-2690
npx @sublang/spex@8.0.0-beta.2 verify --full transfer-undo-2
```

Repeat at `21a7f87565` for the later stage. The kept report of that stage was run without `--full`, so it shows the model check and proofs as taken from the check record.
