# savings-journal-routing: GL accounts of savings movements

## Intent

A savings product's accounting books every movement on a savings account to the general ledger (GL) accounts the product prescribes for it.
A movement that crosses zero on an overdrawn account is split between the product's overdraft portfolio control and savings control accounts, and money moved between savings accounts goes through the organization's liability transfer account in the direction the money moves.

A control account carries the savings balance or overdraft. The counteraccount records the other side of the same movement. A split assigns part of a single movement to each control account.

## External Behavior

#### savings-journal-routing-1

When a movement is recorded on a savings account, the system shall record with it its overdrawn part, from the balance before and after it:

| Movement | Balance | Overdrawn part |
| --- | --- | --- |
| Credit | below zero before it | the part that pays down that overdraft: all of it while the balance stays below zero |
| Credit | zero or more before it | none |
| Debit | below zero before it | all of it |
| Debit | zero or more before it | the part that takes the balance below zero, none where it stays at zero or more |

#### savings-journal-routing-2

Where a savings product has cash or accrual accounting, when the product's accounting books an interest posting, a deposit, a withdrawal or an overdraft interest charge on one of its savings accounts, the system shall book the movement's overdrawn part [[savings-journal-routing-1](#savings-journal-routing-1)] to the product's overdraft portfolio control account and the rest to its savings control account, both on the side the table gives for the movement, and the whole amount on the opposite side as the table prescribes, booking the movement to no other account:

| Movement | Overdraft portfolio control and savings control | Opposite side, the whole amount |
| --- | --- | --- |
| Interest posting, cash accounting | Credit | Debit interest on savings |
| Interest posting, accrual accounting | Credit | Debit interest payable |
| Deposit made by an account transfer | Credit | Debit the liability transfer account |
| Any other deposit | Credit | Debit savings reference |
| Withdrawal made by an account transfer | Debit | Credit the liability transfer account |
| Any other withdrawal | Debit | Credit savings reference |
| Overdraft interest charge recognized for the first time | Debit | Credit income from interest |
| Overdraft interest charge settling interest already accrued in full | Debit | Credit interest receivable |

- An overdraft interest charge credits income only to the extent that the interest has not already been recognized. On an accrual product the part settling an outstanding receivable credits that receivable. If only part was accrued, the two credits together must equal the charge. A cash product has no prior accrual.
- An account transfer moves money between two savings accounts: it is a withdrawal on the paying account and a deposit on the receiving one.
- The liability transfer account is the GL account the organization maps to its liability transfer activity; every other account named is the one the savings product maps to that name, and for savings reference the one it maps to the movement's payment type where it maps one.
- Every amount is in the account's currency, and a part of zero is booked to no account.

## Verification

#### savings-journal-routing-3

When `spex verify` checks the journal entries a savings product's accounting books for one movement at a time, it shall find that the code keeps the rule that each part of a savings movement goes to its prescribed account [[savings-journal-routing-2](#savings-journal-routing-2)] at every step it tries, reading the rule by these cases. For overdraft interest, this check covers first recognition on direct posting, cash charges and scheduled settlement of a fully accrued charge. It does not cover partial accrual, direct settlement or a scheduled accrual product charge without a prior accrual.

- permitted — interest pays down part of an overdraft: an accrual product posts interest of 7 to an account overdrawn by 5; its accounting credits 5 to overdraft portfolio control and 2 to savings control, and debits 7 to interest payable;
- forbidden — all interest credited to savings control: the same posting, booked as a credit of all 7 to savings control and nothing to overdraft portfolio control, against a debit of 7 to interest payable;
- forbidden — accrued interest expensed again: the same posting, booked with 5 credited to overdraft portfolio control and 2 to savings control, but with the 7 debited to interest on savings instead of interest payable;
- permitted — a cash product's interest pays down part of an overdraft: a cash product posts interest of 7 to an account overdrawn by 5; its accounting credits 5 to overdraft portfolio control and 2 to savings control, and debits 7 to interest on savings;
- permitted — interest that leaves the account overdrawn: a cash product posts interest of 3 to an account overdrawn by 5; its accounting credits all 3 to overdraft portfolio control and nothing to savings control, and debits 3 to interest on savings;
- permitted — interest on an account in credit: an accrual product posts interest of 7 to an account that is not overdrawn; its accounting credits all 7 to savings control and nothing to overdraft portfolio control, and debits 7 to interest payable;
- permitted — a transfer in pays down part of an overdraft: under an accrual product, an account overdrawn by 5 receives 7 by an account transfer; its accounting credits 5 to overdraft portfolio control and 2 to savings control, and debits 7 to the liability transfer account;
- forbidden — a transfer in debited to savings reference: the same transfer, booked with 5 credited to overdraft portfolio control and 2 to savings control, but with the 7 debited to savings reference instead of the liability transfer account;
- permitted — a deposit pays down part of an overdraft: under a cash product, an account overdrawn by 5 takes an ordinary deposit of 7; its accounting credits 5 to overdraft portfolio control and 2 to savings control, and debits 7 to savings reference;
- permitted — a transfer out overdraws the account: under a cash product, an account holding 2 pays 7 to another account by an account transfer and is left overdrawn by 5; its accounting debits 2 to savings control and 5 to overdraft portfolio control, and credits 7 to the liability transfer account;
- forbidden — a transfer out booked as money coming in: the same transfer, booked as credits of 2 to savings control and 5 to overdraft portfolio control against a debit of 7 to the liability transfer account;
- permitted — a withdrawal from an overdrawn account: under an accrual product, an account overdrawn by 1 makes an ordinary withdrawal of 4; its accounting debits all 4 to overdraft portfolio control and nothing to savings control, and credits 4 to savings reference;
- permitted — overdraft interest partly paid from the balance: an accrual product charges previously unrecognized overdraft interest of 7 to an account holding 2, which leaves it overdrawn by 5; its accounting debits 5 to overdraft portfolio control and 2 to savings control, and credits 7 to income from interest;
- forbidden — overdraft interest debited to savings reference: the same charge, booked as a debit of 7 to savings reference against a credit of 7 to income from interest, with nothing to overdraft portfolio control or savings control;
- permitted — accrued overdraft interest settled: a scheduled charge of 7 settles 7 of outstanding interest receivable on an accrual account holding 2, debiting 2 to savings control and 5 to overdraft portfolio control and crediting 7 to interest receivable;
- forbidden — accrued overdraft interest counted twice: the same charge, with the same split debit, but crediting 7 to income from interest instead of interest receivable;
- forbidden — scheduled debit ignores the savings balance: the same charge, crediting 7 to interest receivable but debiting all 7 to overdraft portfolio control and nothing to savings control;
- permitted — cash charge exhausts the balance: a cash account holding 7 is charged 7 of overdraft interest, debiting 7 to savings control and nothing to overdraft portfolio control, and crediting 7 to income from interest.
