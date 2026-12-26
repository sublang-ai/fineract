# interest: Monthly savings interest

## Intent

Protect a savings customer's balance when a job follows a manual payment or repeats a month after recalculation.

The cutoff is the last day paid. For example, a manual run as of March 25 pays through March 24. A live posting is one that has not been reversed.

## External Behavior

### interest-1

For monthly savings interest dated at period end, the system shall divide the month at each live manual credit cutoff, including the cutoff day in the preceding period and starting the next period the following day.

### interest-2

For each due savings period, the system shall treat net interest of either sign as one component unless overdraft is allowed and an interest receivable mapping is present, in which case credit and overdraft interest are separate components and only nonzero components apply.

### interest-3

When a manual credit or month-end savings interest run completes successfully, the system shall leave exactly one live posting for each applicable component [[interest-2](#interest-2)] of each period due through that cutoff [[interest-1](#interest-1)] and no others, each dated at period end for the current signed amount, so that a rerun preserves the balance contribution and a correction replaces any obsolete posting.

## Verification

### interest-4

When `spex verify` exercises monthly savings posting, it shall find each period and component posted exactly once at the current amount [[interest-3](#interest-3)] in these cases:

- permitted — manual then job: at one unit per day a manual credit pays March 1–24, the job adds only March 25–31 and a rerun still leaves those two credits totaling 31.
- forbidden — overlap: after the same 24 the job adds a full March credit, leaving 55.
- permitted — whole month: without manual payment the job pays March once for 31.
- permitted — net correction: a monthly overdraft charge of 5 stays single on rerun and recalculation to a credit of 7 leaves only that credit.
- forbidden — repeated debit: a second run leaves two unsplit overdraft charges of 5, debiting 10.
- forbidden — obsolete debit: recalculation from an unsplit charge of 5 to a credit of 7 leaves both live for a net credit of 2.
- permitted — separate components: a split account keeps a credit of 7 and a charge of 5 on the same date through a rerun, then keeps only the credit when the charge falls to zero.
- forbidden — lost credit: a split month earning 7 and owing 5 ends with only the charge.
- forbidden — phantom component: a split month earning 7 and owing zero also receives a zero posting.
- forbidden — offsetting errors: a split month earning 7 and owing 5 leaves one credit and one charge with incorrect amounts but the same net credit of 2.
- permitted — posted during the job: the month-end job reads an ordinary account earning 31 for March, a manual posting for the whole month then completes for 31, and the job completes successfully; exactly one live March credit of 31 remains.
- forbidden — posted twice during the job: after the same read and manual posting the job completes successfully with two live March credits of 31, totaling 62.
