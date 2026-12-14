# FINERACT-2855 · the overdraft interest debit posted again on a rerun

| | |
| --- | --- |
| Rule | [I · monthly savings interest](../../../specs/packages/interest.md), guard `interest-4` |
| Defect | [FINERACT-2855](https://issues.apache.org/jira/browse/FINERACT-2855), “Savings duplicated overdraft interest transaction”. For an overdraft product without an interest receivable mapping, a second run of the job posted the month's overdraft interest again. |
| Upstream fix | [`5e09f47f22`](https://github.com/apache/fineract/commit/5e09f47f22) |
| Replay branch | [`guard-history/FINERACT-2855`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-2855), tip `2844f83e9d`, local and not pushed |
| Outcome | **Detected** before the fix, but not in the sequence Spex prints. The before and after stages print the same violation, which is another defect this tree still has ([FINERACT-2957](FINERACT-2957.md)). The 2855 breach shows as three `Case failed` lines, 9 forbidden steps and a failing guard test before the fix, and as none of the three lines, 1 forbidden step and a passing test after it. The guard passes at neither of those stages. It passes at a third stage, with the later fix of FINERACT-2957 merged, and there the reverse of the 2855 fix is caught at the 2855 sequence itself. Read the [limits](#limits-of-this-replay). |

## What the guard reported

Each stage is one commit on the replay branch with its full report beside it.

| Stage | Commit | Code under test | Result | Report |
| --- | --- | --- | --- | --- |
| Before | `82a8bdea24` | parent of the fix, `f1dcf6b1c6` | `Violated on the code` | `docs/guard-replay/FINERACT-2855/before.txt` |
| After | `1a6177072c` | with `5e09f47f22` merged (`f72aec74c9`) | `Violated on the code`, the FINERACT-2957 breach alone | `…/after.txt` |
| After FINERACT-2957 | `9c9d22de45` | with `f2607a37f9` merged (`09bb81d9f1`) | `Rule proved, code validated`, **Passes** | `…/after-FINERACT-2957.txt` |
| Null GL account | `2844f83e9d` | the same code, one more guard test and kept fault | `Rule proved, code validated`, **Passes** | `…/after-FINERACT-2957-null.txt` |

The third stage takes the upstream fix of the remaining violation, `f2607a37f9`, 454 commits after `5e09f47f22`.
It is merged, not cherry-picked, so the code under test there is the whole upstream tree at `f2607a37f9`; see the [limits](#limits-of-this-replay).
Two more files, `…/before-driver.txt` and `…/after-driver.txt`, are the binding driver's own output, not Spex output.

### Before the fix

The fixture's month earns 7 when positive and owes 5 when negative.
The permitted case “net correction” runs the job twice with negative earnings and then once with positive earnings.
The second run should leave the one debit of 5 as it is.

```text
On the code: 31 steps tested, each after a shortest sequence from a fresh start: 9 gave the model's effect, 9 an effect the rule forbids, 0 another effect, 13 not reached
  1 of 4 permitted cases went as their steps state
  the project's tests ran with the probes on: 2 sequences of records, each whole
  82 records in 43 sequences: 32 matched, 31 gave an effect the rule forbids, 0 not the model's, 19 not judged; the rule applied at 63; they reached 9 of the model's 31 steps
  Violated on the code — found at step 2 of the permitted case "manual then job"
    1. manual -> creditDays1to24=1 creditDays25to31=0 creditDays1to31=0 debitDays1to31=0 other=0 balance=24 amountChanged=false
    2. monthly
       the model gives creditDays1to24=1 creditDays25to31=1 creditDays1to31=0 debitDays1to31=0 other=0 balance=31 amountChanged=false
       the code gave   creditDays1to24=1 creditDays25to31=0 creditDays1to31=1 debitDays1to31=0 other=0 balance=55 amountChanged=false
       forbidden by the rule
  Case failed — case "manual then job", step 2, field creditDays25to31: stated 1, observed 0
  Case failed — case "manual then job", step 2, field creditDays1to31: stated 0, observed 1
  Case failed — case "manual then job", step 2, field balance: stated 31, observed 55
  Case failed — case "net correction", step 2, field debitDays1to31: stated 1, observed 2
  Case failed — case "net correction", step 2, field balance: stated -5, observed -10
  Case failed — case "separate components", step 3, field creditDays1to31: stated 1, observed 2
Result: Violated on the code
  the tests ended with status 1: Exception in thread "main" java.lang.AssertionError: Net correction left [-5, -5, -5]
```

**The printed sequence is not FINERACT-2855.**
The “manual then job” block and its three `Case failed` lines are the FINERACT-2957 defect, with the same numbers as [that replay's before stage](FINERACT-2957.md#before-the-fix).
Spex prints one violating sequence, and it chose this one.

The 2855 evidence is the last three `Case failed` lines, the counts and the failed test:

- **“net correction”, step 2.** The second negative run left two debits and a balance of −10 where one debit and −5 were stated. These are the numbers of the forbidden case “repeated debit” (`debitDays1to31: 2, balance: -10`). Spex does not name that case; the match is read from `guard.yaml`. It is the reported defect.
- **`InterestCorrectionTest`** fails with `Net correction left [-5, -5, -5]`, three live debits.
- **“separate components”, step 3.** With the receivable mapping, a month that earns and no longer owes left two credits where one was stated. The zero overdraft component is posted as an extra regular posting. The same fix repairs this.
- **9 of 31 steps** gave an effect the rule forbids, and 13 were not reached. The report does not list which. At least one of the 9 is the 2957 breach.

The driver transcript shows the two sequences step by step:

```text
#   net true false false
#   net true false false
#   net false false false
{"creditDays1to24":0,"creditDays25to31":0,"creditDays1to31":0,"debitDays1to31":1,"other":0,"balance":-5,"amountChanged":false}
{"creditDays1to24":0,"creditDays25to31":0,"creditDays1to31":0,"debitDays1to31":2,"other":0,"balance":-10,"amountChanged":false}
{"creditDays1to24":0,"creditDays25to31":0,"creditDays1to31":1,"debitDays1to31":2,"other":0,"balance":-3,"amountChanged":false}
# sequence:
#   split false true false
{"creditDays1to24":0,"creditDays25to31":0,"creditDays1to31":2,"debitDays1to31":0,"other":0,"balance":7,"amountChanged":false}
```

The third line also shows the obsolete debits left unreversed after the sign changed.
The last line has the numbers of the forbidden case “phantom component” (`creditDays1to31: 2, balance: 7`).

The cause in the code, at `f1dcf6b1c6`: `postInterest` used the typed lookup for every savings account that allows overdraft.
A product without the receivable mapping has one period whose overdraft flag is unset, so the lookup searched for a regular posting, missed the existing debit and posted again.
The fix uses the typed lookup only where the mapping exists (`postsTypedPeriods`) and suppresses a zero typed component (`hasInterestToPost`).

The before stage keeps three faults.
Its kept-fault and “reproduced by” lines are not evidence: each fault is “caught at step 2 of the permitted case "manual then job"”, the tree's own 2957 breach, and “repeated debit” and “phantom component” are “reproduced by kept faults no-reversal, stale-net, stale-split” only because the unpatched tree already shows them.
Its `Does not pass` line names the result and also “lost credit” and “offsetting errors”, each “reproduced by no kept fault”, since their faults cannot apply to this tree.

### After the upstream fix

```text
On the code: 31 steps tested, each after a shortest sequence from a fresh start: 29 gave the model's effect, 1 an effect the rule forbids, 0 another effect, 1 not reached
  3 of 4 permitted cases went as their steps state
  the project's tests ran with the probes on: 2 sequences of records, each whole
  82 records in 43 sequences: 76 matched, 4 gave an effect the rule forbids, 0 not the model's, 2 not judged; the rule applied at 80; they reached 29 of the model's 31 steps
```

The `Case failed` lines of “net correction” and “separate components” are gone, and there is no “tests ended” line: `InterestCorrectionTest` passes.
The driver now gives one debit and −5 after the second negative run, a credit of 7 with no debit after the correction, and one credit for the fresh split month (`…/after-driver.txt`).

The guard still does not pass.
The same “manual then job” block remains, with its three `Case failed` lines and nothing else:

```text
Does not pass — the result is Violated on the code
```

These counts equal those of the FINERACT-2957 replay's before stage.

Eight faults are kept.
The reverse of `5e09f47f22` on its two production files, kept as `typed-lookup-without-mapping`, restores the forbidden effects (header lines only; the indented per-fault lines between them are left out, here and below):

```text
Forbidden case "repeated debit": reproduced by kept faults typed-lookup-without-mapping, typed-net
Forbidden case "obsolete debit": reproduced by kept faults no-reversal, typed-lookup-without-mapping, typed-net
Forbidden case "phantom component": reproduced by kept faults post-zero, typed-lookup-without-mapping
```

“lost credit” is reproduced by `merge-components` and “offsetting errors” by `inflate-components`.
“overlap” is “reproduced by” all eight, because the base tree shows it.
Every “caught” line is again at step 2 of “manual then job”, the tree's own breach, so the catch lines do not tell the faults apart.

### After the FINERACT-2957 fix

`git cherry-pick -x f2607a37f9` does not apply to the after stage.
It conflicts in `SavingsAccountTransactionData.java`, which other commits changed in between, and in one integration test.
The fix is a descendant of `5e09f47f22`, so it was merged instead (`09bb81d9f1`), which applies without conflict.
The production and integration-test files of this stage are identical to `f2607a37f9`.

The binding needed no change for the newer tree.
Two kept faults of the [FINERACT-2957 replay](FINERACT-2957.md) apply again and are restored unchanged, `forget-cutoff` and `reader-drops-manual`, ten in all.

```text
  On the code: 31 steps tested, each after a shortest sequence from a fresh start: each gave the model's effect
    the 4 permitted cases went as their steps state
    the project's tests ran with the probes on: 2 sequences of records, each whole
    82 records in 43 sequences: 82 matched, 0 not judged; the rule applied at 82; they reached 31 of the model's 31 steps
  Result: Rule proved, code validated
```

The report ends with `Passes` and `1 of 1 guards pass.`
It came from `verify --full`, so the model check and the proofs ran again: `Proofs: accepted`.
The “manual then job” block is gone.

With no breach left in the tree, each kept fault is caught at its own step.
The reverse of `5e09f47f22` is now caught at the FINERACT-2855 sequence, the second run with negative earnings:

```text
  Kept fault typed-lookup-without-mapping: caught at step 2 of the permitted case "net correction"
    1. net negative=true -> creditDays1to24=0 creditDays25to31=0 creditDays1to31=0 debitDays1to31=1 other=0 balance=-5 amountChanged=false
    2. net negative=true
       the model gives creditDays1to24=0 creditDays25to31=0 creditDays1to31=0 debitDays1to31=1 other=0 balance=-5 amountChanged=false
       the code gave   creditDays1to24=0 creditDays25to31=0 creditDays1to31=0 debitDays1to31=2 other=0 balance=-10 amountChanged=false
       forbidden by the rule
```

This is the block the before stage could not print.
It is printed for the fix reversed on a tree 454 commits later, not for the tree before the fix.

The forbidden cases are reproduced only by faults that cause them:

```text
  Forbidden case "overlap": reproduced by kept faults forget-cutoff, reader-drops-manual
  Forbidden case "repeated debit": reproduced by kept faults typed-lookup-without-mapping, typed-net
  Forbidden case "obsolete debit": reproduced by kept faults no-reversal, typed-lookup-without-mapping, typed-net
  Forbidden case "lost credit": reproduced by kept fault merge-components
  Forbidden case "phantom component": reproduced by kept faults post-zero, typed-lookup-without-mapping
  Forbidden case "offsetting errors": reproduced by kept fault inflate-components
```

`forget-cutoff` and `reader-drops-manual` are caught at step 2 of “manual then job”, `typed-net` at step 2 of “net correction”, `post-zero` at step 3 of “separate components”.

### A null GL account

The fix also makes a null receivable GL account mean no mapping.
The driver supplies only 0 or an id, so the first three stages do not exercise that.
The last commit adds a guard test, `repeatNetDebitWithNullGlAccount`: an overdraft product whose GL account is null runs the job twice with negative earnings and must keep one debit of 5.
It also adds a kept fault, `null-gl-account-mapped`, which changes only `SavingsAccountData.hasInterestReceivableMapping` to read null as a mapping, as `!MathUtil.isZero(null)` did before the fix.

```text
  Not run again: the model check and the proofs, as the check record holds them.
  On the code: 31 steps tested, each after a shortest sequence from a fresh start: each gave the model's effect
    the 4 permitted cases went as their steps state
    the project's tests ran with the probes on: 3 sequences of records, each whole
    84 records in 44 sequences: 84 matched, 0 not judged; the rule applied at 84; they reached 31 of the model's 31 steps
  Result: Rule proved, code validated
```

The guard passes with eleven kept faults.
The new fault escapes every driver sequence and is caught by the test's records:

```text
  Kept fault null-gl-account-mapped: caught at record 2 of the sequence "repeatNetDebitWithNullGlAccount" (45248.jsonl, seq "3")
    1. net negative=true -> creditDays1to24=0 creditDays25to31=0 creditDays1to31=0 debitDays1to31=1 other=0 balance=-5 amountChanged=false
    2. net negative=true
       the model gives creditDays1to24=0 creditDays25to31=0 creditDays1to31=0 debitDays1to31=1 other=0 balance=-5 amountChanged=false
       the code gave   creditDays1to24=0 creditDays25to31=0 creditDays1to31=0 debitDays1to31=2 other=0 balance=-10 amountChanged=false
       forbidden by the rule
```

“repeated debit” is then “reproduced by kept faults null-gl-account-mapped, typed-lookup-without-mapping, typed-net”.
On the tree before the fix a null and a 0 behave alike, since the typed lookup was used for every overdraft product, so this test does not separate the two there.

### An independent check

A verifier reran both revisions with `develop`'s binding and the least adaptation that compiles, without the reader reload.
It got the same result, the same `On the code` counts and the same three 2855 `Case failed` lines before the fix, and none of them after.
Only the unrelated printed block differed: step 2 of “manual then job” gave `creditDays1to31=0 … other=2 balance=55`, the other half of FINERACT-2957.
Those reports are not on the branch.

On the fixed tree its direct driver runs separated the two halves of the fix:

| Tree | net negative, negative, positive | fresh split, earns and not owes | `InterestCorrectionTest` |
| --- | --- | --- | --- |
| Fixed | debit 1 / −5, debit 1 / −5, credit 1, debit 0 / 7 | credit 1, balance 7 | passes |
| Fixed with `typed-net` | debit 1 / −5, debit 2 / −10, credit 1, debit 2 / −3 | credit 1 | `Net correction left [-5, -5, -5]` |
| Fixed with `post-zero` | as fixed | credit 2, balance 7 | `Split correction left [-5, 7, 7]` |

So “repeated debit” follows from the lookup condition and “phantom component” from `hasInterestToPost`.

## What stayed and what changed

The rule, its cases, the three translations, their proofs and the approval record are byte-identical to `develop`.
This diff is empty at `82a8bdea24`, `1a6177072c`, `9c9d22de45` and `2844f83e9d`:

```sh
git diff develop guard-history/FINERACT-2855 -- specs/packages/interest.md \
  guards/interest-4/{approval.json,guard.yaml,translations,proofs}
```

All four reports say `Approval: approved`.
No production or integration-test file differs from `f1dcf6b1c6` in the before commit, from `5e09f47f22` in the after commit or from `f2607a37f9` in the last two.
`guards/interest-4/checked.json` differs, as the code and the generated model text do.

The binding is the one the FINERACT-2957 replay adapted (`fe51afd423`), with the batch-reader reload and the period helpers from `SavingsHelper`, not `develop`'s.
Its `values` and `events` are unchanged.
Further changes follow the older tree:

- **Before.** `Build.java` no longer requires `newPostingTransaction`, which the fix introduces. The fixture gains `MathUtil.isZero(Long)`, copied from the source, and `getGlAccountIdForInterestReceivable()`, 0 without the mapping, as the job's row mapper reads it with `rs.getLong`, and 7 for the split product. Its own stand-in `hasInterestReceivableMapping()` becomes `splits()`.
- **After.** `Build.java` copies `newPostingTransaction` and the real `SavingsAccountData.hasInterestReceivableMapping` where the source has them (`ifPresent`), so the reverse-of-fix fault's tree still builds. The fixture holds the id in a field that the real method reads. `SavingsAccountData.java` joins `files` and `code`.
- **After FINERACT-2957.** No change to `Build.java`, the fixture or `binding.yaml`. The binding differs from the FINERACT-2957 replay's after-stage binding (`58156f0d22`) only in what the two stages above added. The review note gains that replay's sentence on period-end dating.
- **Null GL account.** The fixture's account and the probe take the GL account as a constructor argument, and `InterestCorrectionTest` gains the one sequence. `binding.yaml` is unchanged.
- **Faults.** `typed-net`, `post-zero`, `merge-components` and `inflate-components` cannot apply before the fix: the first two restore defects the tree still has, and all four change lines the fix introduces. The before stage keeps `no-reversal`, `stale-net` and `stale-split`. The after stage restores the four unchanged and adds `typed-lookup-without-mapping`, eight in all; the seven shared with `develop` are identical to `develop`'s. `forget-cutoff` is absent at both stages, as in the FINERACT-2957 replay's before stage. The third stage restores it, identical to `develop`'s, and adds `reader-drops-manual`, identical to the FINERACT-2957 replay's at `58156f0d22`, ten in all. The last commit adds `null-gl-account-mapped`, which exists on no other branch.

## Limits of this replay

- **Spex never prints the 2855 sequence for the tree before the fix.** The before and after stages both print “manual then job”, step 2, which is FINERACT-2957. The detection rests on the `Case failed` lines of “net correction” step 2 and “separate components” step 3, the forbidden steps going from 9 to 1, the failing guard test, and the reverse-of-fix fault reproducing “repeated debit”, “obsolete debit” and “phantom component” after the fix. That the before-stage numbers equal “repeated debit” is read from the cases, not stated by Spex.
- **The guard passes only on a much later tree.** The result is `Violated on the code` before and after the fix, and the detection is still a difference between those two violated reports. The passing stage is not the after stage with one commit picked: `f2607a37f9` does not cherry-pick, so it is merged and brings 454 upstream commits. What passes is upstream at `f2607a37f9` under this binding. It shows that nothing else in the rule's reach was broken there, and that the reverse of the 2855 fix is caught at the 2855 sequence on that tree.
- **The printed 2855 block is for a kept fault.** The third stage prints “net correction”, step 2, for `typed-lookup-without-mapping` applied to a copy of the `f2607a37f9` tree. Spex still prints no such block for the tree before the fix.
- **Kept-fault lines of the first two stages are not evidence.** Every “reproduced by” line of the before stage reports what the unpatched tree already shows. Every “caught” line, at both stages, is the base tree's own 2957 breach. Only the kept-fault lines of the last two stages tell the faults apart.
- **The null half of the fix is exercised only by a guard test.** The driver supplies only 0 or 7 for the receivable account id. The last commit's test supplies null, and its kept fault was written for this replay, not taken from `develop` or from the fix's reverse. The job's row mapper reads the id with `rs.getLong` and never gives null, so the test supplies a value the job's own reader does not. It was run only on the `f2607a37f9` tree. Before the fix a null and a 0 gave the same repeated debit, so the test would not have told them apart there.
- **Only part of the path is real code.** Earnings are supplied by the fixture, and the account, `PostingPeriod`, `Money` and transaction types are stand-ins. The real code is the copied service methods, the `SavingsHelper` period helpers, the reader factory and the mapper's manual expression. The JDBC reader, the writer and the database of the upstream integration test are not run.
- **Not `develop`'s binding.** It is the 2957 replay's, with a real `hasInterestReceivableMapping` and one more `code` file after the fix, slightly more than `develop` checks. That holds at the passing stages too. A nearly unadapted `develop` binding gives the same result and counts, with a different unrelated printed block.
- **`ifPresent` is silent.** A later rename of `newPostingTransaction` would not fail the build step itself.
- **Before-stage counts are unexplained.** The report does not say which 9 steps were forbidden or which 13 were not reached, nor why. Presumably the unreached steps lie behind a forbidden one.
- **One sentence of the before commit's body is inaccurate.** “The split product posts a zero component twice” should read: the split product posts its zero overdraft component as an extra regular posting (`creditDays1to31` 2 with balance 7, the forbidden case “phantom component”).
- **Stored reports differ in kind.** `after.txt` and `after-FINERACT-2957-null.txt` came from runs without `--full`; the latter takes the model check and the proofs from the check record. `before.txt` and `after-FINERACT-2957.txt` came from `verify --full`.
- **Trailer.** The replay commits end with `Co-Authored-By: Claude Fable 5.2`, where the sibling branches' brief named another model.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-2855 82a8bdea24
cd ../replay-2855
npx @sublang/spex@8.0.0-beta.2 verify --full interest-4
```

Repeat at `1a6177072c`, `9c9d22de45` and `2844f83e9d` for the later stages.
The stored `after.txt` came from a run without `--full`; the proofs ran again there because the binding changed.
The first two runs exit with status 1 and the last two with status 0.
