# Rollback and retry of a scheduled interest correction

Run the test with JDK 25 from the project root.

```sh
./gradlew -I guard-tests/scheduled-interest/check.gradle :fineract-savings:test \
  --tests SavingsScheduledJournalDatabaseTest
```

The Gradle init script adds this test and H2 2.4.240 to the savings test classpath for this invocation.

The scheduled writer posts an overdraft charge of 7 against a balance of 2.
A correction replaces the charge with 8 after the product's account mappings have changed.
A temporary database constraint rejects the savings debit on that replacement.
The test checks from a second connection that the original account, transaction and journal rows survive the rollback.
A fresh writer reloads the version, transaction IDs and reversal flags.
It must offset each original leg on its original account and book each replacement leg on the new accounts.
One more run must leave the ledger alone.

The test uses the production SQL with three in-memory tables and an explicit Spring transaction.
It supplies the recalculation result and account mappings. It does not start a server, apply migrations,
test the scheduler's automatic retry advice or check the behavior of another database.
Spex counts only the records from the [journal](../../guards/bindings/savings-journal/review.md)
and [routing](../../guards/bindings/savings-journal-routing/review.md) bindings for these paths.
