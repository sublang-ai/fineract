# command-retries: Command retries

## Intent

Protect standalone synchronous commands in the legacy command service from repeated execution when the caller or the service retries. The typed `CommandDispatcher` uses a separate command store.

An attempt includes the business write and its receipt. A lost response may follow a successful commit. A rollback leaves the business effect absent. A new call and a retry within the original call can address the same command.

The optional cleanup job can purge a processed command whose original UTC creation time is at or before the run's UTC time minus the configured number of days. Reaching that age alone leaves the key protected. Once cleanup commits the eligible deletion, a fresh request can use the same key for a new command.

Automatic cleanup starts inactive. A manual run still uses the configured number of days, initially 30, even when the setting's enabled flag is off. Zero days makes a processed record eligible immediately. If the setting or its value is missing, the job leaves the records in place.

## External Behavior

### command-retries-1

While a standalone legacy synchronous command has committed a business write, when another attempt starts for the same tenant, action, entity and idempotency key, Fineract shall neither invoke its handler nor commit another business write, even on an internal retry after a lost commit acknowledgement. This protection ends only when cleanup commits deletion of the processed record at or after the configured number of days from its original UTC creation time.

## Verification

### command-retries-2

When `spex verify` checks standalone legacy synchronous commands, it shall find that each attempt respects the first business commit until eligible cleanup [[command-retries-1](#command-retries-1)] in these cases:

- permitted — lost acknowledgement: The handler runs and the business write and receipt commit, but the acknowledgement is lost. The internal retry and then a fresh request in the same scope both leave the receipt intact without calling the handler or committing another write.
- permitted — rolled back save: The handler runs and the business write commits, but saving the receipt fails and that save rolls back. A fresh request in the same scope neither runs the handler nor commits another write.
- permitted — independent scope: A command runs and commits its write and receipt. A command in a different scope also runs and commits its write and receipt. Repeating the first request preserves its receipt without running the handler or writing again.
- permitted — retention boundary: A command commits its write and receipt. Exactly one retention period later, a repeat still preserves the receipt without running the handler or writing again. A second command commits its write and receipt in another scope. Cleanup runs. Repeating the second request preserves its receipt without execution. Repeating the first runs its handler and commits a new write and receipt. A further repeat preserves the new receipt without execution.
- forbidden — internal replay: The handler runs and the write and receipt commit, but the acknowledgement is lost. The internal retry runs the handler again and commits a second write with a receipt.
- forbidden — replay after failed save: The handler runs and the business write commits, but saving the receipt fails and that save rolls back. The internal retry runs the handler again and commits a second write.
- forbidden — external replay: The handler runs and commits the write and receipt normally. A fresh request in the same scope runs the handler again and commits a second write with a receipt.
- forbidden — premature reuse: A command commits its write and receipt. Cleanup runs immediately. A fresh request in the same scope runs the handler and commits a second write with a receipt before the first record is old enough for cleanup.
