<!-- SPDX-License-Identifier: Apache-2.0 -->
<!-- SPDX-FileCopyrightText: 2026 SubLang International <https://sublang.ai> -->

# savings-journal: Cash accounting for savings payouts and interest

## Intent

Reconcile system journal rows across all writers of a successful cash payout or interest update, including withdrawals nested in early fixed deposit closure.

A posting set groups all journal legs for the same movement. A split can produce several legs in one set. A second copy can balance perfectly and still duplicate the movement.

## External Behavior

### savings-journal-1

Where cash accounting applies, when defining the posting set for a new movement, the system shall assign one equal debit and credit per portion under the movement's savings transaction ID, account and currency, as follows:

- For a cash payout from a positive balance without fees, debit savings control and credit savings reference for the payout.
- For positive interest, debit interest expense separately for each nonzero portion, crediting overdraft control for the amount that repays overdraft and savings control for the remainder.

### savings-journal-2

Where cash accounting applies, when determining the posting set for a previously booked savings movement relative to the operation's opening snapshot, the system shall require the opposite of every stored original row under the same identity, account, currency and amount for a newly reversed movement and no rows for an unchanged or already reversed movement.

### savings-journal-3

Where savings use cash accounting, when a fee-free early fixed deposit closure paying out a positive balance in cash or a savings interest update completes successfully, the system shall add across all writers together exactly one complete posting set per new payout or positive interest movement [[savings-journal-1](#savings-journal-1)] and precisely the rows due for each previously booked movement [[savings-journal-2](#savings-journal-2)], preserving all earlier rows.

## Verification

### savings-journal-4

When `spex verify` checks cash closures and interest updates, it shall find that all writers together book exactly the required rows [[savings-journal-3](#savings-journal-3)] in these cases:

- permitted — cash closure: pay out 100 on early closure with no new interest and add only one payout pair.
- permitted — closing interest: add 7 interest before withdrawing 107 at closure and book one pair for each movement.
- forbidden — missing payout: close for 100 without new interest and add no rows.
- forbidden — two balanced payouts: close for 100 without new interest and book two identical payout pairs.
- forbidden — forgotten interest: add 7 interest before withdrawing 107 and book only the payout pair.
- permitted — split credit: post 7 interest against 5 overdraft and add one pair for 5 and one for 2.
- permitted — unchanged credit: revisit that booked split credit unchanged and add no rows.
- permitted — reverse both portions: reverse that booked split credit and add only the four opposite rows.
- permitted — reversal replay: revisit the already reversed split credit and add no rows.
- forbidden — missing portion: post 7 interest against 5 overdraft and book only the pair for 5.
- forbidden — repeat credit: revisit an unchanged booked credit of 7 without overdraft and add its original pair again.
- forbidden — lost reversal: reverse the booked split credit and add no rows.
