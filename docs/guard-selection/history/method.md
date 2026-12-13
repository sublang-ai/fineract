# How we used fixed bugs

## Scope and evidence

The unit is one independently fixed business defect in Apache Fineract, identified here by its FINERACT issue number. The primary tier is an Apache Jira Bug with priority Blocker or Critical. Separately admit a Major Bug only if there is concrete high impact such as wrong money, duplicate execution, missing durable postings or a breached control. Fixed means a production repair in the ancestry of 7b90ff0d09, including when a cached Jira snapshot says Unresolved. A tracker label, assertion added alone, crash with no claimed wrong outcome, or a weaker related rule is insufficient. Count only a high-confidence modeled violation with a feasible application observation, not merely a topic match. Merge duplicate causes, follow-ups or aliases. Keep neighboring obligations separate. A model and validation cases would need to encode these histories explicitly. No check was executed.

A successful guard would have to reject the modeled bad history and compare a discriminating case to the actual program. A correct model alone cannot find a defect in the application. For each credit, use the inputs from the [patch notes](cases.md) to reproduce the old outcome on the parent, then inspect the same business result after the fix. Where necessary model order, concurrency, retry boundaries or calendar choices explicitly. We reasoned about these comparisons. We did not execute historical tests, build guards, run `spex verify` or establish how often a failure happened in production.

Both reviewers must admit the exact detection, impact and independent fix before it enters the totals. A different priority judgment, merely possible effect or unresolved attribution gets no credit. Distinguish the number of distinct issues in a portfolio from the number of rule-to-issue links. Zero means no eligible agreed witness in this study. For example, FINERACT-2181 demonstrates R8 but is a Minor Improvement. The sample deliberately favors financial logic and cannot measure defect rates or total coverage.

## Sampling frame

At `7b90ff0d09034946e5427ff4f3156261138edf37`, 12,996 commits were reachable. We screened the subjects of 10,195 non-merge commits. The reproducible filter below produced 652 keys. Patch readers also nominated eight additional keys from related work. The [snapshot](issues.md) contains all 660 keys in numerical order, including 94 with unknown tracker metadata. Of 566 retrieved records, 305 were Bugs, including 37 Blocker or Critical and 226 Major. Tracker fields come from cached public [Apache Jira](https://issues.apache.org/jira/projects/FINERACT) pages using each key under `https://issues.apache.org/jira/browse/`. Records can reflect different dates and later changes. We kept missing fields unknown and never inferred a priority from a subject.

```python
import re
import subprocess

revision = "7b90ff0d09034946e5427ff4f3156261138edf37"
history = subprocess.check_output(
    ["git", "log", "--no-merges", "--format=%s", revision], text=True
)
topics = re.compile(r"repay|disburs|tranche|transfer|saving|journal|ledger|idempoten|maker.?checker|refund|overpa(id|y)|closed|closure|balanc|revers|accrual|reprocess|allocat|outstanding|chargeback|overdraft|duplicat|withdraw|back.?dat|capitaliz|undo|waiv|accrue|interest|penalt|rewrite|replay|COB|charg(e|ing)|fee|credit|debit|payment|install?ment|receivabl|inconsisten|settle", re.I)
omit = re.compile(r"CVE-|securit|vulnerab|SQL injection|bypass|authoriz|password|XSS|leak|RBAC|CORS", re.I)
keys = set()
for subject in history.splitlines():
    match = re.search(r"FINERACT[- _]+(\d+)", subject, re.I)
    if match and topics.search(subject) and not omit.search(subject):
        keys.add(int(match[1]))
keys.update([2304, 2922, 2964, 2993, 3022, 3023, 3198, 3223])
```

We prioritized original-rule candidates, serious tracker labels and repeated economic failures across different operations. Three GPT-6.2 Sol readers compared patches and regression cases where available. GPT-6.3 Astra and Claude Fable 5.2 assessed the same 62 cases. Each reviewed the proposed matches before agreeing on which issues to count. This is a purposive review. We did not adjudicate all 305 Bugs. Unkeyed fixes, unavailable pages, ticket types other than Bug, reports without reachable repairs and other products or branches may change the picture.

## Rule IDs in the patch review

The [final reference](../README.md) defines the selected rules. The patch review also lists alternatives.

- **R2a** A committed command must not execute twice even if saving the response fails.
- **R4** An ordinary withdrawal must stay within its effective-date limit.
- **R5** A second authorized person must approve where separation is required.
- **R6** A manual journal entry or reversal must respect the office’s closed period.
- **R8** Aggregate disbursements plus net capitalized income must stay within the applicable approval.
- **R9** A loan closed as paid must be free of remaining debt.
- **R10** The two principal legs of a direct savings transfer must be equal and commit together.
- **H** An eligible loan paid off exactly must close as paid. This later alternative accounts for the reassessment of 2521.

- **A** Each active ordinary repayment’s component allocations reconcile through its mappings to actual installment payments, retaining any excess separately, also after replay.
- **B** Savings book balances at each transaction and in the summary reconcile to the opening balance and signed effective movements after replay, excluding holds. Consider old hold semantics carefully.
- **C** A completed loan daily close covers each eligible healthy loan's work and dated progress despite other partitions or a recoverable peer failure.
- **D** A historical balance edit invalidates live dependent savings accruals from its date until rebuilt.
- **F** Loan re-age preserves each charge and prior settlement exactly once.
- **G** System-generated journal legs match the economic movement's expected accounts, amounts and multiplicities under the applicable mappings, even when balanced. **G1** narrows this to account choice and the split across accounts for an existing posting.
- **I** Each earned savings or overdraft interest period (account, covered days, applicable type) is posted once across manual posting, jobs and replay. No overlapping live coverage.
- **J** For each account movement requiring accounting the expected journal posting set occurs once, no omissions or duplicates. Distinguish from selecting the right accounts.
- **L** Last-period interest reflects overdue exposure only to the prescribed cutoff.
- **M** Successor deposit funding equals the maturity option's instructed share of principal and earnings.
- **P** Partial charge allocation follows the defined priority, including tie breaks through replay.
- **S** Recalculation preserves the contractual due-date sequence from the first affected installment, honoring agreed date shifts exactly once.
- **T** Configured taxes are carved out once per taxable amount into the designated accounts.
- **U** Undo removes exactly the chosen execution and its dependent legs while preserving independent executions.
- **W** The transaction records the authorized interest waiver once, even if the installment itself looks correct.
- **X** A non-converting account transfer may commit only across matching currencies.
