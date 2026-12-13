# Reviewing loan-dates-2

The observation is the schedule generator's installment list at return.
The binding uses JDK 25 and the local Java compiler, with no dependency downloads.
Run `spex verify --full loan-dates-2` with that JDK on PATH.

## Inputs and boundary

One `rebuild` is one independent, synchronous call to the seven-argument
`AbstractCumulativeLoanScheduleGenerator.rescheduleNextInstallments`.
`LoanTransactionProcessingServiceImpl.getRecalculatedSchedule` calls this overload with
terms from the loan mapper, the transaction processor, holiday details and the
generator's recalculation bounds. The shorter overload forwards here too.
`LoanScheduleService.regenerateRepaymentScheduleWithInterestRecalculation`
passes `LoanScheduleDTO.getInstallments()` to the loan schedule updater when present.
`LoanScheduleDTO.from` stores the supplied list directly.
The guard stops before entity updates, transaction commit and rereading persisted dates.

The driver starts a fresh JVM per event. No instances, clocks, database rows or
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

Spex copies the binding and the three source files into each fresh build.
`Build.java` uses javac source positions to select complete methods by name
and arity. It emits them into a new source file with the fixture collaborators,
omitting the override annotation where the original interface is absent.
It includes all members of `LoanTermVariationsDataWrapper` and supplies its
Lombok getters. No extraction changes a method body. The build compiles only
that generated file with annotation processing off. The module runs Java with
only that output directory on the class path. All paths are relative to the copy.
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
marking calls. Repeating the assignment can leave the final date unchanged. These are final-result checks,
with no guarantee about transient intermediate dates.

## Limits

This is a bounded test of the copied scheduling methods with collaborators,
not a full Fineract build. It excludes mapped input production, actual allocation,
interest, charges, compounding, arrears, prepayment, multiple draws, date
changes outside the one February variation, holidays, concurrent updates,
other schedule strategies, persistence, and paths bypassing the generator.
The processor, money, term, calendar and DTO fixtures can diverge from the
application. Changes outside the three declared source files need separate
review. The generator can still fail on other inputs.
