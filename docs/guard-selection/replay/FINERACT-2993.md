# FINERACT-2993 · a fee repeated on the next installment's link

| | |
| --- | --- |
| Rule | [A · repayment links](../../../specs/packages/loan-repayment-links.md), guard `loan-repayment-links-3` |
| Defect | [FINERACT-2993](https://issues.apache.org/jira/browse/FINERACT-2993), Major. A late RBI repayment mapped the previous installment's fee again on the next installment. |
| Upstream fix | [`c4ac96e904`](https://github.com/apache/fineract/commit/c4ac96e904) |
| Replay branch | [`guard-history/FINERACT-2993`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2993) |
| Outcome | **Detected** before the fix. After it the guard reports a second defect that upstream had not found. It passes after that repair. |

## What the guard reported

Each stage is one commit on the replay branch with its full report beside it.

| Stage | Commit | Code under test | Result | Report |
| --- | --- | --- | --- | --- |
| Before | `e03c3bd6ba` | parent of the fix | `Violated on the code` | `docs/guard-replay/FINERACT-2993/before.txt` |
| After | `1947f8e7f9` | with `c4ac96e904` merged | `Violated on the code`, at another case | `…/after.txt` |
| Repaired | `ebb33d5696` | with [the fork's repair](https://github.com/sublang-ai/fineract/pull/3) picked | `Rule proved, code validated`, **Passes** | `…/after-repair.txt` |

### Before the fix

Two installments each owe 1 principal and 1 fee. A payment of 3 arrives after the first due date. It should pay the first installment in full and only the second installment's principal.

```text
Violated on the code — found at step 1 of the permitted case "a late repayment reaches the next installment"
  1. pay amount=3 late=true
     the model gives principal1=1 fee1=1 principal2=1 fee2=0 addedPrincipal1=1 addedFee1=1 addedPrincipal2=1 addedFee2=0 principal=2 fee=1 excess=0 foreignLinks=false duplicateLinks=false
     the code gave   principal1=1 fee1=1 principal2=1 fee2=1 addedPrincipal1=1 addedFee1=1 addedPrincipal2=1 addedFee2=0 principal=2 fee=1 excess=0 foreignLinks=false duplicateLinks=false
     forbidden by the rule
Case failed — case "a late repayment reaches the next installment", step 1, field fee2: stated 0, observed 1
Case failed — case "principal survives the later fee allocation", step 1, field principal2: stated 1, observed 0
```

The only differing field is `fee2`. The receipt (`fee=1`) and the installment (`addedFee2=0`) are right. The second link claims a fee nobody paid. That is the reported defect: a transaction-level total cannot see it, and the comparison of links with installment changes does.

Of the model's 345 steps, 210 matched, 45 gave a forbidden effect and 90 lay behind one of those.

### After the upstream fix

The late payment of 3 now matches the model. The reverse of `c4ac96e904`, kept as the fault `fee-repeated-on-next-link`, is the only fault that reproduces the forbidden case “the first installment's fee repeated on the next link”.

The guard still does not pass. It stops at the next case:

```text
Violated on the code — found at step 1 of the permitted case "principal survives the later fee allocation"
  1. pay amount=4 late=true
     the model gives principal1=1 fee1=1 principal2=1 fee2=1 … principal=2 fee=2 excess=0 …
     the code gave   principal1=1 fee1=1 principal2=0 fee2=1 … principal=2 fee=2 excess=0 …
     forbidden by the rule
```

A late payment of 4 visits the second installment twice, and the fee overwrites the principal on its link. Upstream had not reported this when `c4ac96e904` merged. The same guard exposed it on `develop` in December 2026, see [what the repayment guard caught](../implementations.md#what-the-repayment-guard-caught). The first report already showed it as a failed case beside the 2993 breach.

### After the repair

With `4732aceda7` picked, all 345 steps and 954 records match and all six kept faults are caught. Both historical defects stay in the guard as faults applied to copies.

## What stayed and what changed

The rule, its cases, both translations, their proofs and the approval record are byte-identical to `develop`:

```sh
git diff develop guard-history/FINERACT-2993 -- specs/packages/loan-repayment-links.md \
  guards/loan-repayment-links-3/{approval.json,guard.yaml,translations,proofs}
```

Only the binding follows the older tree:

- `LoanChargeSelector` did not exist yet, so the build plan and `files` drop it.
- The processor still chose the latest dated charge itself. The stand-ins gain the two `LoanCharge` getters, the one-charge `addChargeOnlyRepaymentInstallmentIfRequired` and Spring's `CollectionUtils.isEmpty` that this path compiles against. The fixture has no charge objects, so none of them runs.
- A fault that restores a defect the tree still has cannot apply. Each stage keeps only the faults that apply to it.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-2993 e03c3bd6ba
cd ../replay-2993
npx @sublang/spex@8.0.0-beta.2 verify --full loan-repayment-links-3
```

Repeat at `1947f8e7f9` and `ebb33d5696` for the later stages. The stored reports of those two came from runs without `--full`, so they take the model check and the proofs from the check record.
