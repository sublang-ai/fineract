# Review: binding savings-journal-routing

## Path driven

Each event is one non-reversed savings transaction, booked alone through the real accounting bridge:

`JournalEntryWritePlatformServiceImpl.createJournalEntriesForSavings(Map)` → `AccountingProcessorHelperImpl.populateSavingsDtoFromMap` → `AccountingProcessorForSavingsFactory.determineProcessor` → `Cash/AccrualBasedAccountingProcessorForSavings.createJournalEntriesForSavings` (interest via `SavingsInterestPostingLegs.legsFor`) → `AccountingProcessorHelperImpl.createCashBasedJournalEntriesAndReversalsForSavings` → `getLinkedGLAccountForSavingsProduct` (product mapping or, for 200, the financial activity mapping) → `createDebit/CreditJournalEntryForSavings` → `JournalEntryRepository.save`.

`harness/Build.java` parses the copy's sources with JavacTask.
The processors, factory, legs, constants, enums and DTOs compile whole; from the helper, the bridge service, `MathUtil` and `SavingsEnumerations` it cuts the reached methods verbatim, with their same-class call closure, fields and imports.
Lombok 1.18.46 (Fineract's pin, digest-checked) runs with the project's `lombok.config`; `commons-lang3` 3.20.0 provides `StringUtils`.
Helper methods the processors call but these events never reach (charges, tax, accrual recognition, reversal) are refusing stand-ins: a fault routing a movement into one makes a failing binding, not a pass.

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
| `postInterest` | `INTEREST_POSTING` | the Post Interest command/job's transaction, booked by the processors |
| `chargeOverdraftInterest` | `OVERDRAFT_INTEREST` | interest posting on an overdrawn account |
| `deposit` | `DEPOSIT` | a teller deposit, or the receiving side of `AccountTransfersWritePlatformServiceImpl` |
| `withdraw` | `WITHDRAWAL` | a withdrawal, or the paying side of a transfer |

- `accrual`: the bridge's `cashBasedAccountingEnabled`/`accrualBasedAccountingEnabled`, as `SavingsAccount.deriveAccountingBridgeData` writes them; it selects product 1 (cash mappings) or 2 (accrual mappings).
- `transfer`: the bridge's `isAccountTransfer` flag, the source `postJournalEntries` uses for transfers. The other sources `populateSavingsDtoFromMap` ORs in (`accountTransferTransactionIds`, savings funding, the transfer lookup) answer no.
- `amount`, `overdrawn`: the transaction map's `amount` and `overdraftAmount` (scale 6), as `SavingsAccountTransaction.toMapData` writes them; `type` comes from the real `SavingsEnumerations.transactionType`. The build fails if either producer stops writing a key the driver writes.

## Observation

`harness/Driver.java` gives each product a distinct GL account per mapping type and the organization one per financial activity, then reads every `JournalEntry` the repository was given: net debit per GL account; overdraft portfolio control and savings control are the product's own; `contra` names the single other account by identity (6 unmapped to a named role, 7 two or more) and `contraAmount` sums them.
A wrong account type, a cash/accrual enum mix-up, a swapped side, a lost or extra leg, or a wrong split across zero each changes a field.
Before netting, the driver rejects missing or nonpositive amounts, currencies other than the account's USD, and any GL account receiving both debits and credits for the same movement.
Each product role in this fixture has a distinct GL account, so valid portions on a shared counteraccount must have the same side.
Such malformed observations fail the binding because the declared net amounts cannot represent these anomalies.
They do not count as caught faults.
Splitting one positive amount into several same-side entries with the same total remains indistinguishable.

## Model trace (translation a)

- `Legal`: `overdrawn <= amount`, from savings-journal-routing-1 and `SavingsAccount`'s running-balance recalculation (lines ~759-785): a credit's overdrawn part is at most its amount; a debit's is all of it or `-runningBalance`.
- `Effect` per event matches the processors' branches: interest → `legsFor`; deposit/withdraw → the `isOverdraftTransaction` branches with `isPositive`, else the plain branches; overdraft interest → the FINERACT-3347 split. State: none (`After(s,e) = s`); every booking depends only on the one transaction.
- `When`/`While`/`Shall`: the rule's movements, cash or accrual, and the table's sides, split and opposite account.

## Kept faults (savings-journal-routing-3)

| Fault | Plausible wrong decision |
| --- | --- |
| `interest-ignores-overdraft` | interest credited wholly to savings control (reference example: 7 against an overdraft of 5) |
| `accrual-interest-as-cash` | accrual product debits interest on savings |
| `overdraft-transfer-in-as-deposit` | transfer-in across zero debits savings reference |
| `overdraft-transfer-out-reversed` | transfer-out across zero booked on the wrong sides |
| `overdraft-interest-to-savings-reference` | restores the defect FINERACT-3347 fixed |

## Not covered

- The Post Interest For Savings job's own JDBC writer (`SavingsSchedularInterestPoster`) and its GL id resolution in `SavingsAccountReadPlatformServiceImpl`: a separate writer; it shares only `legsFor`.
- How `overdraftAmount` is computed from the balance (savings-journal-routing-1): the param is given, not derived; reversals, payment-type fund sources, branch closures, and the other transaction types.
- Database queries are stand-ins with the real signatures; the `JournalEntry` entity is a stand-in that keeps account, currency, side and amount.
- One movement per call; batches of several transactions in one bridge call are not tried.
