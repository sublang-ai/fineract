# Reviewing loan-dates-2

The driver reads the returned installments. [SchedulePreviewTest](SchedulePreviewTest.java)
also checks the repayment periods returned for preview.
The binding uses JDK 25 and the local Java compiler, with no dependency downloads.
Run `spex verify --full loan-dates-2` with that JDK on PATH.

## Inputs and boundary

One `rebuild` is one independent, synchronous call to
`AbstractCumulativeLoanScheduleGenerator.rescheduleNextInstallments`.
`LoanTransactionProcessingServiceImpl.getRecalculatedSchedule` calls the seven-argument overload with
terms from the loan mapper, the transaction processor, holiday details and the
generator's recalculation bounds. The preview test uses the six-argument
overload, which forwards the cutoff and a null end date.
`LoanScheduleService.regenerateRepaymentScheduleWithInterestRecalculation`
passes `LoanScheduleDTO.getInstallments()` to the loan schedule updater when present.
`LoanScheduleDTO.from` stores the supplied list directly.
The guard stops before entity updates, transaction commit and rereading persisted dates.

The driver starts a fresh JVM per event. The preview test builds each
snapshot afresh within one JVM. No instances, clocks, database rows or
pending calls span events. There is no claim of transaction-level serialization.
The translations leave the state unchanged because later rebuilds get
independent snapshots. Every input is legal. The trigger and preconditions of
loan-dates-1 hold for every snapshot. Its required result is the number of rows
before the cutoff, all three contractual dates in order and one application of
a supplied variation, zero without one.

* The fixture starts with November 29, 2021 disbursement and explicit January 3,
  2022 first repayment. These dates and the December 2 and 3 one-unit repayments
  come from `LoanRescheduleWithAdvancePaymentTest.testMultipleAdvancePaymentWithReschedule`.
  The fixture shortens the loan to three principal installments of 100 each,
  one month apart, and supplies one unit of interest per row. The explicit
  repayment start is also the seed in the LoanApplicationTerms constructor.
* `advances` supplies either one or both transactions with corresponding
  interest-only rows in the input snapshot. Each payment fully pays that
  row's interest in the processor fixture. The production generator selects
  applicable transactions, invokes the processor and removes those transactions
  from the pending collection. The fixture checks the dates and amounts at that
  call and the replay count at return. It does not originate the early rows
  through the API or compute real interest amounts.
* `cutoff` is the caller's inclusive recalculation start, December 4, January 3
  or February 3. The caller supplies no preclosure end date.
* `change` supplies no variation, a February 3 to 4 change specific to that
  installment, or the same change with the specific flag clear. The old rows
  are on the third of each month. All days are working days with no holidays,
  meeting calendar, end-of-month roll, other exceptions or changes in term.

## What runs

Spex copies the binding, the three production sources and the test recorder into each fresh build.
`Build.java` uses javac source positions to select complete methods by name
and arity. It emits them into a new source file with the fixture collaborators,
omitting the override annotation where the original interface is absent.
It includes all members of `LoanTermVariationsDataWrapper` and supplies its
Lombok getters. No extraction changes a method body. The build compiles the
generated fixture, test and recorder with annotation processing off. Both
commands load only that copy's `schedule-build` directory.
The fixture neither parses source for a verdict nor computes expected schedules.

1. `fetchRetainedInstallments` takes rows strictly before the cutoff.
   The grace-period trim cannot drop an interest-bearing final row.
   The retained-row loop in `rescheduleNextInstallments` advances the schedule
   cursor and rolls it back on equality or overshoot. It supplies the partial
   parameters, including actual date, through the factory in the fixture,
   following `LoanScheduleParams.createLoanScheduleParamsForPartialUpdate`.
2. The five-argument `generate` keeps first-repayment handling while the
   cursor precedes the explicit first date. `DefaultScheduledDateGenerator`
   chooses that date or advances a month. The fixture's monthly resolver is
   the identity for the third-day seed, as in `MonthlyDueDateResolver.adjustDate`.
   The unroll collaborator excludes the first-of-month path. Java LocalDate
   provides month addition and comparison. Calendar collaborators report no
   exclusions.
3. The variation wrapper sorts and separates changes. The generator's
   `applyLoanTermVariations` consumes the matching date, sets its processed
   flag and changes the chain only for a recurring move. The driver counts
   calls setting the supplied variation processed. On these inputs no change
   falls before the cutoff. Moving an already retained date is untested.
4. The amount fixture supplies fixed principal and positive interest.
   Production balance reduction controls loop termination. The generator
   creates repayment periods, converts them through
   `addLoanRepaymentScheduleInstallment` and returns the combined list.
   The driver snapshots row identities before the call. It checks the advance
   prefix, identifies which original contractual rows survived, and reads the
   remaining dates by position. A missing contractual installment, an unexpected
   interest-only row in its place or an unlisted date gives zero for that slot.
   Excess rows and a lost advance prefix fail the binding.

The observations separate skipping January, retaining an unchanged row on
the cutoff, dropping February's move, leaking it into March and marking
the same variation processed twice. That count measures the generator's
marking calls. Repeating the assignment can leave the final date unchanged.

## What the preview adds

Each test reads one `LoanScheduleDTO` from one rebuild. It checks retained
row identities on the installment list and reads the contractual dates from
the same schedule's repayment periods. In `AbstractCumulativeLoanScheduleGenerator`,
`createLoanScheduleModelPeriod` copies each retained row's date and recalculated
interest flag in input order (lines 2390–2393 and 2715–2722). The test checks
that each advance period has that flag and its original row's date before
skipping it. A missing or misplaced advance fails the test.

For the regenerated suffix, `addLoanRepaymentScheduleInstallment` takes each
new installment's due date directly from `periodDueDate()` (lines 2694–2704).
The generator separately appends those periods to the preview (lines 2498–2509).
`LoanReschedulePreviewPlatformServiceImpl.previewLoanReschedule` returns that
period list in the schedule model (lines 127–131), which
`RescheduleLoansApiResource` serializes via `toData()` (lines 104–107).
The test observes the generator's return, before API serialization.
After recording all three previews it also checks each period sequence
against the installment dates on that same DTO. This assertion is separate
from the effects judged by TLC.

All three preview records matched alongside the driver's 26 records.
`firstDueToday` saw January 3 regenerated on the cutoff.
`moveAfterRetainedJanuary` and `recurringMoveAfterRetainedJanuary` kept
January, moved February to the fourth once and gave March 3 and 4 respectively.
With `preview-loses-regenerated-periods`, all 26 driver records still
matched. TLC forbade all three previews. The first had no contractual
dates and the other two had January alone.

`LoanRescheduleWithAdvancePaymentTest` checks January through the API on
a twelve-month loan. `DefaultScheduledDateGeneratorTest` exercises date
generation and `AbstractCumulativeLoanScheduleGeneratorTest` checks interest
rounding. None observes these two return values on the declared snapshots.

## Limits

This test of the copied scheduling methods excludes mapped input production, actual allocation,
interest, charges, compounding, arrears, prepayment, multiple draws, date
changes outside the one February variation, holidays, concurrent updates,
other schedule strategies, persistence, and paths bypassing the generator.
The processor, money, term, calendar and DTO fixtures can diverge from the
application. Neither observation sees transient dates, downstream changes
or a writer bypassing this generator.

## Account of loan-dates-2

This revision changes nothing the guard checks. The [account](account.md) follows the loan beyond the single call checked here.

### Outstanding

* Each retained advance can increase the period number even when the date goes back. Neither principal calculation is checked for loss of February and March after a correct January.
* Payments on the same day, on the cutoff, between installments or during generation leave unchecked which rows survive and whether an advance takes a contractual slot.
* Allocation, reversals, credit, charges, compounding, draws, payoff and an end limit can change when generation stops. The last required date and completeness through it are unchecked.
* Grace, mixed interest, down payments, extra rows, trailing interest, insertions and deletions leave the rule's applicability, the strict prefix and the identification of contractual rows unchecked.
* Other starts, intervals, longer terms, month ends, working days and meetings leave the first affected date and the order of the whole suffix unchecked.
* Changes already reflected in retained rows, several changes, competing matches and rewritten sources leave the designated installment, exactly one application and continuation only for recurring moves unchecked.
* Posting, quotes, proposals, approval and ordinary updates can select different bounds, terms and changes. Which rebuilds qualify and which dates they must return are unchecked, especially when a quote and a projection share terms.
* Refusal, extra rows and a fallback to full generation leave unchecked whether a required partial result was produced and where it starts.
* Installation by number, saving and rereading leave retained identity and the complete stored sequence unchecked. A second rebuild can start from different rows and a different cutoff.
* Overlapping payments, approvals and maintenance, including retries and changes of business date, leave unchecked which prefix and authorizations each call sees and which dates survive.

### Gaps in the evidence

* The driver supplies the payments and their interest-only rows together. Its processor checks date and amount and returns zero. It never demonstrates creation of those rows, allocation, splitting or remaining credit.
* Terms, seed, calendar replies, partial parameters, amounts and return objects come from the fixture. Neither observation runs the production callers, a database or a transaction boundary.
* The driver reads installments for 18 combinations. The probe reads periods for three, none in December and none for the recurring case with two advances and a January cutoff. The counts above describe an earlier run.
* Counting marks cannot identify the authorization or show whether reading a change led to substitution. Missing and unfamiliar dates share zero. Extra rows and date errors can stop the binding.
* The eight cases name five of the 18 input combinations. No forbidden case names retaining the unchanged cutoff row, marking twice or failing to continue a recurring move. No case names disagreement between the two views.
* There are no cases for interspersed or same-day payments, retained or multiple moves, repeated calculations, longer schedules or month ends. The two-advance case already requires all three dates.

### Questions for the person

**For each question — as read, no run has shown it.** Generator line numbers here refer to `AbstractCumulativeLoanScheduleGenerator.java`.

* With the December 4 cutoff, January 3 and then December 29 both overshoot. The date goes back to November 29 twice, but the period number goes from 1 to 3. Only the credit calculation subtracts one. With three repayments, no actual fixed payment, no pending draw and no principal paid by the advances, does January 3 take all remaining principal and leave February and March missing?
  See generator lines 2240–2242, 2297–2311, 2348, 2435–2440 and 2475–2484. `LoanScheduleParams.java:114–118,158–163` carries the number to generator lines 313–319. Both O72 and O73 use `LoanApplicationTerms.java:945–972`. Generator lines 702–703 reduce the balance tested at line 218.
* With January 3 and a one-time February 3 move to February 4 retained before February 5, does the walk consume the move and return to January 3 while the period starts February 4? With principal left and no calendar adjustment, would the next February 3 then cause refusal instead of a March installment? See generator lines 2322–2342, 2388, 2475–2484 and 251–253.
* On an interest-first loan, suppose today's inquiry falls between January 3 and February 3 and the stored cutoff precedes January 3. Can the quote consume a February 3 move to February 4 before applying its end limit, leaving the following projection without the move when both retain positive interest? See `LoanScheduleCalculationPlatformServiceImpl.java:115–126`, `LoanScheduleAssembler.java:843–876` and generator lines 2767–2774, 235–268, 1069–1079 and 2475–2489.
* With forward rollover and a January 31 anchor, can a one-time move to January 25 leave January 31 as the continuing date but prevent undoing February's roll to March 1, giving April 1 instead of March 31? See generator lines 1071–1077, `DefaultScheduledDateGenerator.java:141–150`, `LoanApplicationTerms.java:2005–2024` and `MonthlyDueDateResolver.java:53–65,76–83,94–95`.
* Which partial rebuilds count, including an update, approval, proposed schedule, future projection or capped quote? Must the sequence hold in returned installments, preview periods, installed rows, committed rows or several of these?
* Which active, pending, superseded or competing moves are authorized? For a replacement already retained, does “exactly once” concern reading the entry, assigning the date or changing the effective date?
* When may payoff, fewer installments, a fixed-payment residue or a projection limit shorten the required sequence? What result is required on refusal?
* How does positive interest apply to a mixed prefix or a zero-interest down payment? Do inserts and deletes preserving maturity count as term-length adjustments? How do working-day and meeting moves without a holiday affect the rule?

### Where the entries fit

The first six bullets give the parts already in the model. Entries marked **outstanding** also belong in the model and await a later revision. The two open combinations below concern what the sources cannot settle. The account lists sources under **Where read**.

The preview call shares the driver's seven-argument operation. The six-argument overload only supplies a null end limit before forwarding the same inputs (generator lines 2146–2161). Only the probe reads the returned periods.

* **In the model — H1, H6, O1, O2, O10, R2.** Creation and edits enter as one accepted monthly start and seed, with all days working. Outstanding are the actual start basis, edited terms, interval, count, calendar history and restart after a move.
* **In the model — H2, O4, I2.** The ordered walk keeps the count and original contractual identities strictly before the cutoff. Outstanding are interest trimming, flags, missing or competing number, date and interval matches and the distinction between first match and survival.
* **In the model — H3, I3.** One or two dated payments stand for their supplied rows. Outstanding are transaction identity, kind, amount, reversal, ties, order, removal, remainder and the tranche chosen on reversal.
* **In the model — H4, O11, I4.** The model distinguishes no February move, a one-time move and a recurring move. The dates and mark count show its application. Outstanding are change identity, list position, prior processing and an earlier eligible entry ahead of an exact match.
* **In the model — H5, O5, O8, O9.** The retained walk and restart keep equality, overshoot and the independent first-date choice. Outstanding are separate stored start and continuing date, row and period numbers, balances, remaining copies, fallback and the independent end-date lookup.
* **In the model — O17, T1.** One synchronous call gives ordered dates for either observation. Outstanding are independent outcomes for the two views, extra periods, shared row mutations and changes surviving refusal.
* **Outstanding — O3, I1, I8, R4.** Ordinary calls choose the tenant loan, eligibility, calculator, allocator or fallback and calendar inputs before O4. A missing loan or refusal can prevent the call. The fixture starts after those choices.
* **Outstanding — O6.** Retention takes every eligible change, can rewind one recurring change and can mark a match. O11 takes at most one and O9 searches for an exact end date without advancing. The original rows here carry no move.
* **Outstanding — O7, O13, O14, O15, O16, O71.** Keep the stored start, resets and credit from replay separate from later allocation, payoff and skipped rows. Two copies on one day can share an intermediate row. Interest-first allocation can add a row. Other methods can defer credit. Rest can follow a recurring restart while compounding follows its own dates.
* **Outstanding — O72, O73.** Declining and flat calculations both use O5's carried period in the last-payment adjustment. Their different interest and principal calculations precede it. The fixture returns 100 regardless of period (`Fixture.java.in:468–472`).
* **Outstanding — O12, I6.** Preserve the end limit after change lookup, historical or current recurrence, applicable charges, grouped draws and individual down payments. The generator groups at lines 1946–1978, replays totals at 2362–2383 and tests the balance plus the draw before creating separate down payments at 1017–1048.
* **Outstanding — O18, O19, O67.** Full regeneration and internal replay feed later calls through the rows and recalculation stamp they leave. Installation from periods or installments can copy into the first matching number and remove absent numbers. Object identity can survive a new date (`LoanScheduleComponent.java:39–104`).
* **Outstanding — O20, O21, O22, T3.** Posting has the outer loan before a separate quote reload. Another write can intervene. A covering quote supplies a limit, a batch skip or caught failure can leave none. The outer loan then takes direct allocation or replay (`LoanAccountDomainServiceJpaHelper.java:42–74`, `LoanAccountDomainServiceJpa.java:249–274`).
* **Outstanding — O23, O24, T4.** A quote can use stored amounts or a capped O4 call. The inquiry reuses the terms and iterator for an uncapped O4 call and selects future periods. Ordinary O3 constructs terms anew. A projection can touch managed rows without installing a list.
* **Outstanding — O25, O28, O30.** Import, transfer and goodwill enter O20 with the selected loan, kind, date, amount and prior work. After those choices the import label, transfer response and command name supply no date to O20.
* **Outstanding — O26, O27.** Collection and group entries also enter O20. Keep the first validation, shared transaction where applicable, child or entry order, failures and repeated access to a loan.
* **Outstanding — O29, O33.** Recovery and interest waiver share O22's allocation decision with posting. Their distinct limits, amounts and eligibility precede replay.
* **Outstanding — O31, O32.** A down payment enters posting with its own kind and advances only the row number in retention. Correction enters O22 after reversal with the earlier cutoff and can supply no replacement payment. Full reversals can instead seed a later call through regeneration.
* **Outstanding — O34, O35, O36, O37.** Payment waivers and refunds can enter O3 before the new entry is appended. Keep target eligibility, the transaction supplying the cutoff and whether a derived refund forces replay.
* **Outstanding — O38, O39, O40.** Charge addition, overdue processing and waiver enter O3 with different earlier dates or the waiver date. Keep compounding, allocation and replay decisions.
* **Outstanding — O41, O42.** Charge and credit extensions feed H2 through a new additional row or a changed last date. A credit can also change principal on a normal row.
* **Outstanding — O43, O45, O74, O75.** Variable edits and clearing changes feed later rebuilds through the resulting terms and rows. Keep retargeting, cancellation, deletion of all changes, and each insertion or deletion even if the net count is unchanged.
* **Outstanding — O46, O50, I5, R6.** Submission and rejection determine the request, linked proposals and their status. Ordinary mapping selects active changes. The generator takes the caller's list.
* **Outstanding — O47, O48, O49.** All reach O4. Fixed-range projection replaces the lists with combined changes and uses projected dates for amounts. Preview removes predecessors and can append the same adjusted successor twice. Approval archives rows, deactivates predecessors, rewrites later sources along two date series, activates changes, replaces the lists and installs the result. See `LoanRescheduleRequestWritePlatformServiceImpl.java:339–346,438–494`, `LoanReschedulePreviewPlatformServiceImpl.java:107–120` and `LoanTermVariationsDataWrapper.java:91–103,132–158`.
* **Outstanding — O51, O52, O53, O54.** Bulk and single disbursement share the date and amount decision. Keep prior batch work, first unpaid date, recurring move and missed draw. Targeted and untargeted tranche edits feed O3 without a cutoff after different validation and principal changes.
* **Outstanding — O55, O56.** Undoing all disbursement or just the last one changes which draws, transactions, terms and moves survive into the next schedule.
* **Outstanding — O57, O58.** Write-off shares closure's removal of outstanding tranches before O3, using its own transaction date and resulting principal.
* **Outstanding — O60, O61.** Charge-off blocks cumulative O3. Reversal can reopen it and supply a fresh schedule for a subsequent call.
* **Outstanding — O62, T7.** Meeting changes select related loans before rewriting rows or regenerating. Calendar, tranche and authorization writes can intervene between reading a schedule, archiving it and replacing it.
* **Outstanding — O63, O64, O65, O66, T5, R3, R5.** Close of business enters O66 with a loaded loan. General and office jobs select IDs first. Keep later loads, parallel batches, action and business dates, retries and a previous completion changing the cutoff. Workers can share the date map (`ThreadLocalContextUtil.java:111–124`, `RecalculateInterestForLoanTasklet.java:131–137`, `RecalculateInterestPoster.java:47–62`). Wait duration adds no date decision once intervening work and effective dates are known.
* **Outstanding — O70, T2, T6, R1.** Keep lock rejection or entry, ordered reads, save, flush, commit, failure and reread separately. The batch lock checks do not establish serialization of all callers.

### Left out

* **O44** shares O43's preparation. Its own preview regenerates with a null cutoff (`LoanScheduleAssembler.java:1076–1082`). Any managed changes remain under T4.
* **O59** directly replaces the tail with a foreclosure payoff row (`LoanAccountDomainServiceJpa.java:975–1017`). Any resulting rows enter a later walk under H2 and charge effects remain under H6.
* **O68** rejects cumulative loans before regeneration (`LoanRecalculationService.java:83–93,138–142`).
* **O69** uses no cutoff, clears managed records, requests rollback and restores business dates (`LoanPointInTimeServiceImpl.java:59–98`).
* **I7** predicates, hierarchy and page size select IDs. Once selection, load time, context and order are kept under O62–O66 and T5, those query details supply no rebuild date (`LoanReadPlatformServiceImpl.java:674–693,734–755`).

### Open

* **T2, T4, T7 with R1.** Which child edits advance the loan version, when managed changes flush and which competing writes each tenant rejects remain unknown. The durable prefix, moves and suffix after overlap are unchecked.
* **I4, I5, I6 with R2, R4, R6.** Which equal-source authorizations or competing calendar histories can coexist in each configuration remains unknown. Their order and effective dates are unchecked. Multiple changes on distinct dates remain outstanding.

### Earlier histories and faults

The selection study's candidate S calls for comparing the whole sequence with original terms and authorized changes after storage. Here the comparison ends at the generator. These are earlier reports, not new runs.

* FINERACT-1316 combined interest-first processing with overshoot. The walk exercises overshoot. No kept fault restores the processor choice and the study did not replay it separately.
* FINERACT-1449 gave December 29 instead of January 3 on twelve replay inputs. `consume-first` keeps that distinction. The history lists 1,177.12 principal and 152.88 interest, while `LoanRescheduleWithAdvancePaymentTest.java:270–275` expects 1,177.13 and 152.87. Neither calculation runs here. Amounts matter where they end the schedule.
* FINERACT-1450 concerns equality (`exclude-equality`). The replay's first reported failure stayed on 1449. Case fields and preview text showed the February start disappear. The study reports a later build naming the equality failure separately. A fault credited at the same failure as unmodified code supplies no independent evidence.
* The follow-up also concerned adjusted dates and preserving variations. The August 31 test starts with a payment on the June 14 due date and a July 15 payment, without an advance before the first installment. `lose-move` looks at the previous date and `propagate-once` carries a single move forward. Neither exercises a retained move.
* With the old rollback the February cutoff gave six refusals, then duplicate January and missing March after the first-date fix. The study reports all 18 inputs matched after the conditional rollback in FINERACT-1748, still without faults for the two move cases at that stage. Ordered slots expose duplication. Refusal has no separate effect here.
* `retain-cutoff` changes the strict comparison and `double-application` adds a mark. `preview-loses-regenerated-periods` drops the suffix only from periods, the difference the three probes saw above.
* The fixture excludes anchors above 28 and unrolling on the first. The separate month-end tests exercise clamping and forward rollover without this partial history. FINERACT-2031 and 3034 involve holiday shifts excluded by the rule. The study's repeated holiday rebuilds compared a set and count, which can miss a permutation. Repetition without holidays remains outstanding.

See the [selection history](../../../docs/guard-selection/history/cases.md), [1449 replay](../../../docs/guard-selection/replay/FINERACT-1449.md), [1450 replay](../../../docs/guard-selection/replay/FINERACT-1450.md), [replay limits](../../../docs/guard-selection/replay.md) and [revalidation](../../../docs/guard-selection/revalidation.md).
