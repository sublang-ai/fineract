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

### Account of savings-journal-3

This revision changes nothing the guard checks. The [account](account.md) describes more histories than the two fresh events in `binding.yaml:19–41` can distinguish.

#### Outstanding

- A correction from 7 to 8 needs all the old opposites and the new set under its own ID together. Separate calls miss either half lost or posted under the other's ID.
- Other amounts, a credit used entirely to repay overdraft, changed portions, zero or negative results and replacement chains leave the number, amounts and destinations of new pairs and the old rows due unchecked.
- Several movements together, separate reversal records, cancelled copies and accompanying tax or charge work can change which rows are due or extra, including when another movement admits the account to a batch.
- Full, relaxed and trimmed histories, same-date choices, changing dates, settings, rates and rounding can change which ID is new, unchanged or newly reversed. The guard takes that choice as given.
- Other commands, nested transfers and maturity work can change those sets or post before a shared pass. The combined rows for any covered update through them remain unchecked.
- At closure a reversal inside withdrawal would exercise the second exclusion set. Whether the outer pass repeats its opposites is unchecked.
- Channel overrides, missing or competing mappings, branch closures and changed offices leave successful completion and the accounts used for payout and interest unchecked beyond the fixture.
- Missing or competing reference matches, different row shapes across writers and missing, extra or previously mirrored label matches leave movement identity and the exact original rows to reverse unchecked.
- Equal rows replaced under new row IDs and changes to maintenance fields escape the comparison of earlier rows.
- Overlapping reads and writes, lock waits, stale versions and mixed batch results leave the opening snapshot, which accounts succeed and the total across writers unchecked.
- Command replay, failed flush or commit, rollback and retry with fresh or retained objects leave omissions, repeats and preservation across attempts unchecked.

#### Evidence gaps

The driver reaches all four stages for both allocations. The scheduled probes reach only stages 2 and 3 (`ScheduledReversalTest.java:64–74`). Neither a new live credit nor an unchanged one is observed there, regular or split.
The ledger supplies IDs, mappings, original rows and successful updates. The guard uses no PostgreSQL, MySQL or MariaDB instance to show selection, cascading flush, isolation, rollback or commit. Closing balances, withdrawal creation and calculation results are supplied.
The twelve cases in `specs/packages/savings-journal.md:35–46` name no combined correction, full overdraft allocation or loss of an earlier row. No fault specifically destroys an earlier row.
Outside closure, the regular new, newly reversed and already reversed snapshots lack their own cases. No case singles out changed mappings or office, a prior unrelated cancellation, a cancelled copy, an orphan leg or a wrong ID.

#### Where the entries belong

“In the model” below names what the two events keep. “Outstanding for the model” marks what still needs to be represented. Open questions concern reachability or meaning. Nobody has agreed to drop the outstanding work.

| Entries | Place and reason |
| --- | --- |
| H1 | In the model as a successful cash operation with a fixed balance for closure. Account selection, status, dates, deposit kind, versions and changes of office or currency remain outstanding. |
| H2, H3, I2 | In the model through `interest`, `split` and `stage`, including membership of the credit in each opening set. Outstanding are absent IDs and shared references, holds, transfer links, multiple movements and the history that produced the sets. |
| H4, I4, R6 | In the model for the fixed cash roles and amounts. Outstanding are the dates, configuration, mapping lookups and accounting closures that determine eligibility and routing. |
| H5, I5 | In the model through disjoint pair counts and `other`. The fixture compares row values including both links. Selection by label and flags, different originals and persistent row identity remain outstanding. |
| H6, O1, I7, R7 | Outstanding for the model. A saved result can stop a command before posting. A new key or job can execute again. Neither excludes another writer. |
| O2–O6, T3 | In the model as `close`, with interest before withdrawal, inner and outer snapshots and one combined delta. A change to the reversed set and actual recalculation remain outstanding. |
| O7–O9, O22 | Outstanding for the model before `reconcile`. Account, as-of and close-of-business calls differ in history, date, rate test and saving before the bridge. |
| O10, O11, I3 | Outstanding for the model. Calculation, first matching date and kind, tax selection and replacement decide which movements reach the snapshots. The external ID alone is left out of selection. The bridge tests numeric IDs (`SavingsAccount.java:1730–1739`). |
| O12–O15 | In the model for bridge inclusion, payout, regular and split legs and their opposites. Transfer classification, separate reversal records and other allocations remain outstanding. |
| O16–O18, I1, T4 | Outstanding for the model. Page and history selection, calculation, version checks and admission decide which accounts and movements reach the batch. |
| O19, O20 | In the model as the same four stages as the bridge. The scheduled insertion, mapping gate and original-row lookup need their own decisions. |
| O21 | Outstanding for the model. Withholding can affect the balance and add rows. The job nets reversals by GL without testing the opening reversed set (`SavingsSchedularInterestPoster.java:165–170,286–307`). |
| O23, O51–O54 | Left out as payout triggers. Transfer, recurring and ordinary or maturity closure fail the early fixed cash condition (`specs/packages/savings-journal.md:27`). Their interest and interference remain outstanding. |
| O24, O25 | Outstanding for the model. Explicit deposit posting uses full sets and deposit posting limits. |
| O26, O42 | Outstanding for the model. Calculation can replace a movement and only the savings action calls the journal here. |
| O27–O30, O49, O50 | Outstanding for the model. Funding, withdrawal, reversal, undo and adjustment change history before recalculation, sometimes for several movements at once. |
| O31, O32, O40, O41 | Outstanding for the model. Waiver and payment select different histories and dates before interest work. |
| O33–O35 | Outstanding for the model. Activation can post opening funds before charges and change exclusions. |
| O36–O39 | Outstanding for the model. Deposit undo and adjustment can change old and replacement IDs under different maturity limits. |
| O43, O44 | Outstanding for the model. Maturity updates interest and can separate journal passes with fresh snapshots. |
| O45, O46 | Left out for posting values. The updates set only calculation, running balance and audit fields (`JournalEntryRunningBalanceUpdateServiceImpl.java:164–165,212–217`). Preservation of those fields is open. |
| O47, O48 | Left out. Both require pending applications and delete notes and the account without a journal delete (`SavingsApplicationProcessWritePlatformServiceJpaRepositoryImpl.java:386–403`, `DepositApplicationProcessWritePlatformServiceJpaRepositoryImpl.java:578–599`). |
| I6, R4 | Outstanding for the model. Generated IDs, missing or competing results and the last match for a reference determine the link. The fixture supplies one ID per inserted reference. |
| T1, T2, T7, R1, R3 | Outstanding for the model. Account and movement locks, related accounts, parent versions and child writes affect what a later pass sees. |
| T5, R2 | Outstanding for the model. Reads of originals precede saves or a batch. Requested isolation, visibility, update counts and transaction outcome matter to the combined delta. |
| T6, R5 | In the model only for a fresh snapshot of an already reversed credit. Outstanding are re-execution and worker reuse with accumulated IDs and results. |

#### Paths sharing a check

- O2–O6 share `close`. The flush gives O3's credit an ID before O4 and O5 read their sets. O5 posts the withdrawal through O12 and O13. O4 adds only the differences so O6 still posts the credit through O12 and O14 (`DepositAccountDomainServiceJpa.java:501–513,572–585`). Both passes use one ledger. A prior-period repost needs a later posting, while closure checks the last transaction date (`SavingsAccount.java:1214–1233`, `FixedDepositAccount.java:307–315`). Whether allocation recalculation can still reverse a booked movement during a successful withdrawal is open.
- O7 and O8 enter O9 with the selected list and optional manual date. O22 brings an already loaded full history. O9 gates on rates, snapshots, runs O10 and O11 and flushes. The driver starts at O12. A different cutoff balance, an earlier same-date match or a write before flush can change the ID selected. O31 uses the due date for waiver and loads through the charge without the scoped account lock. Even without a pivot date the cutoff movement query requests a write lock (`SavingsAccountTransactionRepository.java:44–55`).
- O16 reads before the worker. The assembler can discard the prefix through the first live posting or the entire list (`SavingsAccountAssembler.java:396–418`). O17 can split periods on overdraft permission and a receivable mapping, but typed lookup also checks deposit kind (`SavingsAccountInterestPostingServiceImpl.java:98–105,334–365`). A zero stored portion can change in place in O10 while O17 can replace the identified movement (`SavingsAccount.java:784–817`, `SavingsAccountInterestPostingServiceImpl.java:574–593`). Equal final amounts need not imply equal opposites.
- O19 and O20 share O14 and O15's `reconcile` effect. Both translations use bridge selection (`a.tla:79–90`, `b.tla:67–80`). O18 first admits accounts with work and skips zero update counts. A rival can commit after O16 and before the versioned summary update. Movement updates use ID alone (`SavingsSchedularInterestPoster.java:339–345,412–453,496–506`). Neither a stale account beside a successful one nor a rerun alongside new work reduces to a lone stage.
- O14 and O19 use `SavingsInterestPostingLegs.java:43–65`. With no remainder only the overdraft pair is due. O13 can use a payment-specific reference (`AccountingProcessorHelperImpl.java:1334–1358`). A balanced pair can still use the wrong GL.
- O15 reads by label before individual saves. O20 reads before batch insertion. Both filter out manual and reversed rows (`JournalEntryRepository.java:33–34`, `SavingsSchedularInterestPoster.java:262–276`). Neither query locks the label explicitly. A later read could also match earlier opposites. The job writes the side value as entity type, while the fixture seeds 2 on both sides (`SavingsSchedularInterestPoster.java:315–332`, `Journal.java.in:341–355`). Neither writer reverses the other's actual output here.
- The bridge probe adds an unrelated cancelled deposit before stage 2. Its ID cannot stand for the credit's membership. The scheduled probe adds a reversed unsaved copy, which has neither a live insertion nor an identified original to mirror (`SavingsSchedularInterestPoster.java:246–255`). Both keep the same expected pairs. `other` catches extra rows. Neither history persists into the next event.
- O24 and O25 use O11 and deposit O12 without O9's rate gate. O26 runs O10 and journals after flushing. O42 saves after O10. O27 and O50 add a movement before choosing O11 or O10. O28 and O49 can supply separate reversal records or a group sharing a reference. O29 and O30 undo or replace before the same choice. O36–O39 do so with deposit dates. O32's callers pass cutoff off and use the payment date. O40 and O41 use full deposit sets before waiver or payment. None of these earlier decisions follows from O12 alone.
- O33–O35 can nest O27 before later charges. O23 uses O5 and O27 on two accounts and extends trailing IDs. Its two null request IDs leave no ordered lock or second version check (`DepositAccountDomainServiceJpa.java:494–499`, `SavingsAccountRepositoryWrapper.java:89–103`). O51 and O52 can reuse O4 after recurring interest or reinvestment, or extend trailing IDs on transfer. O52 withdraws the whole balance even when it reinvests only principal. O43 can post before O53 and refresh sets afterward. O53 calls maturity interest again and can use O4 for reinvestment or post after transfer. O43 never selects its cash branch. O44 posts recurring maturity changes. O54 posts maturity interest, uses O5 directly for cash or reinvestment and journals the transfer branch without O6's unconditional pass. Sharing withdrawal code does not establish the same combined rows.
- O1 can return a saved result before any posting (`SynchronousCommandProcessingService.java:345–371`). A fresh stage 3 has no pending command or failed worker. The worker accumulates results, assigns fetched IDs and wraps failures. The setters add to existing sets (`SavingsSchedularInterestPoster.java:71–111,134–137`, `SavingsAccountData.java:939–949`). Which failures retry on those objects and what each database shows after waits or rollback remain open.

#### Questions for the person

- **as read, no run has shown it** — Can a supported cash product yield a zero control or expense mapping and commit the new movement without its pairs? Can competing mappings reach the worker? See `SavingAccountMapperForInterestPosting.java:160–174,225–234` and `SavingsSchedularInterestPoster.java:141–153,434–437`.
- **as read, no run has shown it** — Can two matches for a submitted reference coexist so the last result gives a new posting another movement's ID? See `SavingsAccountTransactionReadServiceImpl.java:47–56` and `SavingsSchedularInterestPoster.java:134–137,442–447`.
- **as read, no run has shown it** — Does a savings interest update include deposit commands, calculation that replaces movements and interest work nested in other commands? Can O42 then save a replacement without the rows due (`DepositAccountTransactionWritePlatformService.java:127–144`, `SavingsAccountInterestCalculationServiceImpl.java:59–64`)? How should accompanying tax rows count?
- **as read, no run has shown it** — Which opening snapshot and settings govern overlapping work? What counts as successful completion for a skipped account in a successful batch, a replay or a retry after rollback?
- **as read, no run has shown it** — Which matching rows are originals if labels collide or prior opposites qualify? Can those matches coexist in storage? Does preservation include row IDs, running balances and audit fields?

#### Histories from the project studies

Candidate J in `docs/guard-selection/README.md:19,46` includes missing and duplicate sets, splits and genuine replay. The closure cases and `skip-nested`, `double-payout` and `swallow-interest` distinguish missing payout, duplicate payout and lost interest. The split and snapshot cases use `drop-remainder`, `replay` and `skip-reversal`. `misidentify` and `orphan` exercise the comparison of individual rows.
`docs/guard-selection/replay/FINERACT-3030.md` reports the duplicate cash payout with either fixture. Doubled interest depended on a stand-in for cascading flush. The replay's reverse of the whole fix is absent here. The upstream closure fix left the scheduled zero correction unresolved in that replay. The repaired replay reports 10 matching steps, 29 matching records and 13 caught faults. Faults reported at an existing failure on the earlier tree give no independent evidence.
The loan transfer, chargeback and accrual histories FINERACT-1315, 1841 and 2225 concern loans. FINERACT-3023 concerns maturity transfer or reinvestment. None exercises this early cash payout. The mapping join and charge allocation in FINERACT-2212 and 3393 belong to routing. The recalculation and flush in FINERACT-3363 remain outstanding (`SavingsAccountDomainServiceJpa.java:371–375`).
`docs/guard-selection/revalidation.md:27–35` describes the lost reversal on replacement and the cancelled temporary copy. The probes keep changed GLs, the old office, correction without insertion, isolated rerun, cancelled copy and unrelated prior cancellation through `scheduled-no-insert`, `scheduled-replay`, `scheduled-transient-copy` and `first-reversal-only`.
`SavingsSchedularInterestPosterReversalTest.java:107–125,213–241` checks both correction IDs, mixed versions and a rerun beside another posting with mocked JDBC. `SavingsScheduledJournalDatabaseTest.java:134–172` checks rollback, fresh retry and rerun on H2 for an overdraft charge. Neither supplies guard records for those histories. The separate server tests check the identified payout and withholding correction. The latter does not trace every interest leg.
The separate revalidation report (`docs/guard-selection/revalidation.md:5–23`) lists 10 model steps, 22 driver records, 7 probe records and 12 caught faults, four found only by probes. These are historical counts.
