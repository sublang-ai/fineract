## rule-only

# savings-credits: Savings balance after incoming transfers

## Intent

Keep a savings account's book balance equal to what its recorded incoming transfers add up to.

An incoming transfer is a movement that credits the account from another account. It is reversed when a later movement undoes it.

## External Behavior

### savings-credits-1

While one savings account has several recorded incoming transfers that are not reversed and nothing else changes its balance, when their processing ends, Fineract shall hold a book balance for the account equal to its balance before the processing plus the net amount of each of those incoming transfers, each counted once.

## Verification


=====

## cases

# savings-credits: Savings balance after incoming transfers

## Intent

Keep a savings account's book balance equal to what its recorded incoming transfers add up to.

An incoming transfer is a movement that credits the account from another account. It is reversed when a later movement undoes it.

## External Behavior

### savings-credits-1

While one savings account has several recorded incoming transfers that are not reversed and nothing else changes its balance, when their processing ends, Fineract shall hold a book balance for the account equal to its balance before the processing plus the net amount of each of those incoming transfers, each counted once.

## Verification

### savings-credits-2

When `spex verify` checks savings credits, it shall find the balance reconciled [[savings-credits-1](#savings-credits-1)] in each case:

- permitted — two transfers in turn: an account holds 5, a transfer of 3 arrives and is saved, and then a transfer of 2 arrives; the balance ends at 10 and both transfers stand in the history.
- permitted — two standing instructions overlap: an account holds 5; the job's run for one paying account has picked up its due standing instructions and has not yet credited the account when a standing instruction of another paying account credits 3 and is saved; the first run then credits 2; the balance ends at 10 and both transfers stand in the history.
- forbidden — an overlapping transfer is missing from the balance: the same overlap, ending with both transfers in the history and a balance of 7.
- forbidden — a transfer counted twice: the two transfers in turn, ending with a balance of 13.


=====

## boundary

# savings-credits: Savings balance after incoming transfers

## Intent

Keep a savings account's book balance equal to what its recorded incoming transfers add up to.

An incoming transfer is a movement that credits the account from another account. It is reversed when a later movement undoes it.

Boundary: incoming transfers reach a savings account from an account transfer a person starts and from standing instructions that the scheduled job `Execute Standing Instruction` carries out.
The job handles the standing instructions of different paying accounts in separate runs.
Those runs may overlap in time with each other and with a person's transfer, and several of them may credit the same account.
The rule holds for every order and overlap of these operations.

## External Behavior

### savings-credits-1

While one savings account has several recorded incoming transfers that are not reversed and nothing else changes its balance, when their processing ends, Fineract shall hold a book balance for the account equal to its balance before the processing plus the net amount of each of those incoming transfers, each counted once.

## Verification


=====

## trusted

# savings-credits: Savings balance after incoming transfers

## Intent

Keep a savings account's book balance equal to what its recorded incoming transfers add up to.

An incoming transfer is a movement that credits the account from another account. It is reversed when a later movement undoes it.

Trusted behavior: the rule relies on the following, and a guard may take these and nothing more for granted.

- The database keeps what a committed transaction wrote.
- Every transaction runs at the isolation level the connection pool sets, REPEATABLE READ by default (`spring.datasource.hikari.transactionIsolation`), with the meaning the database in use gives that level.
- A lock taken on an account's row (`PESSIMISTIC_WRITE`) keeps every other transaction from changing or locking that row until the holder's transaction ends.
- Saving an account fails when the row's version differs from the version the saver read.

## External Behavior

### savings-credits-1

While one savings account has several recorded incoming transfers that are not reversed and nothing else changes its balance, when their processing ends, Fineract shall hold a book balance for the account equal to its balance before the processing plus the net amount of each of those incoming transfers, each counted once.

## Verification
