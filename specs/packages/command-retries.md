# command-retries: Command retries

## Intent

Protect standalone synchronous commands from repeated execution when the caller or the service retries.

An attempt includes the business write and its receipt. A lost response may follow a successful commit. A rollback leaves the business effect absent. A new call and a retry within the original call can address the same command.

## External Behavior

### command-retries-1

While a business write has already committed for the same tenant, action, entity and idempotency key, when a command attempt starts, Fineract shall neither invoke its handler nor commit another business write, even on an internal retry after a lost commit acknowledgement.

## Verification

### command-retries-2

When `spex verify` checks standalone commands, it shall find that each attempt respects the first business commit [[command-retries-1](#command-retries-1)] in these cases:

- permitted — lost acknowledgement: The handler runs and the business write and receipt commit, but the acknowledgement is lost. The internal retry and then a fresh request in the same scope both leave the receipt intact without calling the handler or committing another write.
- permitted — rolled back save: The handler runs but saving the receipt fails and the transaction rolls back, leaving neither a business write nor a successful receipt. The internal retry runs the handler and commits the write and receipt.
- permitted — independent scope: A command runs and commits its write and receipt. A command in a different scope also runs and commits its write and receipt. Repeating the first request preserves its receipt without running the handler or writing again.
- forbidden — internal replay: The handler runs and the write and receipt commit, but the acknowledgement is lost. The internal retry runs the handler again and commits a second write with a receipt.
- forbidden — external replay: The handler runs and commits the write and receipt normally. A fresh request in the same scope runs the handler again and commits a second write with a receipt.
