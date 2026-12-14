# Rechecking the ten Fineract guards

The scheduled savings job disagrees with two journal rules. A separate test showed that a processed command can run again after cleanup deletes its receipt. Keep **J**, **G1** and **R2a** open. The other seven guards now reject ten additional mutations. Eight show rule violations. Two check a same-day ordering convention that the rule leaves open.

## Scheduled postings

The [scheduled writer](../../fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java#L123-L177) sends journal inserts to JDBC directly. It bypasses the journal service used by both guards. A separate provider JUnit diagnostic ran the poster with supplied recalculation results and captured its JDBC batches. One control passed and four examples failed. This checks the requests sent to JDBC. It does not establish database commit or run the entire interest calculation.

* **[J](../../specs/packages/savings-journal.md)**. With cash accounting the first call booked a credit of 7. In the next call the job marked it reversed and booked a replacement of 8. The second batch omitted the debit to savings and credit to expense of 7 under the old transaction ID. The job mirrors reversed withholding tax only. The [job integration test](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/SavingsInterestPostingJobIntegrationTest.java#L135-L219) checks the interest reversal flag and the tax mirrors. It does not check those original interest rows.
* **[G1](../../specs/packages/savings-journal-routing.md)**. A charge of 7 from a balance of 2 needs a debit of 2 to savings and 5 to overdraft. For both cash and accrual the job sent 7 to overdraft. A cash charge entirely in overdraft passed. On accrual products both examples credited receivable, whereas the rule and the [bridge processor](../../fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccrualBasedAccountingProcessorForSavings.java#L261-L275) say income. The [selector test](../../fineract-provider/src/test/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImplTest.java#L807-L815) expressly expects receivable. Resolve when income is recognized against the [prior accrual](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/SavingsAccrualAccountingIntegrationTest.java#L118-L147) before deciding which posting should change.

The extra J experiment exercised two fresh reversals after an unrelated deposit cancellation. Both matched and caught a faulty account-wide reversal check that escaped the driver. That experiment remains a draft. G1 retains its original bridge checks. Neither guard establishes correctness of the scheduled writer.

## Command receipt lifetime

[Command retries](../../specs/packages/command-retries.md) protects a committed business write without specifying an expiration. The optional [cleanup job](../../fineract-core/src/main/java/org/apache/fineract/commands/jobs/PurgeProcessedCommandsTasklet.java#L42-L51) deletes successful command records by age. The job starts disabled. Its [seed configuration](../../fineract-provider/src/main/resources/db/changelog/tenant/parts/0075_add_processed_commands_purge_job.xml#L32-L52) gives a threshold of 30 days. The next fresh call [looks up the receipt](../../fineract-core/src/main/java/org/apache/fineract/commands/service/CommandSourceService.java#L165-L168) in the same table.

An isolated H2 diagnostic committed two commands. Repeating each before cleanup caused no new execution. The test supplied ages of 31 and 29 days and ran the real cleanup tasklet. It checked the repository query before applying its predicate to the fixture's receipt table. Only the older receipt disappeared. The next repeats caused a third business write for the older command and no write for the recent one. This reproduced with both versions of the test fixture. Resolve whether successful keys expire before extending the rule or changing retention.

A separate draft used five command scopes without request attributes. It matched 12 test records and exposed a second invocation and commit after a lost acknowledgement. Ten records matched beyond the finite search, starting at the first additional scope. That test keeps receipts throughout. It cannot establish the lifetime guarantee after cleanup.

## Evidence added to the seven other guards

We used the [Spex guard skill at 3.10.0](https://github.com/sublang-ai/spex/tree/e13263a9f45825bf81dbf6c760df139855e0d62a/skills/guard) on each rule, starting at Fineract `d99d29d4ff`. The follow-up [3.10.1 review](https://github.com/sublang-ai/spex/tree/8d1fd847994407194d6b96ceb367600d71072e48/skills/guard) checked the paths excluded by the original review notes and the meaning of every reused field. Each guard got the same request.

> Revisit this guard and strengthen validation of the rule against the implementation. Decide what evidence adds meaningful coverage.

All ten original drivers together matched 2,543 records and exercised 1,302 model steps. We compared the new runs against the original driver inputs, observed effects and TLC judgments on both clean and previously faulted copies. All stayed the same. These additional tests exercise Java compiled from each copy using the bindings' test collaborators. They do not run the whole server.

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
npx @sublang/spex@8.0.0-beta.2 verify --full --keep ../guard-evidence \
  daily-close-2 interest-4 loan-dates-2 \
  loan-repayment-links-3 maker-checker-2 savings-replay-2 transfer-undo-2
```

Use a new output directory for each run. For example, under `daily-close-2` find `CloseRecoveryTest.multiStepRecovery` in `lines/` and `sequences.txt`. Check the sequence number against the verdict in `records/SpexRecords.user`. Repeat for the `last-step-only` copy. Both tests observed completed work missing its first step and TLC rejected the records. The 24 driver observations still matched. A Java assertion by itself does not establish that TLC rejected the effect.
