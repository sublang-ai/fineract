# FINERACT-3030 · a closure payout booked twice

| | |
| --- | --- |
| Rule | [J · savings journal](../../../specs/packages/savings-journal.md), guard `savings-journal-4` |
| Defect | [FINERACT-3030](https://issues.apache.org/jira/browse/FINERACT-3030), Major. An early fixed deposit closure booked the same payout inside the withdrawal and again outside. |
| Upstream fix | [`777b144813`](https://github.com/apache/fineract/commit/777b144813) |
| Replay branch | [`guard-history/FINERACT-3030`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-3030) |
| Outcome | **Detected** before the fix, for the cash payout of an early fixed deposit closure, with the [limits below](#limits-of-this-replay). After it the closure matches the model, and the guard still reports a separate defect in the scheduled interest job that upstream had not fixed. It passes after the fork's repairs. |

## What the guard reported

Each stage is one commit on the replay branch with its full report beside it.

| Stage | Commit | Code under test | Result | Report |
| --- | --- | --- | --- | --- |
| Before | `a63fad0aac` | parent of the fix | `Violated on the code` | `docs/guard-replay/FINERACT-3030/before.txt` |
| After | `8951f889fc` | with `777b144813` merged | `Violated on the code`, in another writer | `…/after.txt` |
| Repaired | `f8e14676b6` | with the fork's repairs `6a92712050`, `54dc1cd1a4` and `21ef1e35c1` and their test `cc6ddb992f` picked | `Rule proved, code validated`, **Passes** | `…/after-repair.txt` |

The picks are the four commits before `78b6bb2020` (`e8bd61b9f5`, `cf6ff6f0b5`, `c68d3b7a5a` and `05e181329e`), which holds the binding and kept faults of the Repaired stage. `f8e14676b6` on top of it changes only the fixture, so that all three stages run the same repository stub, and holds the report of that run.

### Before the fix

A fixed deposit under cash accounting is closed early, without fees, and pays its balance out in cash. The closure should add one posting set for the payout.

```text
Violated on the code — found at step 1 of the permitted case "cash closure"
  1. close interest=false
     the model gives payout=1 credit=0 other=false
     the code gave   payout=2 credit=0 other=false
     forbidden by the rule
Case failed — case "cash closure", step 1, field payout: stated 1, observed 2
Case failed — case "closing interest", step 1, field payout: stated 1, observed 2
Case failed — case "closing interest", step 1, field credit: stated 1, observed 2
```

The only differing field is `payout`. It counts the complete posting sets saved for the one payout across all writers. The nested withdrawal books the payout, and the outer closure books the same transaction again. Each set balances on its own, so a debit-equals-credit check cannot see it, and the count across writers does. That is the reported defect.

This `payout=2` does not depend on how the binding was adapted. An independent check ran `develop`'s fixture at this commit, changed only to compile, and Spex printed the same block: step 1 of “cash closure”, `payout=2 credit=0 other=false`, and `Case failed — case "cash closure", step 1, field payout: stated 1, observed 2`. The withdrawal is saved and flushed directly, booked by the nested writer, and absent from the outer closure's list of known transactions.

The `credit=2` of “closing interest” is weaker evidence. It says the closing interest is booked twice as well, and it rests on a stand-in for the database, see the [limits](#limits-of-this-replay).

Of the model's 10 steps, 8 matched and 2 gave a forbidden effect. Of the 29 records, 19 matched and 10 gave a forbidden effect. 4 of the 6 permitted cases went as stated.

This stage also carries a second violation that is not FINERACT-3030, and one more thing keeps it from passing:

- The project's tests ended with status 1, `Incorrect scheduled interest reversal`. This tree's scheduled job books no reversal for a correction to zero (`scheduledCorrectionRegular`, `regular=0`), and its records are among the 10 forbidden ones. The fork's later repairs address it, and `777b144813` does not.
- The forbidden cases “missing payout” and “forgotten interest” are reproduced by no kept fault. `swallow-interest` changes a method this tree does not have yet. `skip-nested` applies, but the outer closure still books the payout, so it does not give the case's effect.

### After the upstream fix

All 10 steps give the model's effect and the 6 permitted cases go as stated. The reverse of `777b144813`, kept as the fault `duplicate-closure-payout`, is caught at the same step as the first report, with `payout=2`. It reproduces the forbidden case “two balanced payouts”, as does the older fault `double-payout`. All 10 kept faults are caught and every forbidden case is reproduced, though the report also names every fault for “lost reversal”, which this tree shows without any fault.

The guard still does not pass. Of the 29 records, 26 match and 3 give a forbidden effect, all from the scheduled interest tests:

```text
Violated on the code — found at record 1 of the sequence "scheduledCorrectionRegular" (22852.jsonl, seq "1")
  1. reconcile split=false stage=2
     the model gives regular=1 debt=0 remainder=0 other=false
     the code gave   regular=0 debt=0 remainder=0 other=false
     forbidden by the rule
```

The scheduled job corrects posted interest to zero and adds no reversing rows for the entry it booked earlier. The tests still end with status 1. This is the second half of the same rule, the rows due for a previously booked movement, in a writer that `777b144813` does not touch. The first report already showed it as the failed test run beside the 3030 breach.

### After the repair

With the four fork commits picked, all 10 steps and all 29 records match, the 6 permitted cases go as stated and all 13 kept faults are caught. Every forbidden case is reproduced by a kept fault. The historical defect stays in the guard as the fault `duplicate-closure-payout`, applied to a copy. It is caught with `payout=2`:

```text
Kept fault duplicate-closure-payout: caught at step 1 of the permitted case "cash closure"
  1. close interest=false
     the model gives payout=1 credit=0 other=false
     the code gave   payout=2 credit=0 other=false
     forbidden by the rule
…
Forbidden case "two balanced payouts": reproduced by kept faults double-payout, duplicate-closure-payout
```

Run directly with that fault, the closure with interest gives `payout=2 credit=2`. With `develop`'s fixture the same fault threw in the fixture's own `Map.of` on that closure, and the report at `78b6bb2020` named only `double-payout` for the case. That is why `f8e14676b6` keeps the cascading fixture.

The test commit `78b6bb2020` changes one production line that no pick carries. At line 439 of `SavingsSchedularInterestPoster.java` the local `savingsAccountTransactionMap` is declared `HashMap` where the picks say `Map`. Two methods of this revision still take `HashMap`, because the FINERACT-3104 cleanup that widened them to `Map` is not picked. The object is the same `new HashMap<>()`, so behavior does not change. The pick before it, `05e181329e`, probably does not compile on its own for the same reason. The rest of the tree stays at the fix's revision. The code the rule depends on therefore lacks later upstream changes of `develop`, among them the overdraft interest booking of FINERACT-3347.

## What stayed and what changed

The rule, its cases, both translations, their proofs and the approval record are byte-identical to `develop`:

```sh
git diff develop guard-history/FINERACT-3030 -- specs/packages/savings-journal.md \
  guards/savings-journal-4/{approval.json,guard.yaml,translations,proofs}
```

The branch carries only this guard, so the other spec packages and guards of `develop` are absent from it.

Only the binding follows the older tree, in `guards/bindings/savings-journal/Journal.java.in`:

- Before the fix `handleClosureWithdrawal` did not exist, so the fixture drops its placeholder. The After stage restores it.
- The scheduled job had no `isNewPosting`, `isNewlyReversedInterest` or `addJournalEntryReversalsForInterest` until the fork's repairs. The first two stages drop their placeholders.
- That older job reads `getAccountDebit` and `getAccountCredit` for overdraft charges. The fixture stubs both to fail if called. It posts no overdraft charge, so neither runs.
- A flush of the fixture repository assigns IDs to every new transaction of a managed account, as a JPA flush cascades. All three stages carry this change. It is needed only so that the closure with interest can run before the fix: with `develop`'s repository stub the fixture throws in its own `Map.of` on a transaction without an ID. The cash closure's `payout=2` is the same with either stub.
- A fault that changes code the tree does not have cannot apply. Each stage keeps only the faults that apply to it: 7 before, 10 after, 13 repaired.

At the Repaired stage the binding differs from `develop` only by that cascading flush. The guard folder differs only by the added fault `duplicate-closure-payout.patch` and the code digest in `checked.json`.

## Limits of this replay

An independent verifier tried to refute the replay and found that it holds with these limits:

1. **The doubled interest is inferred.** `credit=2` comes from the fixture's stand-in for a JPA flush, which gives the unflushed interest transaction its ID inside the nested withdrawal. The mapping supports it (`SavingsAccount.transactions` cascades `ALL`, and `saveAndFlush` in the nested withdrawal is the only flush on the path), and the fix's own comment says “an unflushed transaction has none”. No run against a real database confirmed it, and the upstream regression test does not say whether interest was doubled.
2. **The cash payout does not need that stand-in.** `develop`'s fixture, changed only to compile, gives the identical `payout=2` violation at `a63fad0aac`, as quoted above.
3. **`develop`'s fixture cannot run the closure with interest before the fix.** It throws a `NullPointerException` in its own `Map.of`, and Spex then reports `a failing binding: close threw` and tests 0 of 10 steps. Production `toMapData` uses a `LinkedHashMap`, so the crash is the fixture's.
4. **The fixture is not `develop`'s at any stage.** The first version of the Repaired stage, `78b6bb2020`, used `develop`'s fixture, and there the reverse of the fix was caught only on the cash closure. `f8e14676b6` replaces it. The repaired code gives the same results with either fixture.
5. **The Before stage has a second, unrelated violation**, the scheduled interest reversal above. Because the base tree already breaks the rule, its kept-fault lines are not evidence. `drop-remainder`, `first-reversal-only` and `skip-reversal` are “caught” at the tree's own cash closure and named for “two balanced payouts”, which the tree shows without them.
6. **The driver is narrower than the fix.** It reaches only the early fixed deposit closure paid out in cash. `777b144813` changes six call sites, among them maturity, reinvestment and recurring deposit closures, and the guard reaches none of the others.
7. **A production line changes inside a test commit**, the `HashMap` declaration in `78b6bb2020` described above.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-3030 a63fad0aac
cd ../replay-3030
npx @sublang/spex@8.0.0-beta.2 verify --full savings-journal-4
```

Repeat at `8951f889fc` and `f8e14676b6` for the later stages. The After and Repaired reports were taken without `--full`, so they take the model check and the proofs from the check record.
