# Independent judgment of the two cases added to interest-4

By GPT-6.3 Astra at Ultra effort, December 25, 2026, asked whether the two cases are right for the rule and whether to approve, change or refuse each. It saw the cases as first worded. Its part on another repository's design is left out here.

**I agree with adding both cases. I would ask for one substantive clarification of their shared history before recording approval.**

I reviewed the changes from `5c00128cd7` through `9b3a395f4e`, including the production code, binding, translations, review note and recorded verification and replay results. I have made no changes or approvals.

### 1. Do these cases belong to this rule?

Yes. The overlap exposes a genuine distinction that the ten earlier cases missed.

The existing *manual then job* case exercises a job that can see the manual posting when it reads the account. The new cases exercise a job whose information is already out of date when it comes to publish its calculation. An implementation can handle the former correctly and fail the latter.

The required outcome follows from [interest-1 through interest-3](<fineract>/specs/packages/interest.md#L11-L21).

- The example concerns an ordinary account earning 31 for March, without an earlier manual cutoff.
- There is one period and one applicable component.
- The manual posting covers the entire month.
- The intervening posting changes neither the amount earned nor the period due.
- A successfully completed posting run must leave exactly one live posting for that component, for the current amount.

The rule contains no exemption for overlapping operations. No new concurrency requirement is needed to prohibit the duplicate.

The cases are also at the right level. They establish the observable outcome while allowing different implementations to achieve it through locking, version checks, recalculation or another mechanism.

I agree with the coordinator's decision against adding proposed case 15 separately. A database reporting an unexpected update count is another cause of the same forbidden outcome. That belongs in the evidence and fault analysis.

### 2. The change I would require

The permitted case says:

> the job has read the account, a person then has March posted by hand for 31, and the job stores its results; the one credit of 31 stands.

The problem is **“the job stores its results.”**

In the implementation under review, the job attempts a conditional update. When the account's version has advanced, it excludes that account from subsequent writes. If no accounts remain, it returns successfully without storing any of their postings. See [SavingsSchedularInterestPoster.java, lines 412–435](<fineract>/fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java#L412-L435).

Consequently, the successful execution that the guard actually demonstrates does not store the job's results for this account. The wording suggests otherwise.

I would use the following pair.

> **permitted — posted during the job:** the month-end job reads an ordinary account earning 31 for March. A manual posting for the whole month then completes for 31. When the job completes successfully, exactly one live March credit of 31 remains.
>
> **forbidden — posted twice during the job:** after the same read and manual posting, the job completes successfully with two live March credits of 31, totaling 62.

This also removes a possible implication that the original database row must survive unchanged. The rule protects the live postings, their amounts and dates. It does not require preservation of a particular row's identity.

The forbidden case's existing words are substantially sound. Its dependency on “the same overlap” makes the clarification to the permitted case important for both.

### 3. What approval would commit the project to

| Case | Commitment |
|---|---|
| Posted during the job | A manual credit that has already satisfied the obligation for March can stand through the successful completion of the overlapping job. The final live contribution is exactly 31. |
| Posted twice during the job | A successful job cannot leave a second live credit for that same obligation. The resulting 62 is forbidden regardless of the cause. |

There is a related question which **these cases do not settle**.

Suppose an unrelated change advances the account version while the job runs, the account remains unpaid, and the job skips it and returns successfully. Does interest-3 require the unpaid interest to have been posted at that point?

The [owner's findings document, question 1](<fineract>/docs/guard-selection/interest-findings.md#L34-L36), correctly identifies that question.

In the proposed permitted case, the manual posting has already met the obligation. Both possible interpretations of what constitutes successful completion for a skipped account give the same acceptable ledger. In the forbidden case the job actually adds a duplicate.

I would approve the examples without treating them as a decision about unpaid skipped accounts. That broader question deserves an explicit decision about the behavior rule if the owner intends an exception or a more precise definition of completion.

### 4. What the approver should know about the implementation

**The typed steps faithfully distinguish the two outcomes.** [guard.yaml, lines 61–70](<fineract>/guards/interest-4/guard.yaml#L61-L70) uses the same three events and the same intermediate posting.

| Event | Permitted | Forbidden |
|---|---|---|
| `jobRead` | Account read | Account read |
| `postByHand` | One full-month credit, 31 | One full-month credit, 31 |
| `jobStore` | One full-month credit, 31 | Two full-month credits, 62 |

The observation is appropriate. `balance` here means the signed contribution of live interest postings. It does not establish the correctness of the persisted account summary or principal.

I would correct the corresponding comment for `jobStore` in [binding.yaml, lines 72–75](<fineract>/guards/bindings/interest/binding.yaml#L72-L75). The event denotes completion of the job's calculation and store phase, which can include a refused update. Its name can stay.

**The evidence for this particular distinction is persuasive.** The [recorded full run](<fineract>/docs/guard-selection/boundary/guard-replay/verify-full.txt#L27-L40) reports agreement of both translations, accepted proofs, all 55 model steps exercised and all 152 records matched. Two different kept faults reproduce the forbidden case. The [restored-defect replay](<fineract>/docs/guard-selection/boundary/guard-replay/replay-A.txt#L40-L49) actually observes 62 at the final step where the repaired model gives 31.

That is considerably stronger evidence than the draft judgments in the earlier experiment. I reviewed the recorded runs without rerunning them.

**There are real limits to that evidence.**

- The routine driver uses H2 and a substitute for the manual posting's JPA save and version increment.
- The separate MariaDB run used different database and connector versions from those named by the project.
- With the optional `useBulkStmts=true` setting, a four-account experiment produced unknown update counts and insertions for accounts whose changes had been refused. This is a consequential finding, although that experiment did not itself reproduce the exact two-credit case on one account.
- The reverse ordering of the overlap, concurrent jobs and several other writers remain unexercised.

The [review note](<fineract>/guards/bindings/interest/review.md#L132-L159) discloses these limitations reasonably well. None makes the intended outcome of the two cases questionable.

**The scope decision needs separate treatment.** The [opening of the review note](<fineract>/guards/bindings/interest/review.md#L10-L14) expressly says that the coordinating agent chose to omit other histories on cost grounds and the owner has not confirmed that choice. Several of the omitted histories concern possible violations of the existing rule.

Approval of these cases should not be represented as confirmation of those exclusions. DR-275 reserves cost-based omissions to the person. Delegation to approve cases does not by itself answer the separate question of authority to decide the guard's coverage.

Finally, `spex approve interest-4` records approval of the four item texts together, including all twelve cases. It gives no approval to the translations, driver, proofs or review note. The wording change I recommend would require following the skill's [later-change procedure](<spex>/skills/guard/references/later-changes.md#L8) before completing approval.

---

## Final approval verdicts for the coordinator

| Case | Verdict |
|---|---|
| **Permitted — posted during the job** | **Approve after a named change.** Replace the assertion that the job stores its results with successful completion, and require exactly one live March credit of 31. |
| **Forbidden — posted twice during the job** | **Approve after the same shared-history clarification.** The duplicate outcome of two live credits totaling 62 is correctly forbidden. No additional behavioral requirement is needed. |

I would withhold the approval record until that clarification is incorporated. The decision about the other uncovered histories remains separate.