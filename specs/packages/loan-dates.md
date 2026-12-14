# loan-dates: Loan repayment dates

## Intent

Keep a borrower's contractual dates through a partial recalculation after advance repayments.

The cutoff separates the retained prefix from installments to rebuild. An advance is a payment before a due date. A one-time date change affects one installment, while a recurring change also moves the dates that follow.

## External Behavior

### loan-dates-1

Where a monthly cumulative loan has an explicit first due date, positive interest on retained rows and no holiday or term-length adjustment, when Fineract partially rebuilds its schedule after advance payments, it shall retain only rows strictly before the cutoff and regenerate the complete ordered contractual sequence from the first affected installment, including one due on the cutoff, without counting advances as scheduled installments and applying each authorized date change exactly once to its designated installment and to subsequent dates only for a recurring change.

## Verification

### loan-dates-2

When `spex verify` checks a loan disbursed November 29 with three monthly installments starting January 3 and a one-unit advance on December 2, it shall find that the rebuild preserves due dates [[loan-dates-1](#loan-dates-1)] in these cases:

- permitted — two advances: a second one-unit advance on December 3 and a December 4 cutoff leave January 3, February 3 and March 3.
- permitted — first due today: with the same two advances and a January 3 cutoff, January 3 is regenerated, followed by February 3 and March 3.
- permitted — one installment moves: with one advance and a February 3 cutoff, January 3 stands and a single authorized move to February 4 leaves March 3 unchanged.
- permitted — change continues: with two advances and a January 3 cutoff, a recurring move from February 3 to February 4 gives January 3, February 4 and March 4.
- forbidden — advance consumes first date: the two advances and a December 4 cutoff put the first installment on December 29.
- forbidden — equality skips first date: with one advance and a January 3 cutoff, the first regenerated installment falls on February 3.
- forbidden — move lost: with one advance and a February 3 cutoff, the authorized single move to February 4 leaves the installment on February 3.
- forbidden — move leaks: with one advance and a February 3 cutoff, the authorized single move to February 4 also moves March 3 to March 4.
