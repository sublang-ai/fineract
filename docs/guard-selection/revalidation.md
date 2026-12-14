# Rechecking the ten Fineract guards

Two discrepancies exposed defects in the scheduled savings job. Another exposed a missing condition in the routing rule. The retry rule also needed a lifetime. The earlier guards passed because their fixtures skipped the scheduled writer and the processed-command cleanup job.

## Final results

**All ten guards passed.** The 3,057 driver observations and 76 test observations all matched. TLC explored 1,471 steps at the declared values. TLAPM proved the models keep their respective rules and agree for arbitrary values under the declarations. These proofs concern the models. The code checks exercise selected Java paths with the collaborators described in each binding.

| Guard | Model steps | Driver records | Probe records | Faults caught | Caught only by probes |
| --- | ---: | ---: | ---: | ---: | ---: |
| [Command retries](../../guards/bindings/command-retries/review.md) | 272 | 855 | 23 | 4 | 1 |
| [Daily close](../../guards/bindings/daily-close/review.md) | 16 | 24 | 2 | 7 | 1 |
| [Interest](../../guards/bindings/interest/review.md) | 31 | 74 | 8 | 8 | 2 |
| [Loan dates](../../guards/bindings/recalculation/review.md) | 18 | 26 | 3 | 7 | 1 |
| [Repayment links](../../guards/bindings/repayment-links/review.md) | 345 | 948 | 6 | 6 | 1 |
| [Maker and checker](../../guards/bindings/maker-checker-approval/review.md) | 196 | 483 | 7 | 5 | 1 |
| [Savings journal](../../guards/bindings/savings-journal/review.md) | 10 | 22 | 7 | 12 | 4 |
| [Journal routing](../../guards/bindings/savings-journal-routing/review.md) | 455 | 473 | 6 | 7 | 0 |
| [Savings replay](../../guards/bindings/savings-replay/review.md) | 112 | 127 | 14 | 7 | 3 |
| [Transfer undo](../../guards/bindings/transfer-undo/review.md) | 16 | 25 | 0 | 9 | 0 |
| **Total** | **1,471** | **3,057** | **76** | **72** | **14** |

The last column counts faults for which all driver observations still matched but TLC rejected a probe observation. Twenty extra command observations and one daily-close observation matched outside the sample. They add no steps to the model. The 72 faults are seeded changes on isolated copies. They measure detection ability, not the number of historical bugs.

The three expanded checks each received two fresh independent readings and new proofs. Both the routing and retry items changed. The journal rule and its cases retained their prior approval. The other seven guard models stayed in place.

## Scheduled interest corrections

The [scheduled writer](../../fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java) writes journals through JDBC. It bypasses the accounting bridge used in the original checks. On the original code the job marked a credit of 7 reversed and posted its replacement of 8. The journal still included both credits. If the corrected amount was zero, the job could skip the update altogether.

The [journal rule](../../specs/packages/savings-journal.md) stays the same. The job now mirrors each original entry under the old transaction ID, including both portions of a split posting. It uses the original GL accounts even after a mapping change. The opening transaction IDs and reversal flags separate new corrections from old reversals. A correction without a replacement no longer needs another account to post interest in the same batch. Accounts with no new transaction or interest reversal no longer get incidental summary and version updates when a batch peer posts.

A second failure arose when the correction changed both the overdrawn portion and the amount due. The engine reallocated a split credit of 7, then cancelled the temporary copy because no interest was due. The writer tried to insert that copy. It now skips cancelled copies without an ID. The regression exercises both histories through the interest engine. In a faulty copy the probe still saw both correct mirror pairs, plus an extra pair of 7 under a fresh transaction ID. Only the probe detected that extra pair.

The [J binding](../../guards/bindings/savings-journal/review.md) adds scheduled corrections and reruns with and without a split, plus bridge reversals after an unrelated deposit cancellation. The [native tests](../../fineract-savings/src/test/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPosterReversalTest.java) also drive the real interest engine below a minimum balance, check replacement IDs and exercise stale account versions. The [H2 test](../../guard-tests/scheduled-interest/README.md) forces a journal insert to fail, checks rollback through a second connection, and retries from fresh database reads. It does not exercise automatic retries on mutated objects, a closed accounting period or repair of historical rows.

## Overdraft charges and prior recognition

The job used to choose one debit account from the closing balance. Charging 7 against 2 debited all 7 to overdraft portfolio. Even a charge that left exactly zero went entirely to overdraft. [FINERACT-3393](https://issues.apache.org/jira/browse/FINERACT-3393) describes the same defect. The job now debits only the overdrawn portion to that account and the rest to savings control. The [native tests](../../fineract-savings/src/test/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPosterJournalEntriesTest.java) compute those portions from opening balances, including the reported charge of 9.863 against 4.

The [routing rule](../../specs/packages/savings-journal-routing.md) previously required every charge to credit income. If accrual already debited interest receivable and credited income, that would recognize income twice. The [G1 binding](../../guards/bindings/savings-journal-routing/review.md) now runs the accrual processor and checks those two entries before testing the scheduled settlement. In this case it expects the charge to credit the receivable. An unaccrued direct charge still credits income. A separate cash test exercises the job with a balance that falls exactly to zero.

**Remaining limits.** The job selects receivable by product. It does not determine whether an earlier accrual exists. The guard exercises the job for cash and fully accrued charges and the manual path for first recognition. It cannot establish correct posting for a missing, partial or already consumed accrual. The separate manual settlement defect is tracked under [FINERACT-3418](https://issues.apache.org/jira/browse/FINERACT-3418) and [Apache PR 7249](https://github.com/apache/fineract/pull/7249). Neither the manual credit logic nor the scheduled credit selection changed here.

## Command receipt lifetime

The [retry rule](../../specs/packages/command-retries.md) now states when a key can be reused. Protection starts at business commit. It ends only when authorized cleanup commits deletion of an eligible processed command. Age alone, receipt loss through a defect and a lost reply do not release the key. The [original configuration](../../fineract-provider/src/main/resources/db/changelog/tenant/parts/0075_add_processed_commands_purge_job.xml) starts with scheduling disabled and a threshold of 30 days.

An H2 experiment with records aged 31 and 29 days showed that both blocked repeats before cleanup and only the older key became reusable afterward. The [R2a binding](../../guards/bindings/command-retries/review.md) also tests the exact inclusive cutoff. It runs the cleanup tasklet and uses the repository predicate on fixture tables. A younger success and an equally old abandoned attempt stay protected from cleanup. A new commit on a legitimately released key starts protection again. This covers serialized standalone legacy commands. The typed dispatcher uses a different store.

## Evidence added to the seven other guards

We used the [Spex guard skill at 3.10.0](https://github.com/sublang-ai/spex/tree/e13263a9f45825bf81dbf6c760df139855e0d62a/skills/guard) on each rule, starting at Fineract `d99d29d4ff`. The follow-up [3.10.1 review](https://github.com/sublang-ai/spex/tree/8d1fd847994407194d6b96ceb367600d71072e48/skills/guard) checked the paths excluded by the original review notes and the meaning of every reused field. Each guard got the same request.

> Revisit this guard and strengthen validation of the rule against the implementation. Decide what evidence adds meaningful coverage.

At the start of this comparison, all ten original drivers together matched 2,543 records and exercised 1,302 model steps. Before the changes to the three guards above, we compared the first revalidation runs against the original driver inputs, observed effects and TLC judgments on both clean and previously faulted copies. The seven guards below retained their original driver results. These additional tests exercise Java compiled from each copy using the bindings' test collaborators. They do not run the whole server.

| Guard and review | Driver records | Test records | What the new check caught |
| --- | ---: | ---: | --- |
| [R5 · Maker and checker](../../guards/bindings/maker-checker-approval/review.md) | 483 | 7 | A new user instance for the same maker was allowed to release a pending change. |
| [I · Interest](../../guards/bindings/interest/review.md) | 74 | 8 | Two corrections selected reversed rows when an earlier amount returned. |
| [S · Loan dates](../../guards/bindings/recalculation/review.md) | 26 | 3 | Schedule preview lost the regenerated periods while installment dates still looked right. |
| [B · Savings replay](../../guards/bindings/savings-replay/review.md) | 127 | 14 | Two ordering errors changed intermediate balances and a third defect left a stale hold. |
| [A · Repayment links](../../guards/bindings/repayment-links/review.md) | 948 | 6 | An adjustment left links on a reversed payment. |
| [C · Daily close](../../guards/bindings/daily-close/review.md) | 24 | 2 | A worker skipped the first of two configured steps and still reported completion. |
| [U · Transfer undo](../../guards/bindings/transfer-undo/review.md) | 25 | 0 | Running the actual accrual scan exposed a reversal of a sibling transfer. The driver already observes both transfers. |

The loan preview test now verifies the advance periods before reading contractual dates from the same returned schedule. The replay test uses the persisted order of saved rows to resolve equal dates in this fixture. Two mutations conflict with this order. We count them separately because the rule says only “in date order.” The close test uses a date in the driver sample and an extra leap day. Both checks caught the missing work. The leap-day record matched beyond the declared dates and added no model steps.

Six test suites added 40 matched records. For each of nine new faults the driver still matched on the faulty copy and TLC rejected a test observation. The transfer driver caught the tenth fault on its own. All ten faults are deliberate mutations on temporary copies. None counts as a newly discovered historical defect.

## Reproduce the comparison

Use the [guard prerequisites](../../guards/README.md). The retry and close test classpaths use Unix separators. We ran Spex 8.0.0-beta.2 with JDK 25, TLC 2.19 and TLAPM `3d9a552`. The full run used TLAPM's `--stretch 8` option to allow more solver time after two repayment obligations hit internal timeouts. The proofs and guard deadlines stayed unchanged. For that setting, point `SPEX_TLAPM` at an executable shell script that runs `exec /path/to/tlapm --stretch 8 "$@"` using the installed proof system.

```sh
unset SPEX_AGENT
npx @sublang/spex@8.0.0-beta.2 verify --full --keep ../guard-evidence
```

To run the native checks from the repository root, use the following commands with the [normal Gradle prerequisites](../../CONTRIBUTING.md).

```sh
./gradlew :fineract-savings:test :fineract-savings:spotlessJavaCheck \
  :fineract-savings:checkstyleMain :fineract-savings:checkstyleTest
./gradlew :fineract-provider:test --tests SavingsAccountWritePlatformServiceJpaRepositoryImplTest \
  --tests AccrualBasedAccountingProcessorForSavingsTest --tests CashBasedAccountingProcessorForSavingsTest
./gradlew -I guard-tests/scheduled-interest/check.gradle :fineract-savings:test --tests SavingsScheduledJournalDatabaseTest
```

The production branch passed all 259 savings tests and 49 selected provider tests with no skips. The run reused generated QueryDSL classes after comparing the migrations and code generation inputs. The opt-in H2 regression passed separately.

Use a new Spex output directory for each run. For example, under `daily-close-2` find `CloseRecoveryTest.multiStepRecovery` in `lines/` and `sequences.txt`. Check the sequence number against the verdict in `records/SpexRecords.user`. Repeat for the `last-step-only` copy. Both tests observed completed work missing its first step and TLC rejected the records. The 24 driver observations still matched. A Java assertion by itself does not establish that TLC rejected the effect.
