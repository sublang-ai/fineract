# Review: binding savings-journal-routing

## Path driven

Each event describes one new savings movement. The driver uses the accounting bridge for direct recognition, positive interest, deposits and withdrawals.

`JournalEntryWritePlatformServiceImpl.createJournalEntriesForSavings(Map)` → `AccountingProcessorHelperImpl.populateSavingsDtoFromMap` → `AccountingProcessorForSavingsFactory.determineProcessor` → `Cash/AccrualBasedAccountingProcessorForSavings.createJournalEntriesForSavings` (interest by the processors' own overdraft and interest posting branches at this revision) → `AccountingProcessorHelperImpl.createCashBasedJournalEntriesAndReversalsForSavings` → `getLinkedGLAccountForSavingsProduct` (product mapping or, for 200, the financial activity mapping) → `createDebit/CreditJournalEntryForSavings` → `JournalEntryRepository.save`.

`harness/Build.java` parses the copy's sources with JavacTask.
The processors, factory, constants, enums and accounting DTOs compile whole. The harness extracts reached methods verbatim from the helper, bridge service, scheduled writer, GL selector, `MathUtil` and `SavingsEnumerations`, with their same-class calls, fields and imports.
Lombok 1.18.46 runs with the project's `lombok.config`. Commons Lang 3.20.0 provides `StringUtils`.
Stand-ins for unrelated helper branches, tax and reversal writers throw if reached.

## Dependencies

Use JDK 25. The build first looks for each jar in `~/.m2/repository`, then in
`$XDG_CACHE_HOME/fineract-guards/maven` (default `~/.cache/fineract-guards/maven`).
It downloads missing jars from Maven Central and caches them after SHA-256 verification.
For an offline build set `ROUTING_JARS` to a Maven-layout repository containing both pinned jars.
That setting disables both downloads and fallback to the cache.
Every build checks the exact bytes against the digests in `Build.java` before copying them into the build directory.
A digest mismatch stops the build.
Only the local copies go on the compiler and driver classpaths.

## Events and params

| Event | Transaction type | Who performs it |
| --- | --- | --- |
| `postInterest` | `INTEREST_POSTING` | positive interest booked by the processors |
| `chargeOverdraftInterest` | `OVERDRAFT_INTEREST` | direct recognition by the processors or a scheduled charge |
| `deposit` | `DEPOSIT` | a teller deposit, or the receiving side of `AccountTransfersWritePlatformServiceImpl` |
| `withdraw` | `WITHDRAWAL` | a withdrawal, or the paying side of a transfer |

- `accrual`: the bridge's `cashBasedAccountingEnabled`/`accrualBasedAccountingEnabled`, as `SavingsAccount.deriveAccountingBridgeData` writes them; it selects product 1 (cash mappings) or 2 (accrual mappings).
- `transfer`: the bridge's `isAccountTransfer` flag, the source `postJournalEntries` uses for transfers. The other sources `populateSavingsDtoFromMap` ORs in (`accountTransferTransactionIds`, savings funding, the transfer lookup) answer no.
- `amount`, `overdrawn`: the transaction map's `amount` and `overdraftAmount` (scale 6), as `SavingsAccountTransaction.toMapData` writes them; `type` comes from the real `SavingsEnumerations.transactionType`. The build fails if either producer stops writing a key the driver writes.

## Scheduled overdraft charges

For `settlement=true`, the driver first books an `ACCRUAL` through the accrual processor. It supplies the absolute amount and signed negative `overdraftAmount` as `SavingsAccrualWritePlatformServiceImpl.addAccrualTransactions` does, and checks that the prior entry debits receivable and credits income for the full charge. Only the subsequent charge contributes to the event. For `settlement=false`, the driver books a charge directly through the bridge without that accrual.

`ScheduledChargeTest` calls `SavingsAccountWritePlatformServiceJpaRepositoryImpl.selectAccountId` and `SavingsSchedularInterestPoster.batchUpdateJournalEntries` from the copy. The latter runs through `addOverdraftInterestJournalEntries` and `addJournalEntryPair` to the JDBC insert. The fixture supplies the post-calculation balances, GL mappings and fetched transaction IDs. The probe reads every insert row by SQL column name and groups it by savings transaction ID, checking the account and transaction reference. It records one event per account in batch order.

`SavingsAccrualAccountingIntegrationTest` checks negative accrual and an already overdrawn cash account. The selector tests check account choices separately. Neither by itself checks how the writer divides a charge that crosses zero. Three two-account batches cover scheduled cash outside the driver's bridge path and exercise different products together.

| Test | JDBC observations |
| --- | --- |
| scheduled settlement crosses zero | A charge of 7 against 2 debits overdraft 5 and savings 2, crediting receivable 7 (role 8). A separate cash charge of 4 against 6 stays funded. |
| scheduled charges exhaust savings | Cash 7 and accrued 4 each land exactly at zero. Both debit only savings control. |
| scheduled cash charges cross or stay below zero | Cash 7 against 2 splits 5 and 2. Charging 3 against −5 debits only overdraft. Both credit income (role 5). |

The same probe also observes the job's writer for positive interest, as `postInterest`. It builds an `INTEREST_POSTING` transaction per account with the overdrawn part as its `overdraftAmount` (null where there is none), calls the copy's `selectAccountId` and `batchUpdateJournalEntries`, and reads the inserted rows with the reader the charges use.

| Test | JDBC observations |
| --- | --- |
| scheduled accrual interest pays down part of an overdraft | Accrual interest of 7 with 5 overdrawn, then 7 with none. |
| scheduled cash interest pays down part of an overdraft | Cash interest of 7 with 5 overdrawn, then 3 with 3 overdrawn. |

With the earlier writer, all four crossing or exact-zero charges debited overdraft in full. The bridge alone missed the [scheduled debit defect](https://issues.apache.org/jira/browse/FINERACT-3393). The isolated fixture reproduced it before the fix.

## Observation

`harness/Driver.java` gives each product a distinct GL account per mapping type and the organization one per financial activity, then reads every `JournalEntry` the repository was given: net debit per GL account; overdraft portfolio control and savings control are the product's own; `contra` names the single other account by identity (6 unmapped to a named role, 7 two or more) and `contraAmount` sums them.
A wrong account type, a cash/accrual enum mix-up, a swapped side, a lost or extra leg, or a wrong split across zero each changes a field.
Before netting, the driver rejects missing or nonpositive amounts, currencies other than the account's USD, and any GL account receiving both debits and credits for the same movement.
Each product role in this fixture has a distinct GL account, so valid portions on a shared counteraccount must have the same side.
Such malformed observations fail the binding because the declared net amounts cannot represent these anomalies.
They do not count as caught faults.
Splitting one positive amount into several same-side entries with the same total remains indistinguishable.

## Model trace (translation a)

- `Legal` requires `overdrawn <= amount` and permits settlement only for accrual accounting. `SavingsAccount.recalculateDailyBalances` and the job's `SavingsAccountInterestPostingServiceImpl.recalculateDailyBalances` assign the overdrawn portion before posting. The job may leave a zero portion null.
- The effect follows `legsFor` on positive interest, the transfer and overdraft branches on deposits and withdrawals, and the two control portions on overdraft interest. The settlement flag determines which counteraccount the rule requires. Each step describes a single charge or credit independent of the previous step.
- `When`/`While`/`Shall`: the rule's movements, cash or accrual, and the table's sides, split and opposite account.

## Kept faults (savings-journal-routing-3)

| Fault | Plausible wrong decision |
| --- | --- |
| `interest-ignores-overdraft` | interest credited wholly to savings control (reference example: 7 against an overdraft of 5) |
| `accrual-interest-as-cash` | accrual product debits interest on savings |
| `overdraft-transfer-in-as-deposit` | transfer-in across zero debits savings reference |
| `overdraft-transfer-out-reversed` | transfer-out across zero booked on the wrong sides |
| `overdraft-interest-to-savings-reference` | restores the defect FINERACT-3347 fixed |
| `scheduled-unsplit-charge` | chooses the entire debit by closing balance, reproducing 7 to overdraft and 0 to savings on the first settlement and the exact-zero cash charge |
| `scheduled-settlement-as-income` | credits income again for 7 after recognition while retaining the correct 5 and 2 debits |

## Not covered

- The job selects receivable by product and never reads the prior entries in this path. The fixture establishes full recognition. It does not test the job when interest was never accrued, partially accrued, reversed or already used, or the [manual settlement defect](https://issues.apache.org/jira/browse/FINERACT-3418). A product flag alone cannot establish recognition. The accrual query requires a positive nominal savings rate, and the accrual service skips overdraft savings without a receivable mapping.
- The SQL mapping lookup, interest calculation, transaction insertion and database commit are outside this check. The overdrawn part of scheduled interest is given, not derived. Scheduled account and transaction DTOs are stand-ins.
- How `overdraftAmount` is computed from the balance (savings-journal-routing-1): the param is given, not derived; reversals, payment-type fund sources, branch closures, and the other transaction types.
- Database queries are stand-ins with the real signatures; the `JournalEntry` entity is a stand-in that keeps account, currency, side and amount.
- One movement per call; batches of several transactions in one bridge call are not tried.
