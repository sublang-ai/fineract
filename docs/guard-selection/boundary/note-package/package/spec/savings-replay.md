# savings-replay: Savings replay

## Intent

Reconcile the balances written by savings transaction replay and summary refresh with the same effective history.

Book balance includes posted movements. A hold reserves funds without moving them. Available balance is the amount left for withdrawal after reservations.

## External Behavior

### savings-replay-1

Where an ordinary savings account has no interest or minimum balance and its dated history consists of deposits, withdrawals, paid fees and savings holds, when the system completes a full replay from zero or a replay from the saved pivot balance and refreshes the summary, it shall reconcile every live row and the account totals to that opening balance plus the movements in date order, adding deposits and subtracting withdrawals and fees through each row, ignoring reversed originals and reversal records, counting live replacements once, using the final book balance for the summary and deducting outstanding holds only from the amount available to withdraw.

## Verification

### savings-replay-2

When `spex verify` checks savings replay, it shall find the balances reconcile [[savings-replay-1](#savings-replay-1)] in each case:

- permitted — two credits and a fee: replay from zero with deposits of 60 and 40, a withdrawal of 30, a fee of 5 and a hold of 10. The rows show 60, 100, 70, 65 and 65, the summary shows 65 and 55 is available.
- permitted — corrected fee after pivot: start at 10, deposit 60 and 45, withdraw 30, reverse a fee of 15 with a reversal record, replace it with a fee of 10 and hold 10. The replacement and summary show 75 and 65 is available.
- forbidden — fee missing from summary: replay the first history and report 70 in the summary.
- forbidden — hidden running error: replay the first history and store 100 at the withdrawal even though the summary shows 65.
- forbidden — reversed fee counted again: replay the corrected history from 10 and report 60 in the summary.
- forbidden — hold spent twice: replay the first history and report only 45 available.
