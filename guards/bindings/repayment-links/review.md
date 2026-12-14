# RBI repayment links

The [rule and cases](../../../specs/packages/loan-repayment-links.md) compare what a borrower paid with the receipt, the links and the change in the installments. The [driver](harness/Harness.java) reads all three from Fineract objects after each call.

## What runs

Each sequence starts on a new loan disbursed July 1, 2023, with a September 15 business date. Two saved installments, due July 31 and August 31, each owe 1 principal and 1 fee in USD. Payments dated July 15 are early. Those dated August 15 are late. The driver runs calls serially on one loan, with up to two payments and one undo. It excludes backdated payments.

| Event | Input and implementation | Observation |
| --- | --- | --- |
| `pay` | A borrower pays 1 to 5 whole units. The driver adds a repayment, passes the live overpayment balance to `processLatestTransaction` and gives the processed repayment an ID. This follows the latest-payment route in `LoanDownPaymentHandlerServiceImpl` without interest recalculation. | The driver compares paid amounts before and after the call. It reads principal, fees and excess from the receipt and the components of every link held by this payment. |
| `undo` | An adjustment reverses the specified repayment. The driver calls `LoanTransaction.reverse`, orders the survivors with `LoanTransactionComparator` and calls `reprocessLoanTransactions`. It saves replacement transactions returned in `ChangedTransactionDetail`, following `ReprocessLoanTransactionsServiceImpl`. | The driver reads the remaining live repayment and its links, both installments' paid amounts and whether any reversed repayment still holds a link. |

Both events reach `AbstractLoanRepaymentScheduleTransactionProcessor.processTransaction`. The RBI handlers can visit an installment twice. They combine allocations for that installment before `LoanTransaction.updateLoanTransactionToRepaymentScheduleMappings` replaces previously saved amounts. Replay can keep the saved repayment or reverse it and create a replacement.

The model describes a posting that changes only the latest payment. The driver stops if that posting removes or reverses a prior live payment or changes its observed links or receipt.

For each observed live payment, the driver sums principal and fees by installment, checks the schedule object, counts repeated installment references and compares each link's owner with the payment. A link outside the schedule, unexpected interest or penalties, or more than one survivor after undo stops the run.

## What the fixture supplies

[Build.java](harness/Build.java) compiles the [selected Java members](harness/plan.txt) from each Spex copy. [Extract.java](harness/Extract.java) uses JDK source positions to retain method bodies and remove framework annotations and unused dependencies. The processor, component arithmetic, transactions, mappings and installment payment logic come from that copy. Lombok 1.18.46 supplies generated methods. Its SHA-256 is checked whether it comes from the Maven repository, the guard cache or Maven Central. Set `MAVEN_REPO` to use only a local repository.

The [stand-ins](harness/stubs) provide the loan collections, business date and a 12-digit half-even money context. Fees are on the installments. On replay the schedule wrapper restores the original fee for each installment. Charge entities, fee assessment and charge payment records are outside this check. The driver assumes sequential calls and observes in-memory objects. It does not exercise persistence, locking, interest, penalties, refunds, waivers, other strategies or longer histories.

## How the five faults exercise the rule

- `principal-replaced-by-fee` restores the processor before [the fix](https://github.com/sublang-ai/fineract/pull/3). A late 4 pays both installments but loses the second principal link when the fee is processed.
- `fee-repeated-on-next-link` restores the allocation behavior before FINERACT-2993. A late 3 repeats the first fee on the second link. This older implementation also loses principal on a late 4. The separate overwrite fault tests that defect independently.
- `overpayment-not-recorded` loses the excess on an early 5.
- `reversal-keeps-links` leaves links on a reversed payment when the first of two payments is undone.
- `replayed-link-kept-on-copy` leaves the replayed link attached to the temporary transaction instead of its live owner.

The [native tests](../../../fineract-provider/src/test/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessorTest.java) also cover future interest and separate installments with the same due date.
