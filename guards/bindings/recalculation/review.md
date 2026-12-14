# Reviewing loan-dates-2

The driver reads the returned installments. [SchedulePreviewTest](SchedulePreviewTest.java)
also checks the repayment periods returned for preview.
The binding uses JDK 25 and the local Java compiler, with no dependency downloads.
Run `spex verify --full loan-dates-2` with that JDK on PATH.

## Inputs and boundary

One `rebuild` is one independent, synchronous call to
`AbstractLoanScheduleGenerator.rescheduleNextInstallments`, as named in this revision.
`Loan` (via `regenerateScheduleWithReprocessingTransactions`), `LoanScheduleAssembler`,
`LoanRescheduleRequestWritePlatformServiceImpl` and `LoanReschedulePreviewPlatformServiceImpl`
call the public six-argument overload, which forwards the cutoff and a null end
date to the private seven-argument overload. The driver calls the seven-argument
overload with that null end date; the preview test calls the six-argument one.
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
  come from `LoanRescheduleWithAdvancePaymentTest.testMultipleAdvancePaymentWithReschedule`,
  which the FINERACT-1449 commit adds.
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
It also copies the nested `LoanTermVariationParams` and `ScheduleCurrentPeriodParams`
classes of this revision's generator, the date generator's working-day and holiday
checks, and all members of `LoanTermVariationsDataWrapper`, which has explicit getters here. No extraction changes a method body. The build compiles the
generated fixture, test and recorder with annotation processing off. Both
commands load only that copy's `schedule-build` directory.
The fixture neither parses source for a verdict nor computes expected schedules.

1. `fetchRetainedInstallments` takes rows strictly before the cutoff.
   The grace-period trim cannot drop an interest-bearing final row.
   The retained-row loop in `rescheduleNextInstallments` advances the schedule
   cursor and rolls it back on equality or overshoot. Since the second
   FINERACT-1450 commit it also rolls back where the generated date differs
   from the retained row's date, and since FINERACT-1748 only where a due-date
   variation is pending at that date. It supplies the partial
   parameters, including actual date, through the factory in the fixture,
   following `LoanScheduleParams.createLoanScheduleParamsForPartialUpdate`.
2. The five-argument `generate` clears first-repayment handling on a partial
   update only once the cursor has reached the first repayment date (the
   condition FINERACT-1449 adds; before that commit it cleared it on every
   partial update). `DefaultScheduledDateGenerator`
   chooses that date or advances a month. The fixture's monthly resolver is
   the identity for the third-day seed, as in this revision's `CalendarUtils.adjustDate`.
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
5. Before FINERACT-1449 the generator could refuse a rebuild with the production
   `ScheduleDateException` ("Due date can't be before period start date").
   The fixture's exception of that name is thrown only by the copied
   `generate`. The driver and the preview test report such a refusal as
   no schedule: nothing retained and every date slot zero. Any other
   exception still fails the binding.

The observations separate skipping January, retaining an unchanged row on
the cutoff, dropping February's move, leaking it into March and marking
the same variation processed twice. That count measures the generator's
marking calls. Repeating the assignment can leave the final date unchanged.

## What the preview adds

Each test reads one `LoanScheduleDTO` from one rebuild. It checks retained
row identities on the installment list and reads the contractual dates from
the same schedule's repayment periods. In `AbstractLoanScheduleGenerator`,
`createLoanScheduleModelPeriod` copies each retained row's date and recalculated
interest flag in input order. The test checks
that each advance period has that flag and its original row's date before
skipping it. A missing or misplaced advance fails the test.

For the regenerated suffix, `addLoanRepaymentScheduleInstallment` takes each
new installment's due date directly from `periodDueDate()`.
The generator separately appends those periods to the preview.
`LoanReschedulePreviewPlatformServiceImpl.previewLoanReschedule` returns that
period list in the schedule model, which
`RescheduleLoansApiResource` serializes.
The test observes the generator's return, before API serialization.
After recording all three previews it also checks each period sequence
against the installment dates on that same DTO. This assertion is separate
from the effects judged by TLC.

On develop all three preview records matched alongside the driver's 26 records.
This replay revision's results are in `docs/guard-replay/FINERACT-1449/`.

`LoanRescheduleWithAdvancePaymentTest`, added by the second FINERACT-1450 commit,
checks one advance through the API on a twelve-month loan. The FINERACT-1449
commit adds the two-advance test. No test of this revision
observes these two return values on the declared snapshots.

## Limits

This test of the copied scheduling methods excludes mapped input production, actual allocation,
interest, charges, compounding, arrears, prepayment, multiple draws, date
changes outside the one February variation, holidays, concurrent updates,
other schedule strategies, persistence, and paths bypassing the generator.
The processor, money, term, calendar and DTO fixtures can diverge from the
application. Neither observation sees transient dates, downstream changes
or a writer bypassing this generator.
