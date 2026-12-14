# Rechecking the ten Fineract guards

The scheduled savings job disagrees with two journal rules outside the paths the current guards exercise. Keep **J** and **G1** open. The other eight guards now catch eleven additional faults.

## Scheduled postings

The [scheduled writer](../../fineract-savings/src/main/java/org/apache/fineract/portfolio/savings/service/SavingsSchedularInterestPoster.java#L123-L177) sends journal inserts to JDBC directly. It bypasses the journal service used by both guards. A separate provider JUnit diagnostic ran the poster with supplied recalculation results and captured its JDBC batches. One control passed and four examples failed. This checks the requests sent to JDBC. It does not establish database commit or run the entire interest calculation.

* **[J](../../specs/packages/savings-journal.md)**. With cash accounting the first call booked a credit of 7. In the next call the job marked it reversed and booked a replacement of 8. The second batch omitted the debit to savings and credit to expense of 7 under the old transaction ID. The job mirrors reversed withholding tax only. The [job integration test](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/SavingsInterestPostingJobIntegrationTest.java#L135-L219) checks the interest reversal flag and the tax mirrors. It does not check those original interest rows.
* **[G1](../../specs/packages/savings-journal-routing.md)**. A charge of 7 from a balance of 2 needs a debit of 2 to savings and 5 to overdraft. For both cash and accrual the job sent 7 to overdraft. A cash charge entirely in overdraft passed. On accrual products both examples credited receivable, whereas the rule and the [bridge processor](../../fineract-provider/src/main/java/org/apache/fineract/accounting/journalentry/service/AccrualBasedAccountingProcessorForSavings.java#L261-L275) say income. The [selector test](../../fineract-provider/src/test/java/org/apache/fineract/portfolio/savings/service/SavingsAccountWritePlatformServiceJpaRepositoryImplTest.java#L807-L815) expressly expects receivable. Resolve when income is recognized against the [prior accrual](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/SavingsAccrualAccountingIntegrationTest.java#L118-L147) before deciding which posting should change.

The extra J experiment exercised two fresh reversals after an unrelated deposit cancellation. Both matched and caught a faulty account-wide reversal check that escaped the driver. That experiment remains a draft. G1 retains its original bridge checks. Neither guard establishes correctness of the scheduled writer.

## Evidence added to the eight other guards

We used the [Spex guard skill at 3.10.0](https://github.com/sublang-ai/spex/tree/e13263a9f45825bf81dbf6c760df139855e0d62a/skills/guard) on each rule, starting at Fineract `d99d29d4ff`. Each invocation got the same request.

> Revisit this guard and strengthen validation of the rule against the implementation. Decide what evidence adds meaningful coverage.

All ten original drivers together matched 2,543 records and exercised 1,302 model steps. We compared the new runs against the original driver inputs, observed effects and TLC judgments on both clean and previously faulted copies. All stayed the same. These additional tests exercise Java compiled from each copy using the bindings' test collaborators. They do not run the whole server.

| Guard and review | Driver records | Test records | What the new check caught |
| --- | ---: | ---: | --- |
| [R5 · Maker and checker](../../guards/bindings/maker-checker-approval/review.md) | 483 | 7 | A new user instance for the same maker was allowed to release a pending change. |
| [R2a · Command retries](../../guards/bindings/command-retries/review.md) | 380 | 12 | A lost acknowledgement without request attributes caused a second invocation and commit. |
| [I · Interest](../../guards/bindings/interest/review.md) | 74 | 8 | Two corrections selected reversed rows when an earlier amount returned. |
| [S · Loan dates](../../guards/bindings/recalculation/review.md) | 26 | 3 | Schedule preview lost the regenerated periods while installment dates still looked right. |
| [B · Savings replay](../../guards/bindings/savings-replay/review.md) | 127 | 14 | Two ordering errors changed intermediate balances and a third defect left a stale hold. |
| [A · Repayment links](../../guards/bindings/repayment-links/review.md) | 948 | 6 | An adjustment left links on a reversed payment. |
| [C · Daily close](../../guards/bindings/daily-close/review.md) | 24 | 1 | A worker skipped the first of two configured steps and still reported completion. |
| [U · Transfer undo](../../guards/bindings/transfer-undo/review.md) | 25 | 0 | Running the actual accrual scan exposed a reversal of a sibling transfer. The driver already observes both transfers. |

Seven test suites added 51 matched records. For each of ten new faults the driver still matched on the faulty copy and TLC rejected a test observation. The transfer driver caught the eleventh fault on its own. All eleven faults are deliberate mutations on temporary copies. None counts as a newly discovered historical defect.

## Reproduce the comparison

Use the [guard prerequisites](../../guards/README.md). The retry and close test classpaths use Unix separators. We ran Spex 8.0.0-beta.2 with JDK 25, TLC 2.19 and TLAPM `3d9a552`. The full run used TLAPM's `--stretch 8` option to allow more solver time after two repayment obligations hit internal timeouts. The proofs and guard deadlines stayed unchanged.

```sh
unset SPEX_AGENT
npx @sublang/spex@8.0.0-beta.2 verify --full --keep ../guard-evidence \
  command-retries-2 daily-close-2 interest-4 loan-dates-2 \
  loan-repayment-links-3 maker-checker-2 savings-replay-2 transfer-undo-2
```

Use a new output directory for each run. For example, under `command-retries-2` find `RetryHistoryTest.retryWithoutRequestAttributes` in `lines/` and `sequences.txt`. Check the sequence number against the verdict in `records/SpexRecords.user`. Repeat for the `retry-without-attributes` copy. The fifth test record shows the second invocation and commit. The other 380 records still match. A Java assertion by itself does not establish that TLC rejected the effect.
