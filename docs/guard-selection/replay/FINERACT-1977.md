# FINERACT-1977 · a maker who approved their own change

| | |
| --- | --- |
| Rule | [R5 · maker and checker](../../../specs/packages/maker-checker.md), guard `maker-checker-2` |
| Defect | [FINERACT-1977](https://issues.apache.org/jira/browse/FINERACT-1977), “4-eye-principle, maker-checker permission”. A maker holding the task's checker permission could approve their own pending change. |
| Upstream fix | [`16eac933d6`](https://github.com/apache/fineract/commit/16eac933d6) |
| Replay branch | [`guard-history/FINERACT-1977-approved`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-1977-approved) |
| Outcome | **Detected in part**, with `develop`'s approved guard unchanged. Before the fix the guard reports `Violated on the code`, but the sequence it prints is the held write of an unapproved change, another defect the same commit removes. The self-approval the issue names is observed there only as failed case fields and is never judged as a breach on pre-fix code. It is shown as a breach only after the fix, by the kept fault that reverses the fix's comparison. After the fix the breach is gone and the result is `Code differs from the model`, for a resend route this revision does not have, and one forbidden case is reproduced by no kept fault. The guard passes at no stage. Read the [limits](#limits-of-this-replay). |

## What the guard reported

Each stage is one commit on the replay branch with its full report beside it. Both runs were `spex verify --full`.

| Stage | Commit | Code under test | Result | Report |
| --- | --- | --- | --- | --- |
| Before | `d17202c0d3` | parent of the fix, `2fe1b0e7d3` | `Violated on the code`, at the held write, not the self-approval | `docs/guard-replay/FINERACT-1977/before.txt` |
| After | `7f9aa48f0a` | with `16eac933d6` merged (`ead687ff79`) | `Code differs from the model`, at the resend route only, **does not pass** | `…/after.txt` |

There is no repair stage. Both reports read `Approval: approved` and `Proofs: accepted`, and both end `0 of 1 guards pass.`

A third file, `…/before-self-approval-driver.txt`, is not a Spex report. It holds the self-approval sequence driven by hand on the pre-fix build.

### Before the fix

Ana, without the checker super-user permission, submits a change to a task that requires approval. Its write should be rolled back while the change waits.

```text
On the code: 196 steps tested, each after a shortest sequence from a fresh start: 0 gave the model's effect, 2 an effect the rule forbids, 2 another effect, 192 not reached
  5 of 10 permitted cases went as their steps state
  the project's tests ran with the probes on: 1 sequence of records, whole
  484 records in 213 sequences: 0 matched, 146 gave an effect the rule forbids, 67 not the model's, 271 not judged; the rule applied at 213; they reached 0 of the model's 196 steps
  Violated on the code — found at step 1 of the permitted case "a maker's change waits"
    1. submit maker=ana superUser=false
       the model gives refused=false dispatched=true applied=false state=awaiting checker=none
       the code gave   refused=false dispatched=true applied=true state=awaiting checker=none
       forbidden by the rule
  Code differs from the model — found at step 1 of this sequence
    1. submit maker=ana superUser=true
       the model gives refused=false dispatched=true applied=true state=processed checker=ana
       the code gave   refused=false dispatched=true applied=true state=awaiting checker=none
       not forbidden by the rule
  Case failed — case "a maker's change waits", step 1, field applied: stated false, observed true
  Case failed — case "a colleague releases it by sending it again", step 2, field refused: stated false, observed true
  Case failed — case "a colleague releases it by sending it again", step 2, field dispatched: stated true, observed false
  Case failed — case "a colleague releases it by sending it again", step 2, field state: stated processed, observed awaiting
  Case failed — case "a colleague releases it by sending it again", step 2, field checker: stated ben, observed none
  Case failed — case "the maker is refused", step 2, field refused: stated true, observed false
  Case failed — case "the maker is refused", step 2, field dispatched: stated false, observed true
  Case failed — case "the maker is refused", step 2, field applied: stated false, observed true
  Case failed — case "the maker is refused", step 2, field state: stated awaiting, observed processed
  Case failed — case "the maker is refused", step 2, field checker: stated none, observed ana
  Case failed — case "a colleague releases it after the maker is refused", step 2, field refused: stated true, observed false
  Case failed — case "a super-user's change never waits", step 1, field state: stated processed, observed awaiting
  Case failed — case "a super-user's change never waits", step 1, field checker: stated ana, observed none
Result: Violated on the code
  the tests ended with status 1: Exception in thread "main" java.lang.AssertionError: {superUser=false, maker=ana} gave {refused=false, dispatched=true, applied=true, state=awaiting, checker=null}
```

Four things are in this report, and only the first is a judged breach.

**The printed breach is the held write of an unapproved change, not the self-approval.** The only differing field is `applied`. The row waits for approval and the write is already committed. It is the forbidden case “a maker's change takes effect when submitted”. At `2fe1b0e7d3`, `SynchronousCommandProcessingService.executeCommand` carries `@Retry` and no `@Transactional` and calls the handler directly. Its caller `logCommandSource` is not transactional either. `UpdateClientCommandHandler.processCommand` is `@Transactional`, so its write commits when it returns. The exception meant to roll it back is thrown afterwards and rolls nothing back, and the retry fallback then saves the row as awaiting. The fix moves the handler call into the new `CommandSourceService.processCommand`, which is `@Transactional` and throws inside the transaction. The fix's own `MakercheckerTest` asserts this with `assertNull(withdrawalId, "Withdrawal performed on the server")`. So this is a real defect at this revision and the same commit, `16eac933d6`, removes it. It is not the defect the issue title names.

**The self-approval is observed but not judged.** The five `Case failed` lines of “the maker is refused” show Ana's own approval accepted and recorded with `checker=ana`. Spex stops judging a sequence at its first unmatched record, and step 1 already broke the rule, so nothing here says `forbidden by the rule` about step 2. By the rule's own While clause the change is also already committed by then. The hand-driven file shows the same sequence on the same build:

```text
> {"event":"submit","maker":"ana","superUser":false}
{"refused":false,"dispatched":true,"applied":true,"state":"awaiting","checker":null,"outcome":"returned"}
> {"event":"approve","approver":"ana","resend":false,"taskChecker":true,"superUser":false,"sameMaker":false}
{"refused":false,"dispatched":true,"applied":true,"state":"processed","checker":"ana","outcome":"returned"}
```

**The super-user difference is not a breach.** The fix also introduced the super-user exception. Before it a super-user's change waits like any other, and the report says `not forbidden by the rule`.

**The failed resend case is not a breach.** “a colleague releases it by sending it again” states what `develop` does. This revision has no route that approves through a resend, before or after the fix, and refuses Ben's resend.

The model has 7 states and 196 steps, and the rule applied at 68. The proof system accepted the proofs. Of the 196 steps, 192 were not reached, since every sequence starts with a submission that already differs. This stage keeps no fault, so all six forbidden cases read `reproduced by no kept fault`. That is not evidence either way.

### After the upstream fix

```text
On the code: 196 steps tested, each after a shortest sequence from a fresh start: 174 gave the model's effect, 0 an effect the rule forbids, 22 another effect, 0 not reached
  9 of 10 permitted cases went as their steps state
  the project's tests ran with the probes on: 1 sequence of records, whole
  491 records in 213 sequences: 465 matched, 0 gave an effect the rule forbids, 24 not the model's, 2 not judged; the rule applied at 360; they reached 174 of the model's 196 steps
  Code differs from the model — found at step 2 of this sequence
    1. submit maker=ana superUser=false -> refused=false dispatched=true applied=false state=awaiting checker=none
    2. approve approver=ana resend=true taskChecker=true superUser=false sameMaker=true
       the model gives refused=false dispatched=true applied=true state=processed checker=ana
       the code gave   refused=true dispatched=false applied=false state=awaiting checker=none
       not forbidden by the rule
  Case failed — case "a colleague releases it by sending it again", step 2, field refused: stated false, observed true
  Case failed — case "a colleague releases it by sending it again", step 2, field dispatched: stated true, observed false
  Case failed — case "a colleague releases it by sending it again", step 2, field applied: stated true, observed false
  Case failed — case "a colleague releases it by sending it again", step 2, field state: stated processed, observed awaiting
  Case failed — case "a colleague releases it by sending it again", step 2, field checker: stated ben, observed none
Result: Code differs from the model
```

The before stage's breach is gone, and no step and no record gives an effect the rule forbids. What remains is the resend route. `develop` approves a waiting change when a qualified user sends it again. This revision refuses a sender without the task permission, which the driver's approver never holds, so the code refuses where the model releases. The printed sequence and the one failed case are both resends. The 22 differing steps are not listed in the report. That they are all resends rests on the older branch: with a model changed in that one point alone, the same code matched all 196 steps.

All five kept faults are caught. Two of them are the two defects the fix removed.

`same-maker-approves` removes exactly the `Objects.equals(appUser.getId(), maker.getId())` throw the fix added. This is the only place the self-approval appears as a rule breach with its sequence, and it is on fixed code with the fix's comparison reversed:

```text
Kept fault same-maker-approves: caught at step 2 of the permitted case "the maker is refused"
  1. submit maker=ana superUser=false -> refused=false dispatched=true applied=false state=awaiting checker=none
  2. approve approver=ana resend=false taskChecker=true superUser=false sameMaker=false
     the model gives refused=true dispatched=false applied=false state=awaiting checker=none
     the code gave   refused=false dispatched=true applied=true state=processed checker=ana
     forbidden by the rule
```

`held-write-not-rolled-back` removes exactly `@Transactional` from `CommandSourceService.processCommand` and gives the before stage's effect:

```text
Kept fault held-write-not-rolled-back: caught at step 1 of the permitted case "a maker's change waits"
  1. submit maker=ana superUser=false
     the model gives refused=false dispatched=true applied=false state=awaiting checker=none
     the code gave   refused=false dispatched=true applied=true state=awaiting checker=none
     forbidden by the rule
```

The two defects are separable: each fault is caught alone, at a different step.

The forbidden cases are reproduced as follows:

- “the maker releases their own change” and “the maker's own approval records it as processed” by `same-maker-approves`;
- “a colleague without checker permission releases it” and “the setting excuses a maker without checker permission” by `checker-permission-unchecked`;
- “a maker's change takes effect when submitted” by `held-write-not-rolled-back` and `submission-not-held`;
- “the maker releases it by sending it again” by **no kept fault**. This revision has no resend route for a fault to break.

`boxed-maker-id` is caught at record 3 of the probe test `DetachedApprovalTest.reauthenticateAcrossRefusals`.

The report ends:

```text
Does not pass — the result is Code differs from the model; forbidden case "the maker releases it by sending it again" reproduced by no kept fault
```

Both blocks have one cause: `develop`'s approved model describes approval through a resend, which was added after this revision. Nothing in this history removes them.

## What stayed and what changed

The guard's spec package, approval record, `guard.yaml`, translations and proofs are byte-identical to `develop`. This prints nothing, and nothing again with `d17202c0d3` or `7f9aa48f0a` in place of the branch name:

```sh
git diff --stat develop guard-history/FINERACT-1977-approved -- specs/packages/maker-checker.md \
  guards/maker-checker-2/{approval.json,guard.yaml,translations,proofs}
```

- **Rule, cases, translations, proofs, approval.** Unchanged, so both reports read `Approval: approved`. `spex approve` was not run.
- **Declaration** (`binding.yaml`). `values` and `events` are unchanged. `files` drops five paths this tree does not have and names the held-change exception of each stage.
- **Kept faults.** The before stage keeps none: two of `develop`'s five restore defects this tree still has, two patch code it does not have, and `checker-permission-unchecked` was not cut again for this tree, which makes that check in another form. The after stage keeps `develop`'s five, cut again against this revision's lines. `held-write-not-rolled-back` names `processCommand` in place of `processCommandAndSaveResult`.
- **Harness** (`Build.java`, `Driver.java`, `Store.java`, `Tx.java`, `stubs.txt`). It builds both sides of the fix: whichever held-change exception exists, the `@Retry` fallback, `REQUIRES_NEW` run as `REQUIRED` with a stop if a transaction is active, constructors wired by type, exceptions classified by name, `checker` read by reflection, `@Version` checked only where the entity has it. The driver's handler is `develop`'s. An independent verifier read the harness on the older branch, which differs from this one only in the driver's handler, and found nothing that reports what the model expects.
- **`DetachedApprovalTest`.** It expects what this revision does: Ben's resend refused, then Ben's inbox approval.
- **Check record.** `checked.json` is not committed at either stage, since the guard does not pass.
- No file under `fineract-*/src/main` differs between `2fe1b0e7d3` and `d17202c0d3`, nor between `16eac933d6` and `7f9aa48f0a`.
- The branch prunes the other guards and their spec packages: against `develop`, `guards` and `specs` differ in 280 files. `guards/bindings/maker-checker-approval/review.md` is among them.

### The older branch

[`guard-history/FINERACT-1977`](https://github.com/sublang-ai/fineract/tree/guard-history/FINERACT-1977) (`c989e3e7ea`, `bbaef47ac4`) is a first attempt and is kept as it was. It revised the guard to fit this revision: one permitted case restated, the three translations changed so that a resend approves nothing, one proof step added, and a sixth fault, `resend-runs-as-approved`, planting a route this revision never had. Its after stage therefore reads `Rule proved, code validated` with 196 of 196 steps matched, and both its reports read `Approval: not approved — changed: item maker-checker-2`. An independent verifier found that the revision was not needed: `develop`'s unchanged guard gives the same before-stage breach with `Approval: approved`. This branch is that replay. Its before-stage counts equal the older branch's, and its after-stage counts equal those of the verifier's run.

## Limits of this replay

- **The printed before-stage sequence is not the reported defect.** It is the held write of an unapproved change, a second defect the same fix commit removes. Anyone looking for “submit, then Ana approves” as the printed violation will not find it in `before.txt`.
- **The self-approval is never judged as a breach on pre-fix code.** It is observed there (`refused=false … state=processed checker=ana`) in `Case failed` lines and in the hand-driven file. As a breach it is shown only by `same-maker-approves`, the fix's comparison reversed on fixed code.
- **The guard passes at no stage.** After the fix it differs from the approved model for the resend route alone: 22 steps and one permitted case, with 0 effects the rule forbids. One forbidden case has no kept fault. Nothing here supports a claim of `Passes`.
- **The model is `develop`'s, not this revision's.** It describes the fixed code plus a resend route added later. Before the fix it does not follow the code at four places: the held write, the super-user exception, the maker comparison and the resend.
- **The super-user difference before the fix is not a breach.** The fix introduced that exception.
- **The before stage has no kept fault.** Its six `reproduced by no kept fault` lines say nothing about the guard.
- **Settings and routes without code behind them.** Before the fix `sameMaker` is set in a store no code reads, and those steps lie behind the step 1 breach anyway. Resend approval does not exist before or after the fix.
- **The translations' independence is `develop`'s.** Nothing was redrafted here.
- **The harness is an emulation.** No Spring, JPA or database runs. `@Retry` runs one attempt. `REQUIRES_NEW` is emulated only where no transaction is active. The batch API, reject and delete, the own-user-details bypass, concurrent approvals and `ALL_FUNCTIONS` are not exercised.
- **Check record.** Spex prints `Check record: written, commit guards/maker-checker-2/checked.json` on `Violated on the code` and on `Code differs from the model` too. That line records what was checked. It approves nothing, and the file was removed before each commit.
- **Commit trailer.** The replay commits carry `Co-Authored-By: Claude Fable 5.2`, not the `Opus 5.5` the replay brief named.

## Reproduce

Use the [guard prerequisites](../../../guards/README.md) and TLAPM.

```sh
git worktree add ../replay-1977 d17202c0d3
cd ../replay-1977
npx @sublang/spex@8.0.0-beta.2 verify --full maker-checker-2
```

Repeat at `7f9aa48f0a` for the later stage.
