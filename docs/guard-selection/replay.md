# Replaying history: what the guards report on the defects' own revisions

The [reference](README.md) credited ten rules with 29 repaired defects by reading patches. This replay asks a narrower question: with the rule held fixed, does each guard report its historical defect when it is run at the defect's own revision?

Each replay branches from the parent of the upstream fix, except 3004, which uses the later stages of the 2995 branch. In all but one replay the rule item, cases, translations, proofs and approval record are byte-identical to `develop`, and only the binding follows the older tree. The stages are: before the fix, after the upstream fix, and after later repairs where the guard still did not pass. The full `spex verify` output is committed beside each stage. Where a case report records an independent verifier's attack on the replay, it gives the caveats. The reports for 2993, 3347, 2909 and 2690 record none.

Of the 29 cases, 13 were replayed.

| Bucket | Count | FINERACT |
| --- | ---: | --- |
| Detected, and the printed violation is the reported defect | 9 | 2957, 3030, 3347, 2909 (one of its two halves), 1449, 2993, 2995, 3004, 2690 |
| Detected only in secondary lines, or in part, with `develop`'s guard unchanged | 2 | 2855, 1977 |
| Not shown by the result | 1 | 1450 |
| Detected in part, and only with a revised model | 1 | 2304 |
| Outside the guards' declarations, no replay | 13 | 752, 1659, 1315, 1841, 2225, 3023, 789, 2212, 1652, 3196, 2990, 1854, 2952 |
| Not replayed | 3 | 1316, 753, 1645 |

Several of the nine carry conditions that their reports state: a reader mirror for 2957, one worker JVM for 2995, a stubbed listener for 3004, the cash payout only for 3030. The guard passes at some stage in 7 of the 13 replays: 2957, 2855, 3030, 3347, 2993, 2995 and 3004.

## Results

Every cell is taken from the case report. "Before" is the parent of the fix unless the report says otherwise.

| Rule · guard | Issue | Branch | Before | After the upstream fix | After later repairs | Outcome |
| --- | --- | --- | --- | --- | --- | --- |
| I · `interest-4` | [2855](replay/FINERACT-2855.md) | [`guard-history/FINERACT-2855`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2855) | `Violated on the code`, at step 2 of “manual then job”, which is FINERACT-2957. The 2855 breach is three `Case failed` lines, a failing guard test and 9 forbidden steps where the after stage has 1. | `Violated on the code`, the FINERACT-2957 breach alone | With [`f2607a37f9`](https://github.com/apache/fineract/commit/f2607a37f9) merged: `Rule proved, code validated`, **Passes** | **Detected** before the fix, but not in the sequence Spex prints |
| I · `interest-4` | [2957](replay/FINERACT-2957.md) | [`guard-history/FINERACT-2957`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2957) | `Violated on the code`, at step 2 of “manual then job”: the job pays the whole month again | `Rule proved, code validated`, **Passes** | none | **Detected** before the fix, once the binding reloads the account the way the batch reader does |
| J · `savings-journal-4` | [3030](replay/FINERACT-3030.md) | [`guard-history/FINERACT-3030`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-3030) | `Violated on the code`, at step 1 of “cash closure”: `payout=2` | `Violated on the code`, in another writer (the scheduled interest reversal) | With the fork's repairs: `Rule proved, code validated`, **Passes** | **Detected** before the fix, for the cash payout of an early fixed deposit closure |
| G1 · `savings-journal-routing-3` | [2909](replay/FINERACT-2909.md) | [`guard-history/FINERACT-2909-job`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2909-job), [`guard-history/FINERACT-2909`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2909) | `Violated on the code`, at step 1 of “interest pays down part of an overdraft”: the debit goes to interest on savings. That is the accrual processor's half. The job's half, which the fix is named for, shows only in the added probe's records, the counts and one forbidden-case line. | `Violated on the code`, at another case (FINERACT-3347) | none; there is no passing stage | **Detected**, both halves, before the fix. The printed violation is the accrual processor's half only. |
| G1 · `savings-journal-routing-3` | [3347](replay/FINERACT-3347.md) | [`guard-history/FINERACT-3347`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-3347) | `Violated on the code`, at step 1 of “overdraft interest partly paid from the balance”: neither control account is debited | `Violated on the code`, at another case (FINERACT-3393) | With the fork's repair `54dc1cd1a4`: `Rule proved, code validated`, **Passes** | **Detected** before the fix |
| S · `loan-dates-2` | [1449](replay/FINERACT-1449.md) | [`guard-history/FINERACT-1449`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-1449) | `Violated on the code`, at step 1 of “two advances”: the first date is December 29 | `Violated on the code`, at another sequence (“one installment moves”) | With upstream [`ba1d0ce66c`](https://github.com/apache/fineract/commit/ba1d0ce66c) picked: `Rule proved, code validated`, **does not pass** | **Detected** before the fix, at the sequence of the fix's own regression test |
| S · `loan-dates-2` | [1450](replay/FINERACT-1450.md) | [`guard-history/FINERACT-1450`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-1450) | `Violated on the code`, at step 1 of “two advances”, which is the FINERACT-1449 defect | `Violated on the code`, at the same sequence | After the follow-up [`bc0b5c00bb`](https://github.com/apache/fineract/commit/bc0b5c00bb): `Violated on the code`, with a failing binding | **Not shown by the result.** |
| A · `loan-repayment-links-3` | [2993](replay/FINERACT-2993.md) | [`guard-history/FINERACT-2993`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2993) | `Violated on the code`, at step 1 of “a late repayment reaches the next installment”: `fee2=1` | `Violated on the code`, at another case (“principal survives the later fee allocation”) | With [the fork's repair](https://github.com/sublang-ai/fineract/pull/3): `Rule proved, code validated`, **Passes** | **Detected** before the fix |
| C · `daily-close-2` | [2995](replay/FINERACT-2995.md) | [`guard-history/FINERACT-2995`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2995) | `Violated on the code`, at step 1 of “both queues drained”: completed, with a loan not worked, not advanced and locked | `Violated on the code`, at another case (FINERACT-3004) | With [`da0714fe5e`](https://github.com/apache/fineract/commit/da0714fe5e) merged: `Rule proved, code validated`, **Passes** | **Detected** before the fix, for partitions that overlap in one worker JVM |
| C · `daily-close-2` | [3004](replay/FINERACT-3004.md) | [`guard-history/FINERACT-2995`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2995), its later stages | `Violated on the code`, at step 1 of “recovery around a failure”. This stage is the After stage of 2995, not the parent of the fix. | `Rule proved, code validated`, **Passes** | none | **Detected** before the fix, with the item listener stubbed |
| U · `transfer-undo-2` | [2690](replay/FINERACT-2690.md) | [`guard-history/FINERACT-2690`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2690) | `Violated on the code`, at step 1 of “undo the second run”: both runs reversed | `Rule proved, code validated`, **Does not pass**: one forbidden case has no kept fault there | none | **Detected** before the fix |
| R2a · `command-retries-2` | [2304](replay/FINERACT-2304.md) | [`guard-history/FINERACT-2304`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2304) | `develop`'s guard: `Code differs from the model`, not forbidden by the rule. Model following the code: `Rule broken on the model`. Model keeping the rule at one step: `Violated on the code`, at step 2 of the added forbidden case “replay after failed save”. | Revised guard: `Rule proved, code validated`, **does not pass**: not approved | none | **Detected in part.** |
| R5 · `maker-checker-2` | [1977](replay/FINERACT-1977.md) | [`guard-history/FINERACT-1977-approved`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-1977-approved) | `Violated on the code`, at the held write, not the self-approval | `Code differs from the model`, at the resend route only, **does not pass** | none | **Detected in part**, with `develop`'s approved guard unchanged |

## Bad cases the guards printed

Each block is copied from the case report's before stage. Long lines are as the report has them.

**FINERACT-2993**, a late repayment of 3 on two installments of 1 principal and 1 fee:

```text
  1. pay amount=3 late=true
     the model gives principal1=1 fee1=1 principal2=1 fee2=0 addedPrincipal1=1 addedFee1=1 addedPrincipal2=1 addedFee2=0 principal=2 fee=1 excess=0 foreignLinks=false duplicateLinks=false
     the code gave   principal1=1 fee1=1 principal2=1 fee2=1 addedPrincipal1=1 addedFee1=1 addedPrincipal2=1 addedFee2=0 principal=2 fee=1 excess=0 foreignLinks=false duplicateLinks=false
```

Only `fee2` differs: the receipt and the installment are right, and the second link claims a fee nobody paid.

**FINERACT-2690**, undoing one of two runs of a standing instruction:

```text
  1. undo target=second shared=true sameDay=true descending=true
     the model gives reversed={second} withdrawals={second} deposits={second} reversedWithdrawals={second} reversedDeposits={second} extra=false intact=true
     the code gave   reversed={first, second} withdrawals={first, second} deposits={first, second} reversedWithdrawals={first, second} reversedDeposits={first, second} extra=false intact=true
```

The undo of the second run reversed the first run as well.

**FINERACT-3347**, overdraft interest of 7 on an account it overdraws by 5:

```text
  1. chargeOverdraftInterest accrual=true settlement=false amount=7 overdrawn=5
     the model gives overdraftControl=5 savingsControl=2 contra=5 contraAmount=-7
     the code gave   overdraftControl=0 savingsControl=0 contra=7 contraAmount=0
```

Neither control account received anything. The journal balances, so a total cannot see it.

**FINERACT-3030**, an early fixed deposit closure paid out in cash:

```text
  1. close interest=false
     the model gives payout=1 credit=0 other=false
     the code gave   payout=2 credit=0 other=false
```

The one payout has two complete posting sets, each balanced on its own.

**FINERACT-2957**, a manual posting for March 1 to 24 followed by the month-end job:

```text
  2. monthly
     the model gives creditDays1to24=1 creditDays25to31=1 creditDays1to31=0 debitDays1to31=0 other=0 balance=31 amountChanged=false
     the code gave   creditDays1to24=1 creditDays25to31=0 creditDays1to31=1 debitDays1to31=0 other=0 balance=55 amountChanged=false
```

The job posted the whole month beside the live manual posting, so 31 days of interest became 55.

**FINERACT-2995**, two partitions of one close running at the same time:

```text
  1. closeDay day=2026-10-06 fails=false skip=true reverse=false
     the model gives completed=true worked=true advanced=true unlocked=true
     the code gave   completed=true worked=false advanced=false unlocked=false
```

The close reported success while an assigned healthy loan had no work, kept its old date and stayed locked.

## What the replays found beyond the reported defect

- **2993.** After the upstream fix the guard stops at a late payment of 4, where the fee overwrites the principal on the second link. Upstream had not reported this when the fix merged. The first report already showed it as a failed case. See [what the repayment guard caught](implementations.md#what-the-repayment-guard-caught).
- **3347 and 2909.** Both trees still have the scheduled job's unsplit overdraft charge, [FINERACT-3393](https://issues.apache.org/jira/browse/FINERACT-3393), which neither fix touches. Both first reports show it as the failed case “accrued overdraft interest settled”. The 2909 tree also shows FINERACT-3347 next. See [the revalidation](revalidation.md).
- **2995.** After its fix the guard reports FINERACT-3004, still open at that revision, and passes once that fix is merged.
- **1449.** After its fix six steps show a duplicate January 3. The report traces it to the FINERACT-1450 follow-up `bc0b5c00bb`. Upstream [`ba1d0ce66c`](https://github.com/apache/fineract/commit/ba1d0ce66c) (FINERACT-1748) removes it. That it repairs this is inferred from the guard's inputs.
- **2855.** The printed violation at its before and after stages is FINERACT-2957, fixed 454 commits later.
- **3030.** Before and after the fix the scheduled job books no reversal for a correction to zero. The fork's later repairs address it.
- **1977.** The printed breach is a held write that commits while the change still waits. The same fix commit removes it.

## Rule stable, model moving

In 12 of the 13 replays the rule item, cases, translations, proofs and approval record are byte-identical to `develop` at every stage. For 1977 that is its `-approved` branch. Only 2304 changed them: its cases, translations and proofs. Its rule item and approval record stayed.

The bindings changed in these ways:

| Kind of change | Examples |
| --- | --- |
| Paths in `files` and `code` | The generator in `fineract-provider` (1449, 1450). `SavingsHelper` for the period helpers (2957, 2855). The transfer classes in `fineract-provider` (2690). Classes that do not exist yet are dropped (2993, 2909, 2995). |
| Stand-ins for what the older code calls | `LoanCharge` getters (2993). `saveAndFlush` and a notifier that refuses any call (2909). A `CrudRepository` and a `JobRepository` bean (2995). A repository flush that assigns IDs (3030). Each report says which of them run. |
| Older signatures | `batchUpdateJournalEntries(List, HashMap)` (3347, 2909). Older arities in the schedule build (1450). A ten-argument constructor (2304). |
| Kept faults | A fault that restores a defect the tree still has cannot apply and is left out. A fault that patches code the tree does not have is left out or re-anchored. Where it applies, the reverse of the upstream fix, or of part of it, is added as a fault after the fix. 3004 has none, and 2957 keeps the reader half only. |
| Added probes and mirrors | A mirror of the batch reader (2957), because `develop`'s binding does not reach the reader. Two probe sequences for the job's interest writer (2909), because the binding sends interest only through the processors. A guard test with a null GL account (2855). |
| Driver choices | A refused rebuild read as no schedule (1449). A business step stand-in given a transaction after a verifier found the first result rested on it (2995). |

In two cases the old code's step structure differs from the model.

**2304.** On `develop` the business write and the receipt commit together. At the parent of the fix they commit apart. `develop`'s guard reports `Code differs from the model` at step 1, `not forbidden by the rule`, and never reaches the retry. A model revised to follow the code gives `Rule broken on the model`. With one arm of each translation stated from the rule, the guard reports `Violated on the code` at the added forbidden case “replay after failed save”. The rule item is byte-identical, but the cases and the rule operators changed. Every report from then on says `Approval: not approved — changed: item command-retries-2`, so the guard passes at no stage. One agent drafted both translations.

**1977.** The first attempt, [`guard-history/FINERACT-1977`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-1977), revised a case, the three translations and a proof step so that a resend approves nothing. Its after stage reads `Rule proved, code validated`, and both its reports read `Approval: not approved`. A verifier found the revision was not needed. The redo on `develop`'s unchanged model gives the same before-stage breach with `Approval: approved`. After the fix it reports `Code differs from the model` for the resend route, which this revision does not have. It passes at no stage.

## Not reached

No branch exists for these. The assessments read the binding's `files`, `code` and events against the fix. No guard was run.

| Issue | Rule · guard | Why outside the declaration | Smallest extension |
| --- | --- | --- | --- |
| 752 | I · `interest-4` | The fix is in the entity `SavingsAccount` recalculation. The binding drives only the posting service and has no backdated event. | An event `backdated` after `manual`, with `SavingsAccount.java` in `files` and `code`. |
| 1659 | I · `interest-4` | The fixes are in `SavingsSchedularInterestPoster`. Calls are serial, so a stale snapshot cannot arise. | An event `staleJob` writing through the poster against a stand-in that checks the account version. |
| 1315, 1841, 2225 | J · `savings-journal-4` | All change loan code. The rule's posting sets are defined only for savings. | None within this rule. A sibling loan rule with events for branch transfer, chargeback and fee adjustment. |
| 3023 | J · `savings-journal-4` | The only closure event runs the early closure, never the maturity closure. | Widen `savings-journal-3` to maturity closure and add an event `mature`, with a posting set for a transfer payout. |
| 789 | G1 · `savings-journal-routing-3` | The wrong leg is on the loan product's books. The events are savings movements only. | None within this rule. A widened or sibling loan rule with an event such as `disburseToSavings`. |
| 2212 | G1 · `savings-journal-routing-3` | The fix is in a SQL join. The fixture supplies every GL mapping. | A scheduled `postInterest` whose GL ids come from the real query, against a database with a loan product of the same id. |
| 1652 | B · `savings-replay-2` | The declared histories have no interest, overdraft or withholding rows and no carried summary. The after stage would still differ for an unrelated reason. Stopped at assessment. | A parameter for posted interest and a stored summary before the refresh, or an overdraft variant. |
| 3196 | B · `savings-replay-2` | The fix is in the repository's locking. The event replays a complete in-memory history with no concurrent writer. | An event `concurrentCredit` on a persisted account with a real database. |
| 2990 | A · `loan-repayment-links-3` | The fix is in the HeavensFamily processor. Both events go through the RBI processor only. | Widen the rule's Where clause and add a `strategy` parameter. |
| 1854 | U · `transfer-undo-2` | The fix is in loan tranche undo. The event undoes savings transfers only. | A widened rule or a sibling loan item with an event `undoLastDisbursal`. |
| 2952 | U · `transfer-undo-2` | The driver stubs the savings platform service and the fixture excludes fees. | Parameters `fee` and `feeFirst`, an effect `reversedFees`, a reworded rule and new cases. |

Not replayed:

| Issue | Rule | What the reports say |
| --- | --- | --- |
| 1316 | S | Not examined on its own. The 1449 report says it shows at no stage there: its generator change predates every tree, and its main defect lies in the transaction processor, outside the effect the binding observes. |
| 753 | B | Not examined on its own. The 1652 assessment says the declared events could not show it: the histories never go below zero and interest replacement fails outright. |
| 1645 | B | Not examined on its own. The 1652 assessment says the fix is in the scheduler's data-object path, which the binding never drives. |

## Limits

- **Fixtures and stand-ins.** Every driver is a small fixture with stand-ins around selected code. No replay runs the whole system or, in most cases, a database. Each report lists what is real.
- **One printed violation per run.** Spex names the first violation only. Other defects of the same tree show as `Case failed` lines and counts, or not at all.
- **Before-stage kept-fault lines are not evidence.** Where the unfaulted tree already breaks the rule, each fault is “caught” at that breach and forbidden cases are credited to unrelated faults.
- **Model check and proofs at later stages.** Many later-stage reports came from runs without `--full` and take the model check and proofs from the check record.
- **Single runs.** The 1449 and 1450 reports say each stage was run once. Some stored reports name a revision “with changes” or one from before an amend.
- **Passing is rarer than detecting.** Six replays pass at no stage: 2909, 1449, 1450, 2690, 2304 and 1977.
- **Branches are local until pushed.** When this was checked, `git ls-remote` showed no `guard-history/*` branch on the remote. A branch link resolves only once the branch is pushed. The stage reports live on the branches under `docs/guard-replay/`.
- **Not a rate.** The 13 replays and 13 assessments cover 26 of the 29 agreed cases of a selected sample. They do not measure how often a guard would catch a defect.

## Spex issues met on the way

1. **A tree that already breaks the rule.** Spex credits every kept fault as caught at that same violation and credits forbidden cases to unrelated faults. It names only the first violation, so a second defect of the same tree stays out of sight. Seen in 2993, 3347, 2909, 2957, 2855, 3030, 1449, 1450, 2304 and 1977. A fix is in review as [sublang-ai/spex#482](https://github.com/sublang-ai/spex/pull/482). Run on the 1450 before stage, that build names "equality skips first date" as done by the code as it stands, where the released one printed only the FINERACT-1449 sequence.
2. **The check record's model digest covers the whole binding file.** A path-only edit therefore forces the model check and proofs to run again.
3. **A failing guard test prints only its last line.** In 2995 that hid which assertion failed.
4. **`Check record: written, commit …` is printed on a violated run.** The line records what was checked and approves nothing.
5. **One proof step needs TLAPM's `--stretch` on a loaded machine.** The [revalidation](revalidation.md) notes the same setting.

## Reproduce

Use the [guard prerequisites](../../guards/README.md) and TLAPM. Take the stage commit and the guard from the case report.

```sh
git worktree add ../replay-<issue> <stage commit>
cd ../replay-<issue>
npx @sublang/spex@8.0.0-beta.2 verify --full <guard>
```
