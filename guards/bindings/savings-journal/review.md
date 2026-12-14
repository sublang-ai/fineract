<!-- SPDX-License-Identifier: Apache-2.0 -->

# Savings journal binding

## savings-journal-4

The boundary is the change to journal rows in the fixture after a successful operation.
The driver uses a new JVM per event. All events get a fresh ledger and account, so every input is legal and all translations return to the fresh state.
No serialization across requests is claimed.
The calls within one event follow the synchronous Java call stack.
The rule concerns completion, so a temporary change undone before return is outside the observation.

### Production paths

- **close** invokes DepositAccountDomainServiceJpa.handleFDAccountPreMatureClosure for cash closure type 100 on 1 April 2026.
  The fixture supplies a booked deposit of 100 and no fees.
  The interest service reads the caller's interest flag after the opening ID snapshot and optionally adds an unflushed credit of 7.
  The actual handleClosureWithdrawal flushes the account, takes its own snapshots, then calls handleWithdrawal through both services.
  SavingsAccountDomainServiceJpa snapshots the IDs, asks the account to withdraw its balance, saves the transaction and sends the nested journal request.
  The closure adds the newly seen IDs to the outer snapshot and submits another request after saving the account.
  This explains the payout and optional interest fields in Effect.
  Losing the exclusion gives two balanced payouts, skipping the inner request loses the payout, and excluding all IDs loses the interest.
- **reconcile** in the driver invokes SavingsAccount.deriveAccountingBridgeData and JournalEntryWritePlatformServiceImpl.createJournalEntriesForSavings directly.
  The caller supplies split and stage before the call.
  The fixture supplies 7 interest with overdraft amount 0 or 5, a persistent ID, and the opening snapshots and journal rows below.
  Stages represent independent snapshots, so replay here means re-examining an already accounted movement against an updated snapshot.
  It does not test resubmission of stale bridge data or command idempotency.

| Stage | Opening IDs | Opening reversed IDs | Prior rows | Current movement | Effect source |
| --- | --- | --- | --- | --- | --- |
| 0 | empty | empty | none | live | New ID reaches the cash processor and SavingsInterestPostingLegs.legsFor |
| 1 | credit | empty | original | live | Existing ID excluded |
| 2 | credit | empty | original | reversed | New reversal reaches createJournalEntriesForReversedSavingsTransaction |
| 3 | credit | credit | original and mirror | reversed | Both tests for inclusion fail |

Both driver paths execute the production bridge, writer, AccountingProcessorHelperImpl.populateSavingsDtoFromMap and CashBasedAccountingProcessorForSavings.
The processor calls production helper methods through debit and credit creation and persistence, or mirrors the rows retrieved for the transaction.
All writers share the ledger.
The fixture implements save, flush and saveAndFlush and returns the system rows for the specified transaction ID.
It has no manual rows or separately flagged reversed journal entries.

### Measurement and rule

Journal.Delta copies immutable entries before the operation and subtracts them one at a time after the final return.
A missing old entry or unmatched new entry sets other.
For each movement it consumes disjoint debit and credit pairs, matching both transaction references, account ID, office, GL, currency, date, side and numeric amount.
Counts saturate at two.
This also exposes a wrong transaction reference and an orphan debit even if aggregate totals or pair counts alone would miss them.

When covers each completed operation and While holds on these cash fixtures.
For Shall, savings-journal-1 requires the payout from control to reference and each interest portion from expense to its own control.
The independent comparison uses the product mapping numbers in AccountingConstants.CashAccountsForSavings.
Savings-journal-2 requires opposite sides for stage 2 and zero rows at stages 1 and 3.
Prior interest rows use GL accounts 103, 111 and 102 for expense, overdraft and savings.
Their reversal must use those original accounts even after the mapping changes to 3, 11 and 2.
Savings-journal-3 requires exact multiplicities and no residue across both writers.
The split and replay faults exercise individual portions and snapshot membership separately.

### Build and limits

Build.java uses the JDK parser to copy complete named method declarations, the transaction prefixes and the leg record from the declared sources into Journal.java.in placeholders.
It compiles the production JournalEntryType enum with the fixture.
It compiles a new file under compiled with annotation processing disabled and only that output directory on the classpath.
The JS module invokes that classpath relative to its own copy.
The transaction map fields match SavingsAccountTransaction.toMapData for transactions without payment detail, charges or tax.
The withdrawal flags follow the five-argument SavingsTransactionBooleanValues constructor.
The fixture supplies successful validation, fixed configuration and date, cash processor selection, no transfer or funding records, no holds, no further interest recalculation effects, inert notifications and one GL per mapping.
Its repository assigns stable IDs on flush.
Mapped journal objects are immutable records.
Annotations are inert and the random withdrawal reference has no journal effect here.

This exercises the selected Java writers with typed collaborators, without Spring, JPA, a database, or a full product build.
It cannot establish transaction isolation, rollback, commit durability, event listener behavior, or correctness of the supplied interest, balance or ID generation.
It excludes concurrent processing, ordinary maturity and recurring deposits, transfers, accrual accounting, taxes, charges, backdated operations and other direct writers.
The driver exercises two closure inputs and eight interest snapshots.
The models abstract the final multiset for these fixtures and do not establish general exactly-once behavior.

### Reentry for savings-journal-4

`FixedDepositTest.testFixedDepositAccountPrematureClosureDoesNotDuplicateJournalEntries` checks real closure rows through a running server. That server would not load the guard's faulty copies.
`SavingsInterestPostingLegsTest` checks the split, and `CashBasedAccountingProcessorForSavingsTest` verifies calls to a mocked helper. Neither checks which movement the bridge includes after an earlier cancellation.

Keep the driver for all stages and nested closure. Add `InterestReversalTest` for two fresh stage 2 calls.
`reverseAfterDepositCancellation` and `reverseSplitAfterDepositCancellation` start with a booked credit and an unrelated cancelled deposit with both original and mirror rows.
They take the account's actual opening ID snapshots before reversing just the credit.
The probe reads the flushed delta for that ID and checks preservation of all prior rows.
The regular credit gets one mirror pair, the split gets both, and there are no other changes.
`first-reversal-only` mistakes a nonempty prior reversal set for membership. The driver sees no difference. The new histories identify the missing mirror rows.

### Scheduled interest corrections

The Post Interest For Savings job bypasses the bridge. `SavingsInterestPostingJobIntegrationTest.testPostInterestJobWithholdsTaxAndBooksJournalEntries` exercises a correction with a replacement on a server.
`SavingsSchedularInterestPosterReversalTest` also checks a zero correction, mixed account versions and reruns at the JDBC boundary.
Neither runs in the guard's copied fixture.

`ScheduledReversalTest` calls the copied `SavingsSchedularInterestPoster.batchUpdate` with a booked cash credit of 7 and no replacement to insert.
The account DTO's two ID collectors run before the correction. The transaction DTO's `reverse()` runs after that snapshot for stage 2 and before it for stage 3.
`scheduledCorrectionRegular` and `scheduledCorrectionSplit` observe one pair of 7 or separate pairs of 5 and 2. `scheduledRerunRegular` and `scheduledRerunSplit` start with both the originals and their mirrors and observe no additional rows.
The driver alone cannot expose a job that gates journal writes on a new transaction (`scheduled-no-insert`) or ignores previously reversed IDs (`scheduled-replay`).

`scheduledReversedTransientCopy` uses the two reversed interest rows from a split correction to zero.
Balance recalculation removes the overdraft allocation by replacing the booked 7 with an unsaved copy. The period calculation then reverses that copy too.
Only the booked 5 and 2 have original entries to mirror. The probe omits the unaffected deposit and zero placeholder.
The `scheduled-transient-copy` fault admits the cancelled copy as a new posting. Its extra pair of 7 under a fresh ID leaves both expected mirrors intact but sets `other`.

The JDBC stand-in reads the stored rows for the requested transaction ID and applies the writer’s insert parameters by SQL column name to the same in-memory ledger.
For a savings insert it assigns an ID and looks it up by the writer’s `ref_no`, matching `SavingsAccountTransactionReadServiceImpl.retrieveAllTransactionData`.
The job calls its own `glAccountId`, `addJournalEntryPair` and `journalEntryParams` for new interest.
`Delta` checks both transaction identifiers, the savings account, the old GL mappings and office 9 even though the current office is 19.
The stand-in accepts summary and transaction updates at the supplied version. The tests supply the calculation result and check the journal delta only.
They do not execute SQL, select accounts, run the scheduler, calculate interest, exercise a live replacement or retry a transaction.
