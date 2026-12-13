# What the suite checks and what changed

Run `python3 docs/guard-selection/measure.py > activity.tsv` from a full checkout. The [script](measure.py) reads the tree and reachable history of `7b90ff0d09034946e5427ff4f3156261138edf37`, plus the 62 keys in the [earlier review](history/cases.md). The following are observations from source. We did not run the tests, infer usage from their frequency or measure runtime coverage.

## Test inventory

We found 9,495 JUnit declaration markers across 1,484 Java files and 4,883 scenarios or outlines in 227 features under `src/test`. Parameter sets, disabled tests, custom annotations and shared steps make execution counts different. The largest Java files by these markers are [`ProgressiveEMICalculatorTest`](../../fineract-progressive-loan/src/test/java/org/apache/fineract/portfolio/loanproduct/calc/ProgressiveEMICalculatorTest.java) (157), [`AdvancedPaymentAllocationLoanRepaymentScheduleTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/AdvancedPaymentAllocationLoanRepaymentScheduleTest.java) (86) and [`ClientLoanIntegrationTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/ClientLoanIntegrationTest.java) (75).

- 1,922 scenarios check a repayment grid. In 1,375 of them across 63 files the transaction table is checked too. The nine LoanReAging features alone contribute 318 paired checks in 405 scenarios. In [`LoanStepDef`](../../fineract-e2e-tests-core/src/test/java/org/apache/fineract/test/stepdef/loan/LoanStepDef.java), compare `loanRepaymentSchedulePeriodsCheck` and `loanTransactionsTabCheck`. Neither table establishes which persisted link owns a payment. The Java allocation test's `uc1` checks portions and installments, while `uc104` and `uc105` distinguish priority choices.
- 1,325 scenarios use the closure check with zero outstanding and obligations met, often as a shared payoff step. 729 mention journal entries in Then or And steps. These counts can overlap. The literal step patterns miss aliases.
- 89 WorkingCapital features contain 1,861 scenarios. We examined the actual decisions and separate workflows before giving repeated product variants weight.

## Editing activity

We inspected the 2,469 non-merge commits dated 2025-12-12 through 2026-12-11 inclusive by committer date. We tracked exact current paths, without following renames, across 5,921 production Java files. Below is a selection covering both busy and quiet areas.

| Production class | Touches | Kept | Groups | Other | Months | Recent |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| `AdvancedPaymentScheduleTransactionProcessor` | 69 | 62 | 31 | 28 | 13 | 15 |
| `SavingsAccount` | 38 | 32 | 31 | 24 | 9 | 22 |
| `LoanWritePlatformServiceJpaRepositoryImpl` | 40 | 32 | 23 | 21 | 10 | 11 |
| `ProgressiveEMICalculator` | 42 | 36 | 23 | 22 | 10 | 7 |
| `SavingsAccountWritePlatformServiceJpaRepositoryImpl` | 32 | 25 | 22 | 19 | 8 | 15 |
| `AccountTransfersWritePlatformServiceImpl` | 17 | 14 | 13 | 10 | 8 | 8 |
| `LoanTransaction` | 16 | 13 | 11 | 9 | 6 | 7 |
| `LoanBalanceService` | 11 | 10 | 7 | 5 | 5 | 5 |
| `LoanDisbursementWritePlatformServiceImpl` | 9 | 9 | 7 | 7 | 2 | 7 |
| `SavingsSchedularInterestPoster` | 13 | 10 | 7 | 3 | 4 | 4 |
| `AbstractCumulativeLoanScheduleGenerator` | 8 | 6 | 6 | 5 | 5 | 4 |
| `SavingsAccountInterestPostingServiceImpl` | 10 | 6 | 6 | 3 | 3 | 6 |
| `SynchronousCommandProcessingService` | 8 | 7 | 6 | 6 | 4 | 4 |
| `WorkingCapitalLoanCOBWorkerConfiguration` | 13 | 8 | 6 | 4 | 4 | 3 |
| `AccrualBasedAccountingProcessorForLoan` | 11 | 7 | 5 | 4 | 5 | 1 |
| `DepositAccountDomainServiceJpa` | 8 | 5 | 5 | 2 | 3 | 5 |
| `LoanCharge` | 8 | 6 | 5 | 4 | 4 | 3 |
| `AccrualBasedAccountingProcessorForSavings` | 6 | 5 | 4 | 1 | 3 | 4 |
| `DefaultLoanLifecycleStateMachine` | 4 | 4 | 4 | 4 | 3 | 3 |
| `PortfolioCommandSourceWritePlatformServiceImpl` | 4 | 4 | 4 | 4 | 3 | 3 |
| `WorkingCapitalLoanWritePlatformServiceImpl` | 88 | 78 | 4 | 4 | 9 | 4 |
| `AbstractCOBItemWriter` | 7 | 4 | 2 | 1 | 1 | 2 |
| `LoanChargeSelector` | 2 | 1 | 1 | 1 | 1 | 1 |
| `LoanDisbursementValidator` | 1 | 1 | 1 | 1 | 1 | 0 |
| `SavingsAccountSummary` | 2 | 1 | 1 | 1 | 1 | 1 |
| `SavingsInterestPostingLegs` | 1 | 1 | 1 | 1 | 1 | 1 |
| `StandingInstructionItemProcessor` | 3 | 1 | 1 | 1 | 1 | 1 |

Kept omits edits to more than 25 production Java paths and likely mechanical subjects using the script's pattern. Groups collapse the first FINERACT number in each subject, otherwise using the commit. Other omits the 62 previously reviewed keys as a sensitivity check. Months count active calendar months, including two partial months. Recent counts groups from September 12 through December 11, a nested 91-day window.

Filtering can remove important changes. One ticket can also hide several decisions, as with the work under 2455. Separate keys or commits can repeat a change. Even 31 groups for a shared processor say little about the frequency of a particular error. We checked selected patches by hand. A ticket, its regression test and its fix supply different details about one event.

## Evidence at the decision

The tests below are examples inspected in source. Gaps apply to the examples inspected. Edits can include an already reviewed case, a feature, a refactor with behavior changes or a lower priority fix. Only the historical review supplies counts.

| Rule | Example of what is asserted | Production change and remaining question |
| --- | --- | --- |
| I | [`SavingsInterestPostingJobIntegrationTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/SavingsInterestPostingJobIntegrationTest.java) checks the live rows, dates and amounts on either side of a manual cutoff. | Idle pivot periods [`05c81deae6`](https://github.com/apache/fineract/commit/05c81deae6), anniversary cutoffs [`2c7abb458b`](https://github.com/apache/fineract/commit/2c7abb458b) and overlap [`3444ba7d2c`](https://github.com/apache/fineract/commit/3444ba7d2c) changed coverage. Can two different posting dates still pay for the same day? |
| J | [`FixedDepositTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/FixedDepositTest.java) counts journal rows for the identified payout. | Separate closure writers changed in [`a0e45d901b`](https://github.com/apache/fineract/commit/a0e45d901b) and [`777b144813`](https://github.com/apache/fineract/commit/777b144813). Replay flushes transaction IDs in [`9be6eb8364`](https://github.com/apache/fineract/commit/9be6eb8364). Check the complete set across writers and movements. |
| G1 | [`SavingsAccrualAccountingIntegrationTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/SavingsAccrualAccountingIntegrationTest.java) checks the GL account, side and amount on a crossing through zero. | Cash mapping [`a7925ad6a2`](https://github.com/apache/fineract/commit/a7925ad6a2) and job routing [`d6f04cb52d`](https://github.com/apache/fineract/commit/d6f04cb52d) can diverge even when the book balances. |
| B | [`SavingsAccountRecalculateBalanceTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/SavingsAccountRecalculateBalanceTest.java) separates the hold from the withdrawal and tests availability. | Fee order [`20614aa1f2`](https://github.com/apache/fineract/commit/20614aa1f2), held funds [`01a7b875fb`](https://github.com/apache/fineract/commit/01a7b875fb) and reversed deposits [`5d82d866cf`](https://github.com/apache/fineract/commit/5d82d866cf) affect the ordered fold. Check each prefix after replay. |
| S | [`LoanRescheduleWithAdvancePaymentTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/LoanRescheduleWithAdvancePaymentTest.java) checks a due date and components after early payments. | The restart cursor changed in [`1c3a5d54f5`](https://github.com/apache/fineract/commit/1c3a5d54f5) and month-end policy in [`7f9c363f49`](https://github.com/apache/fineract/commit/7f9c363f49). Compare the entire suffix. |
| A | [`HeavensFamilyLoanRepaymentScheduleTransactionProcessorTest`](../../fineract-provider/src/test/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/HeavensFamilyLoanRepaymentScheduleTransactionProcessorTest.java) checks principal 100 on one mapping. [`RBILoanRepaymentScheduleTransactionProcessorTest`](../../fineract-provider/src/test/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessorTest.java) checks two owners and separates 240 applied from 60 excess. [`AdvancedPaymentScheduleReAgeMappingTest`](../../fineract-progressive-loan/src/test/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/AdvancedPaymentScheduleReAgeMappingTest.java) checks handover with mocks. | Re-age [`a70af4ba8c`](https://github.com/apache/fineract/commit/a70af4ba8c) and acceleration [`a748aa5816`](https://github.com/apache/fineract/commit/a748aa5816) move mappings. Read back each surviving link and compare with the actual paid changes after replay. The latter is already reviewed as Minor 3204. |
| C | [`LoanCobBusinessStepFailureTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/LoanCobBusinessStepFailureTest.java) checks healthy progress, failure lock and catch-up. [`COBWriterScanModeTest`](../../fineract-provider/src/test/java/org/apache/fineract/cob/writer/COBWriterScanModeTest.java) counts commits on probes. | Orphan locks [`f08632baf1`](https://github.com/apache/fineract/commit/f08632baf1) and catch-up [`3bee1d9bba`](https://github.com/apache/fineract/commit/3bee1d9bba) affect completion. Test overlapping partitions with a failing neighbor. |
| U | [`AccountTransferTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/AccountTransferTest.java) checks restored balances for one transfer. [`LoanApplicationUndoLastTrancheTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/LoanApplicationUndoLastTrancheTest.java) checks a surviving same-date repayment. | [`52950f004f`](https://github.com/apache/fineract/commit/52950f004f) changes dependent effects. Can an undo preserve the other execution of the same instruction? |
| R5 | [`MakercheckerTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/MakercheckerTest.java) checks self-rejection and a different approver. [`MakerCheckerLoanDisbursementTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/MakerCheckerLoanDisbursementTest.java) reads loan status and inbox. | Pending matching [`dd9b48b9a8`](https://github.com/apache/fineract/commit/dd9b48b9a8) and disbursement [`606b243bbf`](https://github.com/apache/fineract/commit/606b243bbf) change the approval route. Check actual effects under both exceptions. |
| R2a | [`SynchronousCommandProcessingServiceTest`](../../fineract-provider/src/test/java/org/apache/fineract/commands/service/SynchronousCommandProcessingServiceTest.java) mocks a lost commit acknowledgement. [`ClientActivationIdempotencyRetryIntegrationTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/client/feign/tests/ClientActivationIdempotencyRetryIntegrationTest.java) counts clients after a validation failure. | Recovery [`4f55418c08`](https://github.com/apache/fineract/commit/4f55418c08) and internal retry [`a8b69a61fb`](https://github.com/apache/fineract/commit/a8b69a61fb) changed. Combine lost acknowledgement with an independent durable read. |
| R4 | [`SavingsOverdraftLimitOnTransactionDateTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/savings/SavingsOverdraftLimitOnTransactionDateTest.java) checks equality, refusal and unchanged summary despite later funds. | [`54dc107fb1`](https://github.com/apache/fineract/commit/54dc107fb1) is the counted repair. Forced-debit and fee changes [`8c187f9d17`](https://github.com/apache/fineract/commit/8c187f9d17) and [`75a4631d47`](https://github.com/apache/fineract/commit/75a4631d47) affect the boundary. Separate those from the ordinary case. |
| T | [`LoanChargeTaxIntegrationTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/LoanChargeTaxIntegrationTest.java) checks cumulative rounding. [`SavingsChargeTaxIntegrationTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/SavingsChargeTaxIntegrationTest.java) splits tax across zero and checks undo. | Rounding [`dd05ca2195`](https://github.com/apache/fineract/commit/dd05ca2195) and aggregation [`2923643348`](https://github.com/apache/fineract/commit/2923643348) need a configured tax base. |
| H | [`LoanReAmortizationIntegrationTest`](../../integration-tests/src/test/java/org/apache/fineract/integrationtests/loan/reamortization/LoanReAmortizationIntegrationTest.java) checks closure after payoff. | [`ad71d80a12`](https://github.com/apache/fineract/commit/ad71d80a12) reconciles charge flags to the summary. Determine payoff independently of the stale flag. |

Progressive allocation order changed in [`507e63435c`](https://github.com/apache/fineract/commit/507e63435c) and [`d6c1eac6da`](https://github.com/apache/fineract/commit/d6c1eac6da). A payment can reconcile perfectly under the wrong priority. Keep that as a separate candidate. Acceleration of maturity ([`74ff8f19bd`](https://github.com/apache/fineract/commit/74ff8f19bd)) can also change the payoff quote independently of mapping consistency.
