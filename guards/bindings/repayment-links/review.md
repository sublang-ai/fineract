# RBI repayment links

The [rule and cases](../../../specs/packages/loan-repayment-links.md) compare what a borrower paid with the receipt, the links and the change in the installments. The [driver](harness/Harness.java) reads all three from Fineract objects after each call.

## What runs

Each sequence starts on a new loan disbursed July 1, 2023, with a September 15 business date. Two saved installments, due July 31 and August 31, each owe 1 principal and 1 fee in USD. Payments dated July 15 are early. Those dated August 15 are late. The driver runs calls serially on one loan, with up to two payments and one undo. It excludes backdated payments.

| Event | Input and implementation | Observation |
| --- | --- | --- |
| `pay` | A borrower pays 1 to 5 whole units. The driver adds a repayment, passes the live overpayment balance to `processLatestTransaction` and gives the processed repayment an ID. This follows the latest-payment route in `LoanDownPaymentHandlerServiceImpl` without interest recalculation. | The driver compares paid amounts before and after the call. It reads principal, fees and excess from the receipt and the components of every link held by this payment. |
| `undo` | An adjustment reverses the specified repayment. The driver calls `LoanTransaction.reverse`, orders the survivors with `LoanTransactionComparator` and calls `reprocessLoanTransactions`. It saves replacement transactions returned in `ChangedTransactionDetail`, following `ReprocessLoanTransactionsServiceImpl`. | The driver reads the remaining live repayment and its links, both installments' paid amounts and whether any reversed repayment still holds a link. |

Both events reach `AbstractLoanRepaymentScheduleTransactionProcessor.processTransaction` when there is a payment to allocate. Early payments cover fee then principal per installment. A late payment can cover future principal before future fees, visiting that installment twice. The RBI handlers combine allocations before `LoanTransaction.updateLoanTransactionToRepaymentScheduleMappings` replaces previously saved amounts. Replay resets both installments. With no survivor they remain unpaid.

The model describes a posting that changes only the latest payment. The driver stops if that posting removes or reverses a prior live payment or changes its observed links or receipt.

For each observed live payment, the driver sums principal and fees by installment, checks the schedule object, counts repeated installment references and compares each link's owner with the payment. A link outside the schedule, unexpected interest or penalties, or more than one survivor after undo stops the run.

## What the adjustment tests add

The driver uses `reverse()`. [AdjustmentReplayTest](harness/AdjustmentReplayTest.java) follows the domain calls in `LoanAdjustmentServiceImpl.adjustExistingTransaction`. It passes a reversal ID to `reverse(ExternalId)`, marks the repayment manually adjusted and then uses the same replay and observations as the driver. Each test records two postings and an undo. It also checks the reversal ID and which transaction survives by identity.

- `moveLinksInPlace` undoes an early 2 after a late 2. The later payment retains its 1 principal and 1 fee, so replay updates its links in place from installment two to one.
- `replaceOverpayment` changes just the late amount to 3. Replay replaces that payment as the excess falls from 1 to 0. The replacement links 1 principal to each installment and 1 fee to the first.

TLC matched all six test records alongside the driver's 948. With `adjustment-keeps-links`, the driver still matched and the Java assertions passed. TLC forbade the third record in both tests because the undone repayment kept a link. The driver alone exposed `principal-replaced-by-fee` on a late 4.

The [RBI unit tests](../../../fineract-provider/src/test/java/org/apache/fineract/portfolio/loanaccount/domain/transactionprocessor/impl/RBILoanRepaymentScheduleTransactionProcessorTest.java) already exercise the driver's late 3 and 4. Their same-date and interest examples fall outside this declaration. `LoanAdjustmentServiceImplTest` mocks the repayment and `ClientLoanIntegrationTest.testRBIPaymentStrategy` checks schedule balances. Neither sees the old links after an adjustment.

## What the fixture supplies

[Build.java](harness/Build.java) compiles the [selected Java members](harness/plan.txt) from each Spex copy. [Extract.java](harness/Extract.java) uses JDK source positions to retain method bodies and remove framework annotations and unused dependencies. The processor, component arithmetic, transactions, mappings and installment payment logic come from that copy. Lombok 1.18.46 supplies generated methods. Its SHA-256 is checked whether it comes from the Maven repository, the guard cache or Maven Central. Set `MAVEN_REPO` to use only a local repository.

The test and recorder compile against that copy's classes. Both JVMs use only those classes. The [stand-ins](harness/stubs) provide loan collections, external IDs, business date and a 12-digit half-even money context. The schedule wrapper restores the original installment fees on replay. Service orchestration, charge entities, fee assessment, locking, interest, penalties, refunds, waivers, other strategies and longer histories are untested. In-memory observations after each call cannot see transient link mutations or changes during persistence.

## How the faults exercise the rule

- `principal-replaced-by-fee` restores the processor before [the fix](https://github.com/sublang-ai/fineract/pull/3). A late 4 pays both installments but loses the second principal link when the fee is processed.
- `fee-repeated-on-next-link` restores the allocation behavior before FINERACT-2993. A late 3 repeats the first fee on the second link. This older implementation also loses principal on a late 4. The separate overwrite fault tests that defect independently.
- `overpayment-not-recorded` loses the excess on an early 5.
- `reversal-keeps-links` leaves links on a reversed payment when the first of two payments is undone.
- `replayed-link-kept-on-copy` leaves the replayed link attached to the temporary transaction instead of its live owner.
- `adjustment-keeps-links` omits link cleanup only in the reversal-ID overload.

## loan-repayment-links-3

This revision adds the [account](account.md) and compares it with the guard. It changes nothing the guard checks.

### Outstanding

- The guard starts with a successful latest posting or undo on one RBI loan. It misses which loan, strategy, receipt and live set are selected, whether the request succeeds and whether backdating, adjustments or recalculation send it through replay. That leaves when the rule applies and which payments must reconcile unchecked.
- Exact due dates, several overdue periods, longer schedules, unequal or single-component balances, independent completion flags and currency rounding can change what each visit pays. The links, receipt portions and excess for those allocations are unchecked.
- With equal dates, missing IDs or copied periods, different searches can pick different installments or links. The guard cannot check the destination, owner or uniqueness of each link then.
- A posting reports only the new receipt. After undo at most one survives. The driver stops on an observed change to the prior receipt, but the model cannot judge that change. It misses the order in which survivors take a fee, each one's allocation and their combined paid amounts. Owners can change without changing the sum.
- Replay predicts final amounts in the same slot. It cannot check the choice to reverse and replace, which old receipt lost its links, which new one owns them, or what a later posting or undo of that replacement sees.
- Changed charges, regenerated schedules, extra replay passes and other writers can alter the next payment's starting balances or move links. Agreement after those changes is unchecked. Refunds, charge payments, down payments and credits also leave the post-undo sum in question.
- Imports, batches, transfers, retries and jobs can change which payments reach the loan and which survive failure. Overlapping reads, flushes, conflicts and rollback leave reconciliation against the committed live set and removal of reversed links unchecked.

### Gaps in the evidence

- The driver and adjustment tests bypass the posting and adjustment services. The fixture uses `repayment` where booking uses `repaymentType` with the ordinary type, omitting the office, payment details and real external reference. They assign IDs, supply no charges and restore fixed fees. They cannot show actual selection, fee reconstruction, transfer redirection or the saved result after commit. The five declared production files cover the processor and domain objects. Copying supporting sources does not exercise the service callers. No independent reload of receipts, both ends of the links and paid balances on PostgreSQL, MariaDB or MySQL is recorded here.
- The driver reads portions and excess against the submitted amount. It reads neither the receipt's own amount nor the link's stored total. The undo effect has no survivor ID or count. Only the two adjustment histories above check identity and use the reversal reference. Other undos use plain reversal.
- No approved case singles out undo of the only payment, changed portions requiring replacement or stale links on the replaced original, a duplicate with correct sums, or a wrong destination with correct receipt totals. The model can show the amounts and link errors in these histories. The replacement test checks the survivor separately. No kept fault isolates a duplicate with correct sums.
- The ten cases also omit equal dates, payment exactly due or after both dates, longer schedules, multiple survivors, further work after replay with a survivor, changed fees or schedules and competing writes. These need distinctions the model lacks.

### Where the account fits

“In the model” below describes what the two translations keep today. “Outstanding” marks work still needed in the model. The open questions about possible histories are separate. The account's **Where read** lists the sources by entry.

| Entries | In the model | Outstanding |
| --- | --- | --- |
| H1, I1, R1 | One loan already using RBI. | Loan identity, status, version and settings. The first registered match, missing or disabled strategy, error or fallback decide which processor runs. |
| H2, I4 | Two ordered balances, early or late, completion inferred from amounts paid. | Actual positions, dates, exact and nearest matches, all overdue periods, credits, waivers and completion after a reset. |
| H3, H6, O13 | Two posting positions with amount, date class and live flag. Each allocation carries the remainder through the visits and reports excess. | Receipt IDs, types, ordering and replacement pairs, the proposed links and running excess that a later credit can consume. |
| H4, O10–O11, I5–I6 | Component sums per period and flags for duplicate and foreign links. | Which proposal or stored link is found first, created, overwritten or dropped, including zero totals and several matches. Both endpoints matter. |
| O5–O9, R4 | Both walks keep partial payments, skip paid periods and combine the second visit. See `a.tla:36–79` and `b.tla:34–62` in the guard's translations. | Other dates, balances and object identities, fractional amounts and rounding positive amounts to a configured multiple in zero-decimal currencies (`Money.java:48–52`). |
| O14, I3, R5 | Undo starts fresh and applies the other payment if live. The driver supplies dates and sorts the survivors. | Business date, latest qualifying date, actual schedule, charges, live set, ties in replay order and separately appended transactions. |
| O15–O18 | A replayed payment gives its final links, portions and excess. | New receipt versus trial copy, comparison of amount and five portions, reversal or retention, later refund refusal and replacement identity. |
| O20–O21, I2 | Undo picks a posted position and reports whether any reversed receipt holds links. | Resolve account, loan and receipt keys, handle missing or wrong-loan targets, access and transfer restrictions, and follow each reversal separately. |
| T2 | Each call sees the preceding call's paid amounts or replay reset. | Separate calls can work on different views. There is no event between reading and changing the supplied objects. |

The following entries have work outstanding in the model. Where several paths reach the same call, the table gives what happens before or after it that the call alone cannot show.

| Entries | Path and difference |
| --- | --- |
| H7, O1–O3, T4, R6 | The command reaches `pay` through validation, payment details and booking. A stored result, busy command, retry, approval rollback or independent key can mean different numbers of postings. Job lock records give no guarantee that all writers take the lock. |
| O4 | `pay` takes only the latest branch. The service reads the maximum before adding the candidate, checks the disbursement date and may go straight to O14 or replay again after allocation. A backdated payment can therefore change the next latest posting (`LoanDownPaymentHandlerServiceImpl.java:95–110,131–167`). |
| H5, O12, I7 | The fixture takes the fee from the installment and has no charge records to update. Actual charges compete by date, recurring period and tie order. Paying one changes what remains for the next walk. Replay can extend an additional period instead of adding one (`SingleLoanChargeRepaymentScheduleProcessingWrapper.java:243–259`). |
| O19, T6 | Undo attaches live changes in memory. Production can fail before the last-period check if every period is a down payment or the schedule is empty, remove a final empty additional period, change completion, save replacements and replay again after restoring fee refunds (`LoanRepaymentScheduleProcessingWrapper.java:49–51`, `ReprocessLoanTransactionsServiceImpl.java:134–196`). |
| O22, T1, T3, R2–R3 | The handler and success update share a transaction. Initial command storage and error recording can be separate. A posting can finish between target and loan reads or after replay selection but before flush. A charge or schedule change can intervene too. The loan version alone does not settle child writes, visibility, orphan removal or which work commits (`CommandSourceService.java:203–210`, `SynchronousCommandProcessingService.java:151–167,245–260`). |
| O23, I9 | Keep the command key, parent and child choices, the pending check lookup and late flush, and the lookup of a live incoming transfer by old receipt ID before redirecting it (`LoanAccountTransfersServiceImpl.java:37–42`). Leave out the check status itself. The loop reads completion and writes the check alone (`LoanAccountDomainServiceJpa.java:312–329`). |
| O24 | Like zero adjustment, a positive correction reverses the target. It also adds a dated candidate to O4 and saves it, changing the replay set. |
| O25–O27, T5 | Import reaches O1 row by row and catches each failure. A sheet validates the first nonempty row before successive O3 calls. Group work reads the parent and child numbers before calling the repayment service in order. Earlier writes and a later failure need not have the same outcome across these routes. |
| O28–O30 | Savings withdrawal precedes O3. A standing transfer first claims the date and can skip the call. A top-up first disburses the source loan. Both transfers link the receipt to its source and return transfer details IDs. The standing instruction runner ignores the ID and returns a Boolean (`StandingInstructionExecutionServiceImpl.java:39–64`, `AccountTransfersWritePlatformServiceImpl.java:397–400,498,519–536`). |
| O31 | Transfer undo reverses the withdrawal first, takes the linked receipt directly into O20 past the ordinary transfer exclusion, then reverses the transfer (`AccountTransfersWritePlatformServiceImpl.java:570–580`). |
| O32–O33, I8 | Regeneration and copying both match by position and remove missing periods. Copying can retain an equal-valued link from another receipt. Follow both ends through save and subsequent replay (`LoanRepaymentScheduleInstallment.java:1325–1341`). |
| O34 | The calculation walk shares O5 through O11 but skips charge payment and excess recording. Keep any resulting schedule used later. The generator also calls full replay directly. |
| O35 | The saved sequence has its own order and new entries follow it. Both variants reach O14, but the shorter route omits change handling and refund restoration (`ReprocessLoanTransactionsServiceImpl.java:76–89`). |
| O36 | Specific charges go first in O14. The first associated charge selects penalty or fee on the installment, while the detail's flag goes to charge handling. This can change what remains for ordinary payments (`LoanTransaction.java:835–841`). |
| O37, O40 | Adding or waiving a charge changes obligations. A waiver can rebuild period charges alone or replay after a paid charge. Both paths can change later allocations. |
| O41–O42 | Day-end work supplies a loan, the job selects loans by number. Both reach charge application, which can add a period, regenerate, replay and flush. |
| O43–O45 | A charge adjustment takes latest processing or O35. An active-loan refund reduces paid amounts and has its own links. A chargeback can consume excess and change principal or periods. Keep each contribution apart during replay. |
| O46 | Foreclosure can replace periods and send a marked payment through O4 to replay. A later operation can see a different schedule. |
| O47–O48 | Full disbursement undo reverses transactions and resets periods. Only repayment-like transactions other than charge refunds trigger the later-refund query. Last-tranche undo selects particular types, leaves ordinary repayments out of the reversal list, then regenerates and replays (`LoanChargeValidator.java:105–110`, `LoanDisbursementWritePlatformServiceImpl.java:1286–1294,1320–1329`). |
| O49–O51 | Charge-off uses O35 after recalculation or processes the charge-off as latest before appending it. Undo of charge-off and undo of write-off reach O14 with different remaining transactions and possibly regenerated periods (`LoanClosureWritePlatformServiceImpl.java:529–540,614,789–800`). |

### What the shared steps keep

- O6 uses O7 on a future period. O8 can pay that period's principal first. Both translations carry the reduced balance into the fee visit. With two periods due together, O10 compares objects while O11 needs a matching date and non-null ID. The fixture cannot separate those tests (`RBILoanRepaymentScheduleTransactionProcessor.java:232–244`, `LoanTransaction.java:988–1019`).
- O15 and O16 reuse the latest allocation after reset. O17 moves links on the original and O18 replaces it. Both become one survivor in `undo` (`a.tla:87–115`, `b.tla:90–103`). With three payments, undoing the first can leave two competing for a fee. A replacement takes the business date as submission date, which can reorder equal-date survivors next time (`LoanTransaction.java:332–336,481–499`, `LoanTransactionComparator.java:42–48`).
- O20 and replay reversal share O21. The reference overload calls plain reversal before setting the reference (`LoanTransaction.java:584–593`). The same cleanup flag covers both. Only the adjustment tests add the reference and manual marking. Neither route in the harness checks refusal after payment details are saved (`LoanAdjustmentServiceImpl.java:202–210,277–281`).

### Left out

- O38–O39 as intervening edits on a live loan. Both require pending approval. The update also requires active membership for the amount change. Initial charges still count under H5 (`LoanChargeAddUpdateWritePlatformService.java:237–252,286–295`).
- O52 as a durable posting or undo. Its historical calculation clears managed records and requests rollback in `finally` (`LoanPointInTimeServiceImpl.java:94–97`).
- O53 as an allocation. It filters links and sums only interest, zero here. It changes no principal or fee (`LoanPeriodicAccrualServiceImpl.java:467–469`).

### Open histories

- O31 with O47–O48. Bulk transfer reversal can reverse and save a linked transaction without local replay (`AccountTransfersWritePlatformServiceImpl.java:307–325`, `LoanAccountDomainServiceJpa.java:566–577`). Full undo rejects an open top-up (`LoanDownPaymentTransactionValidator.java:111–123,225–227`). Whether an allowed outer call can leave a different destination loan's paid balances unreconciled remains open.
- O34 with a later save. Some calculations use copies, but the generator also replays repository results (`AbstractCumulativeLoanScheduleGenerator.java:2164–2169,2774–2777`). Whether changes to those receipts can reach a later save and affect live links or excess remains open.
- O52–O53 with T1–T3, T6 and R2–R3. Whether loading associations, flushing or taking locks changes what a competing posting or undo sees remains open. Agreement with that call's view of the live links is unchecked.

### Questions for the person (as read, no run has shown it)

- After two early payments on an active loan, a refund of 1 and an undo, could a surviving payment of 2 still link 1 principal and 1 fee while only the fee remains paid? The refund subtracts principal first and records positive portions on its own link (`RBILoanRepaymentScheduleTransactionProcessor.java:265–289`). That would leave ordinary links above paid principal. Which payments count after a refund, charge payment, down payment or credit, and with what sign? Which mixed histories does the rule cover?
- Do positive corrections, savings-transfer adjustments and bulk reversals each count as an undo? If a bulk reversal reaches another loan, who restores that loan's paid balances?
- When must agreement be visible, during the call, at completion, after commit and independent reload, or at more than one of those points?
- If replay changes the distribution but leaves portions equal, must the original receipt number survive as the test expects?
- Must the separately stored link total also equal its components?

### Histories from the guard selection study

The [study](../../../docs/guard-selection/README.md) sought an independent comparison of persisted receipts, links and balances. The driver compares those views in memory. It can expose the equivalent of 10 paid to one period and linked to another despite a correct total. Agreement alone cannot settle payment priority.

The RBI late handler test applies 240 of 300 and returns 60. The full processor example leaves 40 after future interest. Early 5 checks excess here. Interest and penalties fall outside the rule. The [earlier trial](../../../docs/guard-selection/implementations.md) with a principal-only future period missed the fee visit. The native equal-date test separates two saved periods, a difference the two historical patches above cannot exercise on this fixture.

The [replay report](../../../docs/guard-selection/replay/FINERACT-2993.md) records the repeated fee and overwritten principal separately and reports 345 steps, 954 matching records and six caught faults after the repair. The earlier implementation report counted five faults. The sixth, adjustment-specific cleanup, needs the probe. These are earlier results.

The [history](../../../docs/guard-selection/history/cases.md) also lists FINERACT-2990, an early 100 mapped as zero on a second application under HeavensFamily, outside RBI. The [re-age example](../../../docs/guard-selection/evidence.md) uses another strategy and mocks. Neither that ownership handover nor the selective reset without replay in FINERACT-3204 is exercised here.
