# Review: binding savings-journal-routing

## Path driven

Each event describes one new savings movement. The driver uses the accounting bridge for direct recognition, positive interest, deposits and withdrawals.

`JournalEntryWritePlatformServiceImpl.createJournalEntriesForSavings(Map)` → `AccountingProcessorHelperImpl.populateSavingsDtoFromMap` → `AccountingProcessorForSavingsFactory.determineProcessor` → `Cash/AccrualBasedAccountingProcessorForSavings.createJournalEntriesForSavings` (interest via `SavingsInterestPostingLegs.legsFor`) → `AccountingProcessorHelperImpl.createCashBasedJournalEntriesAndReversalsForSavings` → `getLinkedGLAccountForSavingsProduct` (product mapping or, for 200, the financial activity mapping) → `createDebit/CreditJournalEntryForSavings` → `JournalEntryRepository.save`.

`harness/Build.java` parses the copy's sources with JavacTask.
The processors, factory, legs, constants, enums and accounting DTOs compile whole. The harness extracts reached methods verbatim from the helper, bridge service, scheduled writer, GL selector, `MathUtil` and `SavingsEnumerations`, with their same-class calls, fields and imports.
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
- The scheduled positive-interest writer, SQL mapping lookup, interest calculation, transaction insertion and database commit are outside this check. Scheduled account and transaction DTOs are stand-ins.
- How `overdraftAmount` is computed from the balance (savings-journal-routing-1): the param is given, not derived; reversals, payment-type fund sources, branch closures, and the other transaction types.
- Database queries are stand-ins with the real signatures; the `JournalEntry` entity is a stand-in that keeps account, currency, side and amount.
- One movement per call; batches of several transactions in one bridge call are not tried.

## savings-journal-routing-3

This revision records [the account](account.md) and changes nothing the guard checks. It still checks one movement at a time, given its recorded split. Work remains outstanding.

### Outstanding

- The writer and prior recognition vary independently. Direct settlement, scheduled first recognition and partial, reversed or used accruals on either path leave the amounts credited to receivable and income unchecked.
- The transfer flag stands for the movement's origin. Loan and client funding, mixed requests, replacements and changed links leave the choice of liability transfer or savings reference unchecked on each leg.
- Product, family, payment type, competing or absent mappings and edits between reads can change the actual GL accounts. The guard cannot check the selected reference override, organization activity or product accounts in those histories.
- Opening balance, order, pivot, fees, corrections and rounding can change the overdrawn part. The split between controls is unchecked against the balances in savings-journal-routing-1.
- Account eligibility, closure, posting date, version conflicts, overlapping writes and retries can change which movements reach booking and with what inputs. The guard cannot check application of the rule or allocation after those changes.
- Missing or competing reference matches and mixed batches leave attribution to the right movement unchecked. Shared GL IDs and combined counterentries can hide which accounts received each amount and whether another account was used.
- Zero, fractional and larger amounts, other currencies and malformed rows leave the exact amounts, sides, currency and omission of zero parts unchecked as rule outcomes.

### Gaps in the evidence

- Both writers use the positive-interest split. Only the processors are driven for it. The job's translation to GL IDs and its insert go unobserved even for the existing cash and accrual cases.
- The driver supplies one flag, empty replacement IDs and negative funding and transfer lookups. No real transfer producer, chain or stored occurrence establishes the classification.
- Product and activity lookups are stand-ins. The job gets balances, mappings and fetched IDs. Neither the SQL choice nor a null payment lookup against storage is observed.
- Direct saves go to a list without checking the movement ID. The charge probe checks identities in the submitted insert. Neither reads committed rows or exercises real version checks, rollback or retry on PostgreSQL or MySQL.
- The fixture uses distinct accounts, USD and whole amounts 1–7. A zero portion is decimal zero directly and null on scheduled charges. Neither path tries both. Invalid rows can stop the binding before it reports an effect.
- The cases do not distinguish changed recognition, payment overrides, competing products, mixed replacements, concurrent phases, replay, fractional crossings, exact repayment of a deficit, other currencies or an extra zero row.

### Questions for the person (as read, no run has shown it)

- On a charge of 7 with 7 or 3 still outstanding, would direct posting credit all 7 to income again (F54:261–274)? Which accrual belongs to this charge across periods, changed dates, corrections, reversals and earlier settlements?
- With 0 or 3 outstanding, would the scheduled accrual product still credit all 7 to receivable (F61:809–823, F31:193–205)? The accrual query requires a positive savings rate, but an overdraft rate alone can qualify for posting (F27:103–108, F61:776–777).
- The rule defines a transfer between savings accounts. Should savings-to-loan withdrawals, loan-to-savings deposits and client-charge withdrawals use reference or liability transfer? All three set transfer on (F81:131,166–180,203–216, F65:69–71). The client test expects clearing (`ClientChargeSavingsPaymentTest.java:357–393`).
- If an earlier transfer deposit of 3 changes an ordinary withdrawal of 7 against 2 from 5 overdrawn to 2, could the replacement in the same request credit liability transfer instead of reference (F25:784–816,1730–1740, F56:298–307, F52:295–303, F51:69–92)?
- Which mapping governs if it changes between loading and booking or between the two lookups of a pair? When two roles share a GL ID, do the booked rows suffice or must the choice of role also be checked?
- What counts as booking when closure, a missing mapping, a stale version or failure leaves no rows? If the portion changes in place without a new posting, must the old allocation be updated?

### Where the entries belong

F numbers refer to the source index in the account. **In the model** below names what the four events keep today. **In the model, outstanding** names what still belongs there. Neither a missing case nor a stand-in settles an open question.

**In the model**

- H1, H2, H5, H6 (in part) — accounting mode, movement kind, amount, recorded portion and transfer flag give signed control totals, one counteraccount code and the combined opposite amount.
- H3 (in part) — `settlement` distinguishes full settlement from first recognition. Neither translation carries a balance forward.
- O27–O30 — `deposit` and `withdraw` keep direction, transfer versus ordinary, and zero, partial or full overdraft portions in both modes.
- O31, O40 — `postInterest` credits the two portions and debits expense or payable. The scheduled path lacks evidence above.
- O32, O41 — `chargeOverdraftInterest` keeps the debit split and one credit for direct first recognition, cash charges and scheduled full settlement.

**In the model, outstanding**

- H1, I1 — account and owner scope, office, product and family, currency, accounting choice including upfront accrual, eligibility and version determine which history and routes apply.
- H2, I2 — movement ID, date, order, amount, payment, reversal and replacement in the full or pivot history determine the opening balance and portion.
- H3, I3 — match period, date and where required type. Keep signed accruals, reversed matches and the amount still available to this charge.
- H4, I5 — keep the organization activity and product keys, base and channel results, missing or competing answers, actual GL IDs and closure date.
- H5, I4 — keep the two ends, request and prior ID sets, each replacement, funding ID and lookup key. Chain lookup excludes reversed occurrences, the final count includes them (F4:46–47, F8:256–266).
- H6 — associate each side, amount, currency and GL ID with the movement, including prior entries and separate income and receivable credits. `contra=7` loses their identities.
- H7 — retain the loaded version and IDs, snapshots, pending changes, references, selected credit and what survives a retry.
- O1–O3, O5–O7, O64 — retain creation, changes, removal and availability of product, payment and activity routes and their ledger accounts before each lookup.
- O8–O9, I6 — keep the latest closure when read and the matching system rows when mirroring a movement. Both selections can affect later bookings.
- O10–O20, O48–O49, O57–O59, O69 — keep who initiated each leg, checks, earlier work, payment, fee, date and snapshots before the shared deposit or withdrawal.
- O21–O24, O37–O38 — derive the portion from ordered balances separately from the stored value. Keep period selection, zero corrections, in-place changes and replacements.
- O25, O26 — keep selection, per-row classification, closure check and link updates. Each part resolves debit then credit before saving the pair (F52:613–619).
- O27–O32, O40–O41 — keep the actual writer and mapped IDs separately from the required roles. For charges compare each credit with prior recognition independently of the writer.
- O33, O42–O47, I10 — keep mirrors, undo, adjustment, group and fee selections that change recognition, links or a replacement. A reference group, same-account fee and next-ID fallback can select different rows.
- O34–O35, I7 — keep candidates, skips, dates, sign and actual accrual entries. The candidate query uses neither the supplied account ID nor a family filter (F27:92–112).
- O36, I8 — keep page, eligibility, pivot history, first joined row and load time. The job filters each product join by savings family (F62:160–174,199–234).
- O39, I9 — keep the version result, live inserts, updates and mapping gate. The job looks up the generated reference alone. No match leaves no ID to assign. With several matches the last returned ID wins (F72:47–56, F31:439–453).
- O50–O56, O72–O73 — keep balance, holds, status and recalculation effects on later movements and any changes submitted with them.
- O60–O62, O67–O68, O70–O71 — keep maturity, original and replacement dates, payment, installments and submissions before and after closure.
- T1–T3, R1 — retain transaction boundaries, overlapping reads, pivot and ordered pair locks, supplied objects and version comparisons. A lock does not establish what an earlier ordinary read saw.
- T4–T5, R4 — distinguish load, worker transaction, conditional write, retry with retained inputs and fresh execution with new snapshots. Keep caller flags and settings.
- T6–T7 — allow mapping, closure and link edits between reads. Keep earlier work in the same transaction separate from independently completed accounts.
- R2 — keep decimal storage, generated identities, version outcomes and ambiguous matches. Neither reference nor journal key establishes a unique row.
- R3 — keep currency precision, rounding, business dates, cutoffs and calculation settings where they change the amount, period or portion.

**Left out**

- O4 — product deletion submits no journal and the savings account foreign key restricts deletion of an attached product (F63:201–211, F1:7433–7436).
- O63 — both deletion paths require a pending application and submit no movement (F66:384–404, F73:578–600).
- O65 — the updates write running balances and audit fields only (F53:164–169,212–215).
- O66 — reversal selects manual entries only, outside the system rows used for mirrors (F17:30–34).
- H6, O8, O64 (in part) — audit fields, closure comments and ledger edits preserving the route and availability change no amount, identity, side or closure date read here.
- O37, O41 — the writer reads the selected credit and derives both debits from the portion. The provisional closing-balance debit is unused (F31:193–205).
- O26, O33, O40–O42 — dividing a positive same-side total on the same account into rows, or reordering a complete unchanged set of mirrors, leaves the allocation unchanged for the same movement and currency.
- O42, O50–O56, O72–O73 — withholding, dividend, fee, escheat and other non-table allocations themselves are outside the four movements. Their effects on subsequent movements remain above.

**Open combinations**

- H3, O34–O35, I7, R1 — how the provider handles the unused account parameter and whether duplicate or foreign-family candidates reach accrual remain open. The later receivable credit is unchecked there.
- H4, O1–O7, I5, I8, R1–R2 — which duplicate routes supported writes can create and how a single-result lookup fails remain open. The selected account or absence of booking is unchecked there.
- O16–O17, O21, O57–O62, O67–O71, I4 — can an eligible term replacement lose its transfer identity through the helper? The reference or liability transfer choice is unchecked there.
- O36–O42, I9, T4–T5, R1–R4 — effective batch counts, rollback and automatic retry on changed objects by configuration remain open. Which movement receives which entries after retry is unchecked.
- H1–H3, O21–O24, O36–O38, T1–T4 — which overlaps can expose a stale portion despite locks and versions remains open. The control split against the effective balance is unchecked there.

### Paths sharing a step

The current events start with the movement already selected. The differences before that point below remain outstanding unless shown immaterial above.

- O12 shares O11 after the force and balance checks. O13 sends each row to O10 or O11 and catches failures by row. O15 runs O10 in child order within one transaction. Keep earlier successes and failures distinct.
- O14 uses O10 for the opening credit, then refreshes the snapshot before activation charges. O48 uses O11 after closure checks. O49 releases a payer's hold before O11 or uses O10 for receipt, retaining the payment channel and ordinary flag.
- O16 and O17 use O11 then O10 before saving links. Keep ordered locks, supplied versus reloaded accounts, fee choices and any shifted interest date. O18 and O20 share O11 and O19 shares O10, with loan or client origin distinct from the savings pair.
- O57–O58 use O17 for transfer funding or O10 directly. O59 uses O11. Keep full history, term checks and the recurring deposit's later charge snapshot. O69 persists payment before O58 or O10 and takes another snapshot on the savings path.
- O22 can send replacements to O25 after calculation alone. O21 can invoke O23 for earlier changes. O24 uses O23 with full history and business date. Keep the manual cutoff and pivot choice.
- O37–O38 share O21's balance arithmetic. Keep submission versus creation order, typed matches, treatment of an old zero portion and copies. The first job pivot walk carries the balance. After changes both O23 and O37 can start at zero without a last calculation date (F32:159–176,258–270, F36:162–178).
- O50 uses deposit handling for a dividend credit only in the balance walk. O51 includes fees within O11 and separate charge payments. The separate payment path snapshots full history, passes false for pivot on an earlier repost, then passes the actual pivot flag to O25 (F61:1775–1791,1803–1816).
- O52–O53 can submit changed rows through O25 without a debit or credit of their own. O54–O55 change available funds and differ in the balance walk. O56 can submit changes with status work. Escheat is not O11.
- O43–O46 return through recalculation and O25. Keep explicit reversal rows apart from reversed originals, group undo before recalculation and both dates and new payment on adjustment. O47 undoes linked legs without O16's pair lock before reversing the link.
- O60–O62 and O67–O68 share direct accounting through the term helper. Keep maturity-adjusted repost versus calculation through today, the old date test on fixed adjustment and the original deposit passed to recurring installments.
- O70–O71 share term submission. Keep fixed interest booked before closure, refreshed IDs and any O17 transfer, O59 withdrawal or reinvestment through O10, and the recurring reversal option. O72–O73 submit after term charge or waiver and interest work.
- The term helpers enter the bridge without O25's chain lookup and redirection (F57:594–601, F70:104–110). On the usual path an ordinary request can replace a transfer through the chain. The reverse history has the request-wide flag even for an ordinary replacement.
- O34's job selects before separate account transactions. Close of business selects inside its transaction. Both reach O35 through O25. Keep skipped periods, earlier reversals and the sign deciding payable versus receivable.
- O27–O32 and O35 share O26 in direct accounting. O33 and O42 share the effect of mirroring stored interest rows only where they select the same originals. Keep the job's narrower type and prior-ID checks.
- O40 shares O31's leg calculation (F37:43–65, F31:144–153). O41 shares O32's debit arithmetic. Both scheduled paths use O36's earlier IDs and O39's fetched identity and queue credit first. The direct path checks closure and resolves each side anew.

### Earlier examples and faults

- The study's interest of 7 against a deficit of 5 and the two wrong interest allocations are in the cases and faults above. FINERACT-2909's job-only credit needed an added probe in the [replay](../../../docs/guard-selection/replay/FINERACT-2909.md). Its four post-fix observations matched. The current split fault changes the shared calculation. A pre-existing violation on the replay copies could also count as catching a fault. FINERACT-2705's cash charge is exercised, its scheduled positive interest is not.
- FINERACT-2212 remains outstanding. The [MariaDB 11.4.14 experiment](../../../docs/guard-selection/boundary/real-run/report.md) found a loan account on one or both sides for 36 of 46 accounts before the fix and 0 of 22 after. Three of 14 clean single-account trials missed it before the fix. Creation order and a preliminary query did not establish the job's choice. This guard repeats none of those database runs.
- FINERACT-789's disbursement fee was on the loan books. The savings leg still raises the transfer question above. The two transfer faults change the selected account or direction after classification.
- FINERACT-3347's reference debit is kept for both processors. FINERACT-3393's closing-balance debit and double recognition on full scheduled settlement have separate faults. The [repaired replay](../../../docs/guard-selection/replay/FINERACT-3347.md) reports 455 matching steps, 479 matching records and seven caught faults for that revision alone. FINERACT-3418 and other recognition histories remain outstanding.
- The [scheduled corrections](../../../docs/guard-selection/revalidation.md) from 7 to 8, to zero and through a cancelled copy concern reversals and extra postings under savings-journal-4. Here the remaining questions concern the replacement's allocation and the receivable left for later charges.

### Evidence outside this binding

Only `ScheduledChargeTest` runs as the binding's test (`binding.yaml:180–189`). These tests supply no records here.

- `SavingsSchedularInterestPosterJournalEntriesTest` checks interest and recalculates a charge of 9.863 against 4 with mocked JDBC. `SavingsAccrualAccountingIntegrationTest` checks for expected entries through the application. Presence alone cannot exclude extras.
- `AccountTransferOverdraftTest` follows a replacement through undo. Its cash product shares one asset account between reference and overdraft control, hiding a swap. `SavingsAccountTransfersServiceImplTest` checks chains and `SavingsAccountAccountingBridgeTest` checks that audit-only reversals stay out.
