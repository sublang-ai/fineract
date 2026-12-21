# savings-accruals: Savings interest accruals

## Intent

Keep the interest a bank has accrued on a savings account equal to what the account's balance history earns, when a deposit or withdrawal is entered late and when the accrual job runs again.

An accrual books interest the bank owes but has not yet paid. A live accrual is one that has not been reversed. A day's interest is what that day's closing balance earns. The effective date is the day a deposit or withdrawal counts from, which can be earlier than the day it is entered.

## External Behavior

### savings-accruals-1

When a deposit, a withdrawal or an accrual run completes successfully on a savings account with periodic accruals, the system shall leave as live accruals exactly one per earning day for that day's interest on the balance history as it then stands, for every day through the run's date after an accrual run, and after a deposit or withdrawal for only the days before its effective date that were live before it.

## Verification

### savings-accruals-2

When `spex verify` enters late deposits and withdrawals between accrual runs, it shall find the live accruals as required [[savings-accruals-1](#savings-accruals-1)] in these cases, with 1,000 earning 1.00 a day on products that earn on the daily balance or on the average daily balance:

- permitted — late deposit: with 1,000 held, the job accrues 1.00 for each of two days. A deposit of 500 effective on the first day leaves no live accrual, and the next run leaves 1.50 for each day.
- forbidden — stale accruals: after that late deposit both accruals of 1.00 are still live.
- permitted — restricted backdating: where the bank reads only recent transactions, the same late deposit still leaves no live accrual.
- forbidden — stale accruals under restriction: where the bank reads only recent transactions, both accruals of 1.00 are still live after the late deposit.
- permitted — earlier days kept: after two days accrued at 1.00, a deposit of 500 effective on the second day keeps the first day's 1.00 and nothing else.
- permitted — one night: on an average daily balance product 1,000 is deposited and accrues 1.00. The next day it is withdrawn in full and the job runs again, leaving only the first day's 1.00.
- forbidden — counted twice: after that withdrawal the second run adds another 1.00 on the second day.
- permitted — quiet day: on an average daily balance product, on the second day 1,000 is entered for the first day, the job accrues, 500 more is deposited and the job runs again on the third day, leaving 1.00, 1.50 and 1.50.
- forbidden — lost day: that last run leaves nothing for the third day.
- forbidden — lump: that last run leaves one accrual for several days' interest on the third day.
- forbidden — duplicate: a second run on the same day leaves two live accruals of 1.00 for one day.
