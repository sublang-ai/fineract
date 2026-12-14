# Review of transfer-undo-2

## Where the observation begins and ends

An operator chooses an execution by the ID on a listed transfer.
The API sends that ID through CommandWrapperBuilder.undoAccountTransfer and UndoAccountTransferCommandHandler.processCommand forwards the command to AccountTransfersWritePlatformServiceImpl.undo.
The driver starts at this last boundary, with a JsonCommand adapter returning the chosen execution ID.
The rule concerns requests made by the transfer service and the resulting transfer and savings reversal flags and transfer links in memory.
It does not assert that the savings service actually reversed balances, fees or ledger entries, or that the database committed.
In particular, no test infers a request from a simulated balance change.

The build uses the JDK compiler's syntax trees and source positions to compile whole method declarations from the five copied files.
This includes undo, validateAccessRights, throwUnsupported, all three account-type predicates and every method and constructor of both transfer domain classes.
The savings classes contribute SavingsAccount.undoTransaction(Long), validateAttemptToUndoTransferRelatedTransactions, reverseAccrualsFrom and SavingsAccountTransaction.isIdentifiedBy, getSavingsAccount, getTransactionDate, getDateOf, isAccrual, isReversed and reverse.
It also copies transfer domain fields with their initializers, omitting persistence annotations.
Driver.java.in supplies the service fields, the inherited row ID, three Lombok accessors and narrow collaborator types.
A change to class wiring, inherited behavior, annotations or generated accessors alone may escape this check.
A new method dependency may require adding it to the build.
Each JVM compiles or runs from the copy with an explicit local classpath, no Gradle outputs, source downloads or external project paths.
Only the Java standard library and JDK tools come from the installed JDK.

## One undo event

Each event builds fresh fixtures before calling the service.
The details and execution factories and addAccountTransferTransaction establish the same links used by AccountTransferAssembler for savings transfers.
Both transfers move USD 32.15 from savings account 801 to 802.
The input represents already posted rows, without running the scheduler or posting pipeline.

| Parameter | How the driver supplies it before the call |
| --- | --- |
| target | First or second occurrence, by the execution row's ID, independently of monetary amount, list rank and date |
| shared | Both rows under details 301 with one standing instruction, or different instructions under details 301 and 309 |
| sameDay | Both January 7, 2026, or the second on January 8 |
| descending | Assign execution IDs 309 then 301, or 301 then 309, deliberately overlapping the details ID namespace |

The first withdrawal and deposit have IDs 411 and 427, the second 413 and 429.
Even when dates and amounts coincide, each movement has its own identity.
Run holds the original movement, details and instruction references separately from the mutable rows.

The repository adapter returns the row keyed by the ID actually requested by the service.
The context accepts both office hierarchies.
SavingsAccountWritePlatformService.undoTransaction receives an account ID, movement ID and allowAccountTransferModification flag.
The savings adapter records every tuple. For each distinct authorized pair present on the named account, it calls SavingsAccount.undoTransaction(Long) with the requested movement ID.
That domain method scans both movements on the account and invokes SavingsAccountTransaction.reverse on the one it finds.
It then runs the production reverseAccrualsFrom scan on the same rows.
The fixture supplies the complete list already in date order and labels the rows WITHDRAWAL or DEPOSIT.
The scan must exclude both types even when the sibling falls on or after the selected date.
The fixture supplies ordinary withdrawal and deposit rows with no charges, accruals or client transfer date restrictions.
The adapter returns success even for malformed or repeated requests so that they remain observable after return.
In production the savings platform service or domain can reject those requests.
These fields follow SavingsAccountWritePlatformServiceJpaRepositoryImpl.undoTransaction, which looks up a movement by both IDs and distinguishes transfers using that flag.
The command result builder accepts the entity ID, which is outside this rule.
The loan collaborators fail on attempts at loan adjustment.

## Reading the effects

The authorized caller and two live rows satisfy the rule's conditions for every event.
When is the operator's undo, While holds on every fixture, and Shall requires just the selected execution and its own two requests and two savings reversals, no extras and intact links.
In Effect, findById selects an execution, validateAccessRights succeeds, the savings branch sends its two linked movements with authorization, and AccountTransferTransaction.reverse sets its reversed field.
No other branch applies to these accounts.
After returns to a fresh pair because each event is an isolated attempt in its own JVM.
The handler's transaction annotation does not establish serialization between concurrent requests.
The test imposes isolation and makes no concurrency claim.

| Observation after return | Failure it can distinguish |
| --- | --- |
| reversed reads each row's actual flag | Missing marker or every execution under a shared instruction marked |
| withdrawals and deposits each consume one recorded authorized tuple per original owner, without consulting the requested target | Lost leg, wrong movement or another occurrence's deposit |
| reversedWithdrawals and reversedDeposits read the four original savings rows directly | A requested reversal never took effect or also affected a sibling |
| extra reports any remaining tuple | Duplicate calls, crossed account IDs, unknown movements or missing transfer permission |
| intact checks original row links, standing instruction identity and the membership and size of each details list | Detaching a surviving movement, changing instruction or deleting a sibling |

The sweep, omit, cross and detach patches change request scope, omit a deposit, cross occurrences and break links respectively.
Duplicate and unmarked isolate the extra-request check and the reversal marker.
The live and same-date patches leave requests intact and change only the resulting savings flags.
The earlier driver stubbed out the follow-up scan. The accrual-sweep fault removes its type check.
With the same 25 observations covering all 16 steps, undoing one same-day execution now exposes all four savings rows reversed despite only two authorized requests.
The scan can also reach a sibling dated later.

AccountTransfersWritePlatformServiceImplTest covers loan transfers and already-reversed executions.
AccountTransferTest.testUndoAccountTransferUsesSubResourceId checks one transfer and its restored balances through a server.
Neither test observes the request tuples and two sets of linked movements, so this guard uses the driver alone.

No assertion concerns request order or transient link changes restored before return.
Other paths such as reverseTransfersWithFromAccountTransactions, loan reversals, withdrawals with fees, tranche undo, repeated undo of an already reversed row, lookup failures and access denials lie outside this call.
No controller, authorization infrastructure, persistence mapping or savings platform service implementation is executed.

## Replay on the revision before FINERACT-2690

In this revision the transfer domain classes live in fineract-provider.
AccountTransfersApiResource.accountTransferOperation passes the path ID unchanged to CommandWrapperBuilder.undoAccountTransfer, and UndoAccountTransferCommandHandler forwards the command to the service.
The listed and retrieved transfer ID is m_account_transfer_transaction.id, which AccountTransfersMapper selects as att.id.
The driver therefore still supplies the chosen execution's row ID as the command's entity ID, as an operator of that revision would.
This revision's undo resolves that ID through accountTransferDetailRepository, so the driver adds a details repository keyed by the details record's own ID.
A lookup or already-reversed refusal is thrown before any change, so the driver catches only those two exceptions and reads the state at return.
This revision's SavingsAccount undoes charges inline, so the driver adds a charge type, a currency and an amount accessor that fail if reached.
No fixture movement is a charge or waiver, so none of them is reached.
