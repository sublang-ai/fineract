# FINERACT-3347 · overdraft interest debited to savings reference

| | |
| --- | --- |
| Rule | [G1 · journal routing](../../../specs/packages/savings-journal-routing.md), guard `savings-journal-routing-3` |
| Defect | [FINERACT-3347](https://issues.apache.org/jira/browse/FINERACT-3347), Major. Manual overdraft-interest posting debited Savings Reference in both accounting modes instead of the overdraft portfolio and savings control accounts. |
| Upstream fix | [`40cdb5cac5`](https://github.com/apache/fineract/commit/40cdb5cac5) |
| Replay branch | [`guard-history/FINERACT-3347`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-3347) |
| Outcome | **Detected** before the fix. After it the guard still reports the scheduled job's unsplit charge, [FINERACT-3393](https://issues.apache.org/jira/browse/FINERACT-3393), which the upstream fix does not touch. It passes after the fork's repair of that defect. |

## What the guard reported

Each stage is one commit on the replay branch with its full report beside it.

| Stage | Commit | Code under test | Result | Report |
| --- | --- | --- | --- | --- |
| Before | `52905ef209` | parent of the fix | `Violated on the code` | `docs/guard-replay/FINERACT-3347/before.txt` |
| After | `304f653368` | with `40cdb5cac5` merged | `Violated on the code`, at another case | `…/after.txt` |
| Repaired | `df40d51d7c` | with the fork's repair `54dc1cd1a4` picked | `Rule proved, code validated`, **Passes** | `…/after-repair.txt` |

### Before the fix

An accrual product charges overdraft interest of 7 to an account. The charge overdraws the account by 5, so 2 of it is paid from the balance. The debit should be 5 to overdraft portfolio control and 2 to savings control.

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

All four fields differ. Neither control account received anything (`overdraftControl=0 savingsControl=0`). `contra=7` means the entries went to two or more other accounts, and `contraAmount=0` means they cancel: a debit of 7 to savings reference against the credit of 7 to income. That is the reported defect. The journal balances, so a total cannot see it, and the comparison by account does. The cash case “cash charge exhausts the balance” fails the same way, as the issue says for both accounting modes.

Of the model's 455 steps, 357 matched and 98 gave a forbidden effect. Of 479 records in 476 sequences, 369 matched, 107 gave a forbidden effect and 3 were not judged. 8 of 11 permitted cases went as stated.

The remaining failed case, “accrued overdraft interest settled”, is a different defect in the scheduled job. It debits the whole 7 to overdraft.

### After the upstream fix

Overdraft interest booked through the processors now matches the model in both accounting modes. The reverse of `40cdb5cac5`, kept as the fault `overdraft-interest-to-savings-reference`, is the only fault that reproduces the forbidden case “overdraft interest debited to savings reference”.

The guard still does not pass. It stops at the scheduled job:

```text
Violated on the code — found at step 1 of the permitted case "accrued overdraft interest settled"
  1. chargeOverdraftInterest accrual=true settlement=true amount=7 overdrawn=5
     the model gives overdraftControl=5 savingsControl=2 contra=8 contraAmount=-7
     the code gave   overdraftControl=7 savingsControl=0 contra=8 contraAmount=-7
     forbidden by the rule
Case failed — case "accrued overdraft interest settled", step 1, field overdraftControl: stated 5, observed 7
Case failed — case "accrued overdraft interest settled", step 1, field savingsControl: stated 2, observed 0
```

The scheduled writer chooses one debit account from the closing balance, so the 2 paid from savings also goes to overdraft. This is [FINERACT-3393](https://issues.apache.org/jira/browse/FINERACT-3393), see [the revalidation](../revalidation.md). `40cdb5cac5` changes only the two accounting processors. The first report already showed it as a failed case beside the 3347 breach.

427 of 455 steps matched and 28 gave a forbidden effect. Of 479 records, 442 matched, 34 gave a forbidden effect and 3 were not judged. 10 of 11 permitted cases went as stated. All six kept faults are caught.

A second thing blocks the pass at this stage and the one before: no kept fault reproduces the forbidden case “accrued overdraft interest counted twice”. The fault `scheduled-settlement-as-income` is caught, but on this tree its copy also leaves the charge unsplit, so it does not land on that case. Before the fix its copy is caught only at the tree's own 3347 breach, with the same effect as the unchanged code, which says nothing about the fault.

### After the repair

With `54dc1cd1a4` picked (as `452a8665b6`), all 455 steps and 479 records match, the 11 permitted cases go as stated and all seven kept faults are caught. Each of the 7 forbidden cases is reproduced by exactly one fault. Both defects stay in the guard as faults applied to copies: `overdraft-interest-to-savings-reference` and `scheduled-unsplit-charge`.

The model check and the proofs were run in full at the first stage: 455 steps, 2 translations in agreement, proofs accepted. The later stages take them from the check record.

## What stayed and what changed

The rule, its cases, both translations, their proofs and the approval record are byte-identical to `develop`:

```sh
git diff develop guard-history/FINERACT-3347 -- specs/packages/savings-journal-routing.md \
  guards/savings-journal-routing-3/{approval.json,guard.yaml,translations,proofs}
```

The branch removes the other guards and their spec packages. In this guard only the binding and the faults follow the older tree:

- `ScheduledChargeTest` looks up `batchUpdateJournalEntries(List, HashMap)`. On `develop` the parameter is a `Map`. Nothing else in `guards/bindings/savings-journal-routing` differs.
- A fault that restores a defect the tree still has cannot apply. Before the fix, `overdraft-interest-to-savings-reference` is left out. It returns after the fix.
- `scheduled-unsplit-charge` edits `addOverdraftInterestJournalEntries`, which exists only after the repair. It is left out of the first two stages.
- `checked.json` records this tree's code digest at the repaired stage. At the first two stages, which do not pass, it holds only the model's.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-3347 52905ef209
cd ../replay-3347
npx @sublang/spex@8.0.0-beta.2 verify --full savings-journal-routing-3
```

Repeat at `304f653368` and `df40d51d7c` for the later stages. The kept reports of those stages were run without `--full`, so they show the model check and proofs as taken from the check record.
