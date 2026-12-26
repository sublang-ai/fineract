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

## Account of transfer-undo-2

This revision adds [the account](account.md) and this comparison. It changes nothing the guard checks.
Both translations still start each undo with a fresh pair and judge the requests, flags and original links at return.

### Outstanding

These differences can change the outcome under [transfer-undo-1](../../../specs/packages/transfer-undo.md#transfer-undo-1). They remain to be covered.

- Recalculation during either call can change the overdraft share of another withdrawal or deposit. Whether only the selected pair reverses and both executions keep their movement links is unchecked when an original is replaced, including a chain of replacements.
- The driver reads only four savings flags. A reversal of another ordinary movement, interest posting or withholding would escape the check that exactly two movements reverse. `extra` flags leftover requests only.
- Prior postings, adjustments and replacements, different execution and movement dates and deposit product rules can change which IDs to request and whether both legs complete. Selection of the current pair and preservation of the other pair after those histories are unchecked.
- Command admission, date limits, owner and product checks, holds, insufficient funds or a failed write can stop work before, between or after the requests. The guard leaves the calls made so far, the two reversals, the execution marker and surviving links unchecked on failure.
- Approval after rollback and retries can repeat work. Exactly one authorized request per leg across attempts, changes before return and which flags and links survive rollback or commit are unchecked.
- Separate details from runs of one instruction and details with no attached instruction are missing. Preservation of instruction ownership there is unchecked.

### Gaps in the evidence

The driver starts with a command and a map. It does not follow the public ID through the API or a real repository, enforce office scope or query storage by both account and movement ID.
One account pair, fixed movement IDs, insertion order, types and a prepared list stand in for account loading, classification and sorting. The joining date check does nothing. Bad or repeated requests are recorded even when the platform could refuse them.
The build omits balance replay, posting, journaling and link updates. The driver uses no database, so it cannot show flush, cascade, orphan removal or commit.
No approved case covers replacement, the corresponding histories with a zero prior share or interest calculation disabled, other corrections, refusal, replay or a missing instruction link.
The cases name three of the sixteen input combinations. Duplicate, unauthorized and wrong-account requests and a missing marker have no separate forbidden case. Of these, only a duplicate request and a missing marker have dedicated patches.
The project reports driver observations only for this guard. The check record contains no traces and its digests were not rechecked here. No new run was made for this comparison.

### Where the entries stand

Java files are named by filename. In the model means what `undo` holds today, including its fixed starting conditions. Outstanding work is separate from the questions of fact left open below.

| Entries | In the model | Outstanding |
| --- | --- | --- |
| H1, H2, H3, I1, I2 | `target` chooses the execution. `shared` ties details membership to instruction identity. `descending` and `sameDay` vary ID order and dates independently. Equal amounts and the account pair are fixed. `reversed` and `intact` check flags and ownership. | Instruction origin independent of details, absent associations and links after earlier replacements. |
| H4, I3, I4 | The details and movement accounts agree. Each owner has a distinct withdrawal and deposit. Requests and the four original flags are read separately. | Other rows, posting order, old overdraft shares and replacement identities. |
| H5, H7, R4 | Both offices accessible, accounts active, no charges or accruals, authorization recorded on each call. | Owner and product eligibility, business date, posting limits, ordered balances, holds and interest settings that govern refusal or correction. |
| H6, O1, I7 | The submitted execution ID reaches the service as the target. The driver records account, movement and permission together. | Whether processing admits a call or repeats it under the same command or key. |
| O2, O3, O4, T1 | One completed `undo` selects the execution, requests both legs, scans each account by ID, runs the accrual scan and marks the execution. | Exceptions, the first flush and changes before the second lookup or final marker. The effects do not record order. |
| O12, O13, O14, O15, O18, O19, O20 | The starting pair supplies posted movements and attached instructions. | Prior account work, actual instruction membership and the date claim that limits repeated runs. |
| O22, O23, O24 | The listed execution ID and membership through details are supplied at entry. | None for the reads themselves. The driver supplies these IDs and links directly. |
| O56, R1, R2 | Distinct row identities, original references, list membership and reversal flags in memory at return. | Managed changes, saves, removals, flush and transaction outcome. |

| Entries | Outstanding in full or in the part named |
| --- | --- |
| O6, O7, I6, T6 | Both savings calls can recalculate and carry links forward. The live savings matches before and after journaling, the last pair for each old ID, the final link on each side and failure on a cycle are missing. |
| O57 | Live outgoing interest-transfer IDs feed the posting calculation. `SavingsAccountInterestCalculator.java:109,133-134` supplies them to the period calculation and `PostingPeriod.java:135-139` checks membership. |
| I5 | Live holds in creation order change the balance test and whether undo finishes. |
| O8, O9, T5, R5 | An attempt may roll back pending approval. A later approval or retry can use the same target. Processing status, key and attempts are missing, as are batch claim and replay outcomes for scheduled production. |
| O42, O43, O44 | A movement dated after execution or a fixed or recurring deposit on one side can change validation and whether both requests take effect. |

### Paths folded together

- O22 and O23 supply the same execution key to O1. O12 returns it as the subresource alongside a separate details ID. O24 joins through details. Paging and ordering can change what is displayed but supply no protection or choice to O2 once the operator has supplied the ID. The fixture includes a target matching the other execution's details ID and one matching no details ID.
- O1 and an approved O9 both enter O2 with a target. O8 can require rollback after the handler runs (`CommandSourceService.java:203-230`). O9 rebuilds the command (`PortfolioCommandSourceWritePlatformServiceImpl.java:98-118`). A fresh fixture forgets the earlier calls. The count across attempts remains outstanding.
- O2 uses details for office access but each movement's own account for O3 (I3). The withdrawal and deposit share O3 and O4 with separate requests and flags. The incoming link is read only after the withdrawal returns and the execution stays live until both return (`AccountTransfersWritePlatformServiceImpl.java:555-569`). A first call that fails or changes a link is missing.
- Both calculation and reposting in O6 recalculate balances. With calculation off, a new row or a zero prior share, the share is set directly. With calculation on, a change from a nonzero share on a stored non-accrual can lead to a copy and reversal (`SavingsAccount.java:741-815`). Reposting can also reverse a posting and withholding (`SavingsAccountPostInterestServiceImpl.java:112-155`). Neither branch is exercised by the immediate O4 scan.
- O7 looks up live transfers on either side of the old IDs for accounting and again to update links (`SavingsAccountDomainServiceJpa.java:301-307`, `AccountTransferRepository.java:46-47`, `SavingsAccountTransfersServiceImpl.java:44-131`). The guard could see a changed original flag or link at return but has no history to cause it or distinguish replacement from loss.
- O12 and O20 both use O13 and O14 after locking the accounts. O12 takes supplied parties and returns both IDs. O20 can take a preloaded account and builds fresh details from the accounts. Independent O13 and O14 calls supply only prior movements. Both routes can produce details with no instruction. The fixture starts after posting and omits changes to older rows and links from either leg.
- O15 attaches an instruction. O18 can reduce the amount after reading the source before the locks. O19 claims the date, skips a zero count and records history separately. O20 creates new details without attaching the instruction (`StandingInstructionExecutionServiceImpl.java:39-64`, `AccountTransferAssembler.java:120-131`, `AccountTransferDetails.java:83-88`). A successful O21 replay takes the same claim path. Equal posted amounts are kept, the claim and separate provenance are missing.
- O42 uses O20 with a possible next-day shift for both movements (`AccountTransfersWritePlatformServiceImpl.java:427-445`). O43 and O44 use it for linked activation funding, including activation charges in O43. O45, O46, O47, O48 and O49 use it for transfers on closure, maturity or early closure. Only a resulting live pair on active accounts can enter O2. Product, status, dated history and eligibility are missing from the common starting pair.
- O26 and O30 reach O3 with different permission and account checks. O27 adjusts a movement, O28 adds a counter-entry and O29 processes a reference group. O50 and O52 undo deposit movements and O51 and O53 adjust them under product checks. None supplies O2's execution target. Prior reversals, replacement links and balances from these paths are outstanding at entry.
- O39 calculates and O40 can repost and update links through O7. O41 writes by batch after a version check and does not run that link update. The fixture skips all three routes to earlier balances, postings and reversals. Their effects on the next undo remain outstanding.

### Left out

| Entries or parts | What shows they do not decide this undo |
| --- | --- |
| H2, O16, O17, O25 | Editing terms or marking an instruction deleted changes no established execution link. History records no target execution ID. O2 reads neither recurrence nor history. |
| O1, O10, O11 | Other commands, rejection and deletion of pending records do not invoke O2. Admission of an attempt remains above. |
| O5, I5 | Fee undo requires a qualifying charge, excluded here. Transfer authorization skips the involvement check (`SavingsAccountWritePlatformServiceJpaRepositoryImpl.java:910-916,1086-1100`). |
| O21 | A failed chunk supplies no live pair under the rollback assumption in R5. The failure record names the instruction and supplies no undo target. |
| O26, O27, O28, O29, O30, O39, O40, O41, O50, O51, O52, O53 | As separate calls they have no operator request by execution ID and cannot intervene in an isolated undo. Their prior effects are accounted for above. |
| O31, O32, O33, O34, O35, O36, O37, O38, I6 loan matches | These require a loan side or a loan selector. The two-savings branch calls neither loan adjustment nor list reversal. |
| O45, O46, O47, O48, O49 | Closure itself is never called from O2. Only the resulting state can matter. |
| O54, O55 | Both deletions require pending approval. Neither can delete an active account on this path. |
| O58 | The sum by date supplies no key, balance or decision to O2 through O7. |
| T2, T3, T4, T6, T7, R3 | Competition for creation locks or claims and overlapping independent reads and writes are excluded by isolation. The guard makes no claim that the code serializes them. |
| T5 | After a committed reversal a new request no longer starts with two live transfers. O2 rejects the reversed row. |

### Open

- H1, H2, I2, T3, R5. The origin of several executions on one instruction's details in existing data is unknown. The fixture checks that arrangement but cannot establish that today's scheduler produces it.
- H3, H4, I3, I4, R1. The initial schema permits null movement references and its foreign keys alone do not ensure exclusive ownership or matching accounts (`0001_initial_schema.xml:525-535,7915-7934`). Whether live data contains missing, shared or inconsistent links is unknown. Selection, requests and preservation there are unchecked.
- O56, R2, R3. Deployment-specific commit failures, external writers and independent journal effects are unestablished. Lasting preservation under those conditions is unchecked.

### Questions for the person

Each question below is **as read, no run has shown it**.

- With interest calculation and overdraft enabled, start with 100 and transfer 60 twice. If undoing the first reduces the second withdrawal's overdraft share from 20 to zero, could the undo finish with that original reversed and its live execution pointing to a copy? Must the original IDs survive, or can a replacement preserve ownership?
- If replay reverses an unrelated ordinary movement or corrects a later interest posting and its withholding, do those reversals count against “exactly those two savings movements”?
- Must an otherwise qualifying undo succeed if a date, product or owner check refuses it, or if the recipient has spent the funds and removing the deposit would break a balance limit?
- If both requests occur before rollback and again on approval or retry, does “exactly once” apply per attempt, per approved execution or per operator request?
- Are flags and links judged at service return or after commit? Must links stay intact throughout?
- What establishes ownership for scheduled runs when history names the instruction but the new details do not?
- Does “live” require four distinct live movements linked to the corresponding accounts as well as two unreversed executions?

### Earlier evidence

The ownership study in `docs/guard-selection/README.md:25,31` allows dependent balance recomputation. It does not settle the replacement question.
The FINERACT-2690 replay reports a lookup in the wrong namespace. Undoing the second swept both runs and all four movements. Undoing the first found no match. After repair all 16 steps and 25 records matched and seven faults were caught, but none reproduced same-day collateral reversal on that tree (`docs/guard-selection/replay/FINERACT-2690.md:24-71`).
Here `sweep` iterates the details list after execution lookup. It does not restore the old lookup. The interleaved IDs, request counts and independent flags remain. The eight faults reported in `docs/guard-selection/implementations.md:24` became nine with the accrual scan. The project reports 25 driver observations and zero test observations (`docs/guard-selection/revalidation.md:20,67,71`). The collateral reversal came from a planted fault. Both `same-date` and `accrual-sweep` are present here.
FINERACT-1854 needs distinct loan disbursement IDs and preservation of the earlier same-date tranche. FINERACT-2952 needs fee matching by account and reference even for an earlier fee ID, including adjustment. Missing references take the next-ID fallback. Loans and fees are outside this fixture (`docs/guard-selection/replay.md:150-151`).
The surviving same-date repayment in `docs/guard-selection/evidence.md:64` concerns a loan. The single-transfer API test checks the listed ID and balances without a sibling. `AccountTransferOverdraftTest.java:71-105` checks a backdated deposit replacing a withdrawal before undo. `SavingsAccountTransfersServiceImplTest.java:50-93` checks both sides and chained replacements with mocks. Neither shows a sibling replaced during undo.
