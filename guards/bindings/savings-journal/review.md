<!-- SPDX-License-Identifier: Apache-2.0 -->

# Savings journal binding

## savings-journal-4

The boundary is the change to flushed journal rows over one successful operation.
Every event gets a new JVM, ledger and account, so every input is legal and all translations return to the fresh state.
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
- **reconcile** invokes SavingsAccount.deriveAccountingBridgeData and JournalEntryWritePlatformServiceImpl.createJournalEntriesForSavings directly.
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

Both paths execute the production bridge, writer, AccountingProcessorHelperImpl.populateSavingsDtoFromMap and CashBasedAccountingProcessorForSavings.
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

Build.java uses the JDK parser to copy complete named method declarations, the transaction prefix and the leg record from the seven copied inputs into Journal.java.in placeholders.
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
It excludes concurrent processing, scheduled bulk posting, ordinary maturity and recurring deposits, transfers, accrual accounting, taxes, charges, backdated operations and other direct writers.
Only the two closure inputs and eight interest snapshots are exercised.
The models abstract the final multiset for these fixtures and do not establish general exactly-once behavior.
