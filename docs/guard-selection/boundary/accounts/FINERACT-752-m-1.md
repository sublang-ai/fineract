# Interest postings on savings accounts: what the code does

Words used throughout:

- **Business date**: the day the system takes as today for a tenant.
- **Posting**: an account entry that credits interest, or one that charges overdraft interest.
- **Live**: not marked reversed.
- **Reversal entry**: a separate, opposite entry that names the entry it reverses. It is not itself marked reversed.
- **Posting pass**: the shared steps that work out periods and add or replace postings. There are two versions, O6 and O7.
- **Whole-history mode** and **short-history mode**: two ways to load an account, chosen by a setting (H7). Whole-history is the seeded one.
- **As-on date**: the day a person names when asking to post interest "as of" a day.
- **Ledger entries**: the accounting entries written for account entries.

## Held

### H1 Savings account
- Parts: number, status (submitted, approved, active, closed, transfer states and others), sub-status (none, inactive, dormant, escheat, block kinds), kind (savings, fixed deposit, recurring deposit), client or group, office, product, currency.
- Interest terms: yearly credit rate, yearly overdraft rate, whether overdraft is allowed, overdraft limit, smallest overdraft and smallest balance that earn or cost interest, compounding frequency, posting frequency, calculation method, days in year, lock-in end, withholding tax switch and tax group.
- Interest dates: activation date, and an optional interest start date. When the interest start date is present, a loaded account starts its periods there. Otherwise it starts at activation.
- Posting frequencies: daily, monthly, quarterly, twice a year, yearly, and four "anniversary" kinds counted from the start day.
- Change count: a number raised by one each time the account is saved with changes.
- The interest terms can be edited only while the application is submitted and awaiting approval. The withholding tax switch can be edited later.
- One account differs from another by its generated number.

### H2 Account totals
- Held with the account: total deposits, withdrawals, interest earned, interest posted, overdraft interest, each kind of fee, penalties, withholding tax, balance, day interest was last calculated, and **interest posted till**.
- Interest posted till is the date of the last live posting (either kind) in list order when totals are recomputed. When there is no live posting, the earlier value stays.
- In whole-history mode totals are recomputed from every live entry. The balance is deposits plus interest posted, less withdrawals, fees, penalties, overdraft interest and withholding tax.
- In short-history mode they are recomputed from the entries loaded and the balance held before them.

### H3 Account entry
- Parts: number, account, office, kind, date, amount, reversed or live, running balance after it, part of it in overdraft, last day its balance held and for how many days, manual mark, reversal-entry mark with the entry it reverses, reference number, external id, day it was entered, payment details.
- Kinds: deposit, withdrawal, credit interest posting, overdraft interest posting, withholding tax, withdrawal fee, annual fee, charge payment, waived charge, dividend, accrual, office transfer kinds, hold, release, escheat, written off.
- A credit interest posting adds to the balance. An overdraft interest posting takes from it.
- A posting records no period start, no period end and no component apart from its kind. It holds its date, amount and manual mark.
- The manual mark is set on a posting whose period was cut by a manual date. It is set for either kind.
- One entry differs from another by its generated number. External ids are unique where given. The store does not require account, date and kind together to be unique.

### H4 Withholding tax entry
- An account entry (H3) of its own kind, dated as the posting it goes with. It has amounts per tax component. It holds no link to the posting.

### H5 Manual dates
- Not stored on their own. They are the dates of the live postings with the manual mark, plus the as-on date of the request in hand, which is added last.

### H6 Interest-receivable mapping
- An accounting setting of a product: the ledger account that receives overdraft interest. It is present or absent for each product.
- It is held with the other ledger choices of the product: savings control, interest on savings, interest payable, overdraft portfolio.

### H7 System settings that decide postings
- **Post at the period's last day**: off as seeded. On, a posting is dated the last day of its period. Off, it is dated the next day.
- **Allow entries before the last interest posting**: on as seeded, which gives whole-history mode. Off gives short-history mode.
- **Extra days for short history**: off and 0 as seeded.
- **First month of the financial year**: January when off.
- **Add reversal entries when an entry is reversed**: off as seeded.
- **Allow or refuse past-dated entries**, with a number of tolerated days.
- **Pay a fixed deposit's interest transfer on the next day for period end.**

### H8 Business date
- One date per tenant when the business-date feature is on. Otherwise the calendar day in the tenant's time zone.

### H9 Transfer record
- Links the entries on the two sides of a transfer, with a type such as interest transfer, and a reversed mark. The withdrawals of interest transfers on an account are treated apart when a period's interest is worked out.

### H10 Scheduled job record
- For each job: name, schedule, active mark, currently-running mark, next run time, node, mismatch and misfire marks, and run history with outcome.
- Settings for the interest job: number of threads (10 as seeded) and batch size (100 as seeded).
- One system-wide mark says whether the scheduler is suspended.

### H11 Request record
- For each request to change something: action, target, given content, key against repeats, state (being processed, processed, error, awaiting approval), result.
- One differs from another by action, kind of thing acted on, and key. Those three together are unique in the store.

### H12 Ledger entries for account entries
- Debit and credit lines naming the account entry they stand for.

### H13 Account copy used by the scheduled run
- A copy in memory of the account, its totals, its change count and its entries, taken when the run reads a page of accounts.
- Every entry in the copy has the manual mark "no". The reversal-entry mark is not carried, so a stored reversal entry is an ordinary live entry in the copy.
- The interest start date is not carried, so the copy's periods start at activation, or in short-history mode at interest posted till.
- The tax group is carried without its tax components.

### H14 Funds on hold and charges
- Funds on hold on an account, and charges with due date, amounts and paid amounts. They decide refusals and which charge entries are made.

## Operations

Scheduled jobs apart from O4 (O15, O18, O28, O29, O36, O39, O48, O55 and the job starters in O17) do all the work of one run as one unit of storage, and the operations they start join that unit. When the run ends as failed, nothing the run changed in accounts is stored. When it goes on after a failure of an operation it started, that failure may already have marked the unit to be dropped, and the run then fails at its end (R2). These jobs hold what they changed until the run ends.

### O1 Post interest now on one savings account
Started by a person or program asking to post interest on one savings account, directly, as one item of a batch request, or on approval of a request held for a second person.
Given: account number, optionally an external id.
1. Records the request (H11) as being processed.
2. Checks the content given.
3. Reads the loading mode (H7), then the account and its entries. In whole-history mode it reads without a lock. In short-history mode it reads the account and its recent entries with a lock.
4. Refuses when the client or group is not active. It does not check that the account is active.
5. Reads the settings for posting day and financial year.
6. When the credit rate is above zero, or overdraft is allowed and its rate is above zero, runs O6 up to the business date, without reversal entries. Otherwise changes nothing and ends as a success.
7. Puts the external id, if given, on a new manual posting (I17). When there is no such posting, the external id is not kept.
8. Saves the new entries, then the account with its totals, changed entries and change count.
9. Writes ledger entries for new and newly reversed entries.
10. Announces the event and records the result.

Ends:
- Done: everything from steps 6 to 10 is stored together.
- Refused, failed or stopped partway: none of steps 6 to 9 is stored. The request record is marked with the error where the system could still write it.
- Account changed by another in the meantime: nothing stored, and the whole operation is tried again from a fresh read (R6).

### O2 Post interest as of a day on one savings account
Started by a person or program asking to post interest as of a day, by either of the two ways offered: on the account, or on its list of entries.
Given: account number, as-on date, optionally an external id.
Steps are those of O1 with these differences:
- After step 4 it refuses when the day is missing, before the account was submitted or activated, before the date of any loaded entry (reversed ones included), or later than the business date. In short-history mode a day before interest posted till, less the extra days, is refused.
- In step 6 the as-on date is added to the manual dates. The pass still runs up to the business date, so it covers every period whose posting day has come, those after the as-on date too.
- The period cut at the as-on date ends the day before it, and its posting has the manual mark.
- The posting is dated the as-on date with "post at the period's last day" off, and the day before with it on.

Ends as O1.

### O3 Post interest on a group savings umbrella
Started by a person asking to post interest on a group savings umbrella account.
Given: the umbrella's number.
- Runs the steps of O1, taking the number given as a savings account number. The code read does not go through the members' accounts here.
- Ends as O1, or refused when no savings account has that number.

### O4 Scheduled interest run
Started by its schedule (every midnight in the tenant's time zone as seeded), by a person or program running the job now, by the catch-up of missed runs, or by the job that starts jobs kept for this node.
Given: number of threads, batch size.
1. Claims the job (I13): reads the job record with a lock, and sets the currently-running mark, stored at once. Refused when the mark is already set. A start by the schedule is also refused when it is not yet due or the scheduler is suspended.
2. Reads the loading mode.
3. Reads the first page of accounts (I8) as copies (H13), without locks. The page size is threads times batch size.
4. For each page: splits it into parts and gives each part to a thread as O5. Another thread meanwhile reads the following pages, up to two ahead, starting after the highest account number read. All use the business date the run started with.
5. Waits for the threads. A failure or interruption of any of them is written to the log. The run then stops waiting for the rest of that page and goes on to the next page already read. When reading a following page failed and none is left, the run ends.
6. Ends when there is no page left. A page with no account left after the filters also ends the reading.
7. Clears the currently-running mark and writes the run history.

Ends:
- Done, reported as success, also when some batches failed.
- Failed, when the reading of the first page or the loop itself fails. The batches already stored stay.
- Stopped partway by a shutdown: batches already stored stay, others are not. The currently-running mark stays set until something clears it (O50).

### O5 One batch of the scheduled run
Started by O4.
Given: up to about a batch of account copies read earlier, and the loading mode.
1. For each copy: reads the settings for posting day and financial year and the business date. When the credit rate is above zero, or overdraft is allowed with a rate above zero, runs O7 up to the business date. The stored account is not read again.
2. When any account of the batch fails in step 1, nothing of the batch is stored and the batch ends as failed.
3. When no account of the batch has a new entry with an amount other than zero, ends as done and stores nothing, changed copies included.
4. Updates the totals, interest posted till and change count of every account in the batch, each only where the stored change count equals the one in the copy (I10). When interest posted till is empty, it stores the day interest was last calculated.
5. For an account whose change count differs, writes a warning to the log and leaves the account out of the rest.
6. Adds the new entries with an amount other than zero, each with a new random reference number. A new posting of zero is not added.
7. Updates every other entry of the copy by number: reversed mark, amount, overdraft part, balance fields, and the reversal-entry mark, which it writes as "no".
8. Reads the added entries back by reference number.
9. Writes debit and credit ledger lines for the added entries when the product has the savings control and interest-on-savings ledger accounts. It writes none for the entries it marked reversed.

Ends:
- Done: steps 4 to 9 stored together.
- Failed or stopped partway: nothing of the batch is stored.
- A failure caused by contention in the store can be tried again on the same copies (R7).

### O6 Posting pass on a loaded account
Started within O1 to O3 and the other operations that name it.
Given: a loaded account, the day to go up to, optionally an as-on date, the loading mode, whether to add reversal entries.
1. Takes the day to go up to. For a recurring deposit it is no later than maturity.
2. Runs O8.
3. When the account has no credit rate and no complete overdraft terms (allowed, limit and rate), makes no periods and ends without looking at postings. The totals are recomputed.
4. Collects the manual dates (H5).
5. Divides time into periods, from the interest start date, or activation if there is none, up to the day given. Each period ends on the natural end of its frequency, or the day before a manual date that lies after its first day and no later than its natural end. The manual dates are tried in list order and the first that fits is taken. The next period starts on the next day. The period that contains the day given is included with its natural end.
6. Works out one signed interest amount per period, credit and overdraft interest together. It does not look at the interest-receivable mapping. Periods with an amount of zero are kept.
7. For each period whose posting day is not later than the day given, looks for a live posting on that day (I1):
   - None: adds a posting. Zero or more gives a credit interest posting, less than zero gives an overdraft interest posting of the opposite amount. For a savings account with withholding tax on, adds a tax entry.
   - Found with the same signed amount: leaves it, manual mark included.
   - Found with another amount: marks it reversed, adds a reversal entry when asked to, marks the first live tax entry on that day reversed (I4), adds a new posting as above, and adds a tax entry when one was reversed.
8. Does not look at live postings on days that are not the posting day of one of these periods.
9. When it added anything, runs O8 again.
10. Recomputes the totals (H2).

Ends with the changes held in memory. The operation that started it stores them or drops them.

### O7 Posting pass on a scheduled copy
Started within O5.
Given: a copy (H13), the business date, the loading mode. There is never an as-on date.
1. Sets the start: activation, or in short-history mode interest posted till when present.
2. Runs O9.
3. Collects the manual dates from the copy, which has none, as its manual marks are all "no". Divides periods as O6 step 5, so they end only on natural ends.
4. Works out interest per period:
   - Overdraft allowed and the interest-receivable mapping present: two components, one from entries that left the balance below zero and one from entries that left it above zero. The one the period opens with comes first.
   - Otherwise: one signed amount from all entries.
   - A component with no entries, or whose opening and closing balances are both zero, is left out.
5. For each period or component whose posting day is not later than the business date, looks for a live posting on that day. For a savings account with overdraft allowed, with or without the mapping, it looks by day and component (I2). For others it looks by day (I1).
   - None: adds a posting by sign, as O6 step 7.
   - Same amount: leaves it.
   - Another amount: marks it reversed, marks the first live tax entry on that day reversed, adds a new posting. It adds no reversal entry.
   - A tax entry is made only from a tax group with components, and the copy's tax group has none (H13).
6. Does not look at live postings on other days, nor at a live posting of the other component.
7. When it added anything, runs O9 again. Recomputes the totals.

Ends with the changes in the copy, for O5 to store.

### O8 Recompute running balances on a loaded account
Started within O6 and every operation that calculates interest on a loaded account.
1. Orders entries by date, then time created, then number.
2. Clears the balance fields of reversed entries and reversal entries.
3. Sets the running balance and overdraft part of the others.
4. When an entry that is already stored, is not an accrual and has an overdraft part other than zero now has a different overdraft part, and the account has interest terms: marks it reversed and adds a copy with the same kind, date, amount and manual mark, plus a reversal entry when asked to. This covers postings.
5. Sets for each entry the last day its balance held.

Ends with changes in memory.

### O9 Recompute running balances on a scheduled copy
Started within O7.
- As O8, ordering by date, day entered and number. An already stored entry that is not an accrual is replaced by a copy whenever its overdraft part differs from the one held, zero included. No reversal entry is added.
- Ends with changes in the copy.

### O10 Calculate interest without posting
Started by a person or program asking to calculate interest on a savings account.
1. Loads the account in the mode set, with a lock in short-history mode.
2. Works out periods and interest up to the business date, running O8. Adds no posting.
3. Saves the account with its totals, any replaced entries and change count. Writes ledger entries.

Ends done with all stored, or refused, failed or stopped with nothing stored.

### O11 Deposit
Started by a person or program, by an item in a batch request, by an import row, by an activation with an opening deposit, and by the other operations that name it.
Given: account, date, amount.
1. Loads the account in the mode set when started by a person. Other starters pass an account loaded with its whole history and no lock.
2. Refuses for a blocked account, credit not allowed, an account that is not active, a future date, a date before activation or a past-dated entry the settings forbid.
3. Adds the deposit.
4. When its date is before the last live posting (I6), runs O6 up to the business date, with reversal entries when that setting is on. Otherwise calculates interest as O10 step 2.
5. Checks the balance. Saves entries, then the account. Writes ledger entries, and points transfer records at entries that O8 replaced.

Ends done with all stored, or refused, failed or stopped with nothing stored.

### O12 Withdrawal
Started and carried out as O11, with a withdrawal and any withdrawal fee entry, and refusals for blocked debits and a balance that is too low.

### O13 Forced withdrawal
As O12, started by a person allowed to force it. It accepts a balance below the usual limit.

### O14 Deposit to a group savings umbrella
Started by a person giving amounts for several member accounts. Runs O11 on each member's account in turn, and updates the umbrella total. Any failure drops all of them.

### O15 Dividend payout to savings
Started by the scheduled job that pays share dividends. For each dividend due: loads the savings account without a lock, adds a dividend entry dated the business date, then follows O11 from step 4. It goes on after a failure, and at the end the job ends as failed when there was any. Then no payout of the run is stored.

### O16 Transfer between accounts
Started by a person or program: savings to savings, savings to loan, loan to savings.
- Loads each savings account with its whole history and no lock. Runs O12 on the giving savings account and O11 on the receiving one, and stores a transfer record.
- Ends done with both sides stored, or with nothing stored.

### O17 Funds transfer started by another operation
Started by standing instructions (scheduled), loan disbursement, repayment and fees, the scheduled loan fee transfer, guarantor payments, deposit activation, deposit closure and O18.
- Steps as O16. Some starters pass an account already loaded.
- Ends with the starter. In the scheduled jobs failures are collected and the job ends as failed after the rest. The transfers of one run are stored or dropped together.

### O18 Scheduled transfer of deposit interest to savings
Started by its schedule or a person running the job.
1. Reads the live credit interest postings later than the last live withdrawal, or activation, on active deposits set to pay interest out, once the lock-in has passed.
2. For each: runs O17 for the posting's amount as an interest transfer, dated the posting's date, or the next day when both end-of-period settings are on.
3. Goes on after a refusal for content or balance, and ends as failed when there was any. Any other failure ends it at once. The transfers of a failed run are not stored.

It does not change the posting.

### O19 Refund an overpaid loan to savings
Started by a person. Runs O11 on the receiving savings account beside the loan's entry, with a transfer record. All stored or nothing.

### O20 Undo a transfer
Started by a person undoing a transfer. Refused when the transfer is already reversed. Runs O24 on each savings side, allowed for transfer entries, and marks the transfer reversed. All stored or nothing.

### O21 Undo the transfers of a loan or account
Started by loan changes such as undoing a disbursement or a repayment. For each transfer found, runs O24 on the savings side and marks the transfer reversed. Stored or dropped with the loan's change.

### O22 Payments from another payment system
Started by a program: prepare places a hold, commit releases the hold and withdraws, or deposits, and release lifts the hold.
- Loads the account with its whole history and no lock. Prepare and release add hold entries and save the account. Commit runs O12 or O11.
- All stored or nothing for each request.

### O23 Reverse an entry with a reversal entry
Started by a person or program. Given: account, entry, and whether to take all entries with the same reference number.
1. Loads the account in the mode set. Finds the entry (I5).
2. Refuses when the entry is missing, belongs to a transfer, the account may not be changed or is not active, or the client or group is not active.
3. For each entry: refuses if already reversed, marks it reversed and prepares a reversal entry.
4. For each entry: when it is before the last live posting, runs O6 up to the business date, with reversal entries. Otherwise calculates interest.
5. Checks the balance, saves the account and the entries, writes ledger entries.

Interest postings are not refused as a kind. All stored or nothing.

### O24 Undo an entry
Started by a person or program, by O20, O21, O25 and O30.
1. Loads the account with its whole history and no lock. Finds the entry by number (I5).
2. Refuses when it is missing, belongs to a transfer (unless started by a transfer undo), the account may not be changed or is not active, or the date is not allowed.
3. Marks the entry reversed. Any kind is accepted, a posting of either kind too. It does not refuse one already reversed.
4. For a withdrawal, also marks its fee reversed (I16).
5. When the entry is of a kind that affects interest (deposit, withdrawal, charge, dividend or posting) and its date is before the last posting still live, runs O6 up to the business date. Otherwise calculates interest.
6. Checks the balance, saves, writes ledger entries.

After undoing a posting where step 5 only calculates, there is no live posting on that day until another operation runs a posting pass. All stored or nothing.

### O25 Adjust an entry
Started by a person changing a live deposit or withdrawal.
- Loads with the whole history and no lock. Marks the old entry reversed and adds a new one with the new date and amount. An amount of zero only reverses.
- Runs O6 when either date is before the last live posting. Otherwise calculates interest. Checks, saves, writes ledger entries.
- Refused for other kinds and for reversed entries. All stored or nothing.

### O26 Pay a charge
Started by a person, by O28, O29 and activation.
- Reads the charge and, through it, the account with its whole history and no lock. Refuses for the account's state, the date and the balance.
- Adds the charge payment. When its date is before the last live posting (I6), runs O6 in whole-history mode, whatever the setting. Otherwise calculates interest. Saves, writes ledger entries.
- All stored or nothing.

### O27 Waive a charge
Started by a person.
- Reads the account through the charge without a lock on the account, and in short-history mode reads its recent entries with a lock.
- Adds a waiver entry. When the charge's due date is before the last live posting, runs O6, else calculates interest. Saves, writes ledger entries. All stored or nothing.

### O28 Scheduled payment of due charges
Started by its schedule or a person running the job. For each charge due, runs O26 dated its due day. It goes on after a failure, and ends as failed when there was any. The payments of a failed run are not stored.

### O29 Annual fee
Started by a person, or for all accounts by a scheduled job. Runs O26 for the annual fee. The scheduled job logs a failure and goes on. Whether the rest of the run is then stored follows from the note at the head of this part.

### O30 Stop a recurring charge
Started by a person. Runs O24 on the payments made beyond the charge's due, last one first, then marks the charge inactive. All stored or nothing.

### O31 Add, change or delete a charge
Started by a person. Saves the account with the charge. Adds no account entry. All stored or nothing.

### O32 Activate a savings account
Started by a person, also for all members of a group savings umbrella.
- Loads with the whole history and no lock. Refuses for state and dates. Sets the activation date.
- Runs O11 for the opening deposit, dated the activation day. Adds the activation charges, and runs O6 for them when activation is before the last live posting, else calculates interest.
- Saves, writes ledger entries. The activation day may be in the past, so more than one period may already have ended. A period is posted here only when O6 runs.
- All stored or nothing.

### O33 Account created and activated by the system
Started by operations that open an active account themselves, such as opening a client with a savings product. Creates, approves and activates in one go, then the steps of O32. All stored or nothing.

### O34 Close a savings account
Started by a person, also for all members of a group savings umbrella.
- Loads with the whole history and no lock.
- When asked to check that interest was posted, refuses when no live posting of either kind is dated the closing day (I7).
- When asked to withdraw the balance, runs O12. Otherwise refuses if the balance is not zero.
- Sets the status to closed and saves. It runs no posting pass of its own.
- All stored or nothing.

### O35 Move an account to another office
Started by transfer of a client or group: propose, withdraw, accept or reject.
- Adds an entry of the matching transfer kind, calculates interest up to the transfer day, changes the status, or the office on acceptance, and saves with ledger entries. No posting pass.
- Stored or dropped with the client's or group's transfer.

### O36 Scheduled inactive, dormant and escheat marking
Started by its schedule or a person running the job.
- For each account idle long enough: sets it inactive with any fee and recomputes balances (O8) and totals, or sets it dormant, or adds an escheat entry for the balance and closes it.
- Each account is loaded with its whole history and no lock. The first failure ends the job as failed, and nothing of the run is stored.

### O37 Hold or release an amount
Started by a person or O22. Loads in the mode set. Adds a hold or release entry, saves the account and its change count. No posting pass. All stored or nothing.

### O38 Other account changes
Started by a person: block or unblock the account, credits or debits, assign or remove an officer, change the withholding tax switch.
- Changes the account and its change count. Adds no posting. The withholding switch is refused without a tax group.
- All stored or nothing.

### O39 Scheduled interest accrual
Started by its schedule or a person running the job.
- Reads active accounts with a credit rate on products with accrual accounting, without locks. Reads their manual dates and existing accruals.
- Adds accrual entries, saves each account, writes ledger entries. Adds or reverses no posting.
- All accounts of the run are stored together. Any failure drops them and the job ends as failed.

### O40 Guarantor holds
Started by loan approval, repayment, default and similar. Changes the funds on hold and saves the account. No posting. Stored or dropped with the loan's change.

### O41 Application steps
Started by a person: submit, change, approve, undo approval, reject, withdraw or delete an application.
- Changing sets the interest terms and is accepted only while awaiting approval. Deleting removes an application with any entries it holds.
- Each is stored or dropped whole. None runs a posting pass.

### O42 Imports from a spreadsheet
Started by a person uploading a sheet of accounts or entries for savings, fixed or recurring deposits. Each row is sent as an ordinary request, so it follows the operation it names (O11, O12, O32, O41, O45 and others). Each row is stored or refused on its own. A refused row is counted, its reason is noted in the sheet, and the next row is taken.

### O43 Collection sheet
Started by a person entering a group's payments. Runs a deposit on each savings or recurring account named, loaded with its whole history and no lock, then as O11. A failure of one deposit is passed over and the next one is tried. The deposits are stored with the rest of the sheet, or dropped with it.

### O44 Post interest on a fixed or recurring deposit
Started by a person or program, for one deposit of the kind named.
1. Loads the deposit with its whole history and no lock, whatever the mode setting.
2. Runs O6 up to the business date, without an as-on date and without reversal entries. Interest of a fixed deposit is worked out no later than maturity. For a recurring deposit the pass goes no later than maturity.
3. Saves entries and account, writes ledger entries.

It has no check of its own that the deposit is active. All stored or nothing.

### O45 Fixed or recurring deposit: activate
Started by a person. Runs a deposit or a transfer from the linked account, adds activation charges, runs O6 when activation is before the last live posting, for a fixed deposit up to the earlier of maturity and the business date, else calculates interest. Sets maturity date and amount. All stored or nothing.

### O46 Fixed or recurring deposit: deposit, withdraw, calculate, charges
Started by a person, a collection sheet or a transfer. Loaded with the whole history and no lock.
- Deposit and withdrawal follow O11 and O12. Paying and waiving a charge follow O26 and O27. Calculating follows O10.
- All stored or nothing for each.

### O47 Fixed or recurring deposit: undo or adjust an entry
Started by a person. As O24 and O25 with the whole history and no lock, then updates the maturity amount. Runs O6 when a date is before the last live posting. All stored or nothing.

### O48 Fixed or recurring deposit: maturity
Started for all active deposits by a scheduled job, which may also carry out the instruction given for maturity, and within closing (O49).
1. Loads one deposit with its whole history and no lock. When maturity has come, sets it matured.
2. Works out interest to maturity, one signed amount per period.
3. For every period, takes its posting day, or the maturity day if the posting day is later. The posting day is not compared with the business date. Several periods can take the same day.
4. For each, looks for a live posting on that day (I1). None: adds a credit interest posting. Another signed amount: marks the found one reversed and adds a credit interest posting. Same: leaves it.
5. Adds withholding tax for the whole interest when it applies. Recomputes balances and totals, saves, writes ledger entries.

A failure of one deposit is logged and the job goes on with the next. The deposits of one run are stored together, or dropped together when the unit was marked to be dropped.

### O49 Fixed or recurring deposit: close, or close early
Started by a person, or for closure at maturity by O48's job.
- At or after maturity: runs O48 steps 2 to 5 first.
- Early: works out the total interest under the early-closure terms, and adds one credit interest posting on the closing day for the total less the interest already posted. The difference may have either sign. None is added when it is zero. It does not look for a posting already on that day.
- Then withdraws the balance, transfers it to savings, or opens a new deposit with it, and sets the deposit closed or closed early. Saves, writes ledger entries.
- All stored or nothing.

### O50 Start-up, pause, resume and rescheduling of jobs
Started by the server starting, or by a person.
- Start-up and rescheduling register each active job of this node and set its currently-running mark to "no".
- Pause sets the scheduler suspended. Resume clears it. On resume, missed runs are started: all of them where the server is set to do so, else the jobs marked misfired. That server setting is off by default.
- A person can change a job's schedule, active mark and settings.
- Each record is stored as it is changed.

### O51 Change of system settings
Started by a person. Stores the new value of a setting (H7). It changes no account or posting. Later operations read the new value.

### O52 Change of a product
Started by a person creating or changing a savings product. Stores the product and its ledger mapping, H6 included. It changes no existing account or posting.

### O53 Change of the business date
Started by a person, or by a scheduled job that moves it one day. Stores the new date. It changes no account or posting.

### O54 Batch of requests
Started by a program sending several requests together. Runs each as its own operation. When asked to treat them as one, all are stored or none.

### O55 Job that runs a person's own query
Started by its schedule. Runs the stored queries and adds the rows they give to the table each query's owner named. The code read sets no list of tables it may name.

### O56 Reading accounts and entries
Started by people, programs and reports. Reads accounts, entries, totals and ledger lines without locks. Changes nothing.

## Identification

### I1 The posting already made for a period, by day
Found by: live, credit or overdraft interest posting, not a reversal entry, dated the period's posting day. Can match none, one or several. Takes the first in the account's list order. The amount and manual mark are not part of the search. Used by O6, O48 and O7 where it looks by day.

### I2 The posting already made for a component, by day and component
Found by: as I1, and overdraft interest when the component is overdraft, else credit interest. Can match none, one or several. Takes the first. Without the receivable mapping the single signed amount is searched as credit interest, whatever its sign. Used by O7.

### I3 The manual dates
Found by: every live posting of either kind with the manual mark. None, one or several. Takes all, in list order. In whole-history mode reversal entries are left out. In short-history mode that check is not made. In a scheduled copy there are none.

### I4 The withholding tax entry of a posting
Found by: live tax entry dated the posting day. None, one or several. Takes the first.

### I5 The entry to undo, reverse or adjust
Found by: its number and account. None, refused, or one. For a reversal of all with the same reference: every entry with that reference number, one or several, and takes all.

### I6 The last live posting, to choose between posting and calculating
Whole-history mode: any live posting of either kind dated after the entry's date. None, one or several, and one is enough. Short-history mode: compares the date with interest posted till.

### I7 The posting on the closing day
Found by: live posting of either kind dated the closing day. None, one or several. One is enough.

### I8 The accounts of a scheduled run
Found by: status active and number above the last one read, lowest numbers first, up to the page size, of every kind of account. Then keeps those whose interest posted till is empty or no later than the day before the business date, and that have at least one entry. In short-history mode only entries from interest posted till on are read. None, one or several, and takes all.

### I9 The account of a request
Found by: its number, and its kind for fixed and recurring deposits. None, refused, or one.

### I10 The stored account of a scheduled copy
Found by: number and change count. None when the count has moved, or one. None means that the account is left out of the batch.

### I11 The stored entries of a scheduled copy
Found by: number only. One, or none for a new zero posting, which has no number. The current reversed mark and amount are not compared.

### I12 The entries just added by a batch
Found by: their random reference numbers. One each.

### I13 The job to run
Found by: the job's key. One. Taken only when it is not marked running and, for a start by the schedule, is due and the scheduler is not suspended.

### I14 A repeated request
Found by: action, kind of thing acted on, and the key sent, or a generated key when none was sent. None or one. When one is found, a processed request gives its earlier result, one still being processed is refused, and one in error is refused unless it is being tried again.

### I15 The receivable mapping of an account
Found by: product and the purpose "interest receivable". None, read as absent, or present. The join does not name the kind of product. The code shows no choice between several.

### I16 The fee of a withdrawal
Found by: the entry with the next number after the withdrawal on the same account, when it is a withdrawal fee. None or one.

### I17 The posting that receives an external id
Found by: new, manual, of either kind. None, one or several. Takes the one dated the as-on date, else the last in the list. With "post at the period's last day" on, a posting is dated the day before the as-on date, so the last in the list is taken.

### I18 The interest to pay out from deposits
Found by: live credit interest postings later than the last live withdrawal or activation (O18). None, one or several, and takes all.

## Together

### T1 Two requests on one savings account, whole-history mode
Covers any two of O1, O2, O3, O10 to O14, O16, O17, O19 to O27, O29 when a person starts it, O30 to O35, O37, O38, O40 to O43, and each with itself.
- Both can be in progress at once. Each reads the account without a lock and works on what it read.
- Each that changes the account saves it only if its change count has not moved. The first to store wins. The later one stores nothing.
- A later one that came as a request is tried again from a fresh read, up to three times in all, and then sees what the first stored (R6). After the last try it ends in error.
- Two posting requests, such as O1 with O1 or O1 with O2, are kept to this same check. Nothing else keeps them apart.

### T2 Two requests on one savings account, short-history mode
- O1, O2, O3, O10 to O13, O23, O37 with each other: the first holds the lock on the account until it ends. The later waits at its read, then reads what the first stored.
- With O16, O17, O19 to O22, O24 to O27, O30, O32, O34 to O36 and O43: these read the account without asking for that lock, so both can be in progress. The change count decides as in T1.

### T3 A request and a scheduled batch on one account
Covers O5 with any operation that saves the account.
- Both can be in progress. The batch works on a copy read earlier, possibly while earlier pages were still being stored, and does not ask for a lock when it reads.
- The request stores first: the batch finds another change count, leaves that account out with a warning, and stores the others. The account is left as the request made it until a later operation.
- The batch stores first: the request finds the change count moved, stores nothing and is tried again from a fresh read (R6). In short-history mode a request that has the lock makes the batch's update wait until it ends.
- A change that stores an entry without changing the account's change count was not found among the operations read.

### T4 Two scheduled runs
Covers O4 with itself.
- A second start while the currently-running mark is set is refused and starts nothing.
- The mark is cleared at start-up and rescheduling (O50), and a start is let through when claiming the job fails on every try (R5). In these cases two runs can be in progress. They read the same accounts, and the change count (I10) decides for each account which batch is stored. The later leaves the account out.
- A later run starting after the first ended reads what the first stored, and skips accounts whose interest posted till is the business date or later.

### T5 Batches within one scheduled run
Covers O5 with O5 in one run. They can run at once. Pages follow account numbers and each page is split without overlap, so two batches do not hold the same account.

### T6 The scheduled run and other scheduled jobs
Covers O4 and O5 with O15, O17, O18, O28, O29, O36, O39 and O48.
- The seeded schedules and their groups decide the usual order. Nothing in the jobs themselves refuses a start while another job is running.
- On the same account the change count decides, as T3. A job's own operation that loses is not tried again by the request layer. The loss is a failure in the job, and drops what the run changed. The next run of that job takes the account up if it still selects it. The interest run (O5) is stored batch by batch, so a loss there leaves out one account.
- O18 reads the postings stored when it starts. Those stored later are for its next run.

### T7 Other scheduled jobs with each other and with requests
Covers O15, O17, O18, O28, O29, O36, O39, O48 with one another and with the requests of T1. Both can be in progress on one account. The change count decides. The later stores nothing. A request is tried again, a job is not, as T6. Each job with itself is kept apart as T4.

### T8 Requests on one fixed or recurring deposit
Covers O44 to O49 with each other, themselves, O16, O17 and O20. They read without a lock in either mode. Both can be in progress, and the change count decides as T1.

### T9 The scheduled run and fixed or recurring deposits
Covers O5 with O44 to O49. The run reads active accounts of every kind, so both can be in progress on one deposit. The change count decides as T3.

### T10 Operations on two accounts
Covers O16 to O21 and O49 with anything on either account. Each account's change count is checked. A loss on either side drops both sides.

### T11 Settings, products and the business date with a posting operation
Covers O51, O52 and O53 with O1 to O49. Both can be in progress. Nothing keeps them apart.
- A request reads the settings as it goes, without locking them. It takes the business date when it arrives and keeps it.
- The scheduled run takes the business date and the loading mode once at its start, the mapping when it reads each page, and the posting day and financial year for each account. Accounts of one run can so be worked out under different settings.
- A change of settings does not make any stored posting be worked out again. The next posting pass uses the new values.

### T12 The same request sent twice
Covers any request with a second sending under the same key. The second is refused while the first is in progress, and gets the first one's result afterwards. Under another key, or without one, the two are separate requests and T1 or T2 applies.

### T13 Operations that work inside another
O6 to O9 run inside the operation that starts them, one at a time for that account or copy. Whether two are in progress at once follows from the operations that hold them.

### T14 Start-up and job control with the scheduled run
Covers O50 with O4. Pause does not stop a run in progress. Start-up, resume and rescheduling can take place while a run is in progress on another node or in the same server. The running mark is set to "no" on rescheduling. Then T4 applies.

### T15 Batches of requests
Covers O54 with others. Each request in it behaves as its own operation. When all are treated as one, locks and changes last until the end of the batch, and on a loss the batch is tried again as a whole, not each request.

### T16 A person's own query with the rest
Covers O55. Can be in progress with any other. It asks for no lock on accounts and does not use the change count. What it adds is set by its owner.

### T17 Reads
Covers O56 with the others. Can be in progress with any. They see what was stored when they read, and change nothing.

### T18 Operations on different accounts
Any two operations on different accounts can be in progress at once and share no account record. Jobs share the job record, and requests are recorded apart.

## Relied on

### R1 Change count on the account
- Source: `@Version` on `SavingsAccount` in `fineract-savings/.../savings/domain/SavingsAccount.java`, provided by the JPA library (EclipseLink). For the scheduled batch, the condition `WHERE id=? AND version=?` in `SavingsSchedularInterestPoster.java`. No library documentation is in the project.
- Configurations: the same on PostgreSQL, MySQL and MariaDB as far as the code shows.
- Promises: an account read at one count is stored only if the count has not moved, and storing raises it by one. The code applies it to the save step of every operation on a loaded account (O1 to O3, O10 to O49) and to O5 step 4.
- Does not cover: entries saved on their own without a change to the account; entries updated by number (O5 step 7), which rest on the account's check before them; O55; a store edited from outside. The scheduled batch returns before the check when it has no new entry.

### R2 Storing together or not at all
- Source: `@Transactional` on the request handlers, on `CommandSourceService.java` and on `SavingsSchedularInterestPoster.postInterest`; the job step definitions such as `PayDueSavingsChargesConfig.java`, which give the whole step one transaction manager; the comments in `ScheduledJobRunnerConfig.java`; the database engines. No Spring documentation is in the project. No engine documentation is in the project.
- Configurations: PostgreSQL, MySQL and MariaDB. Requests use one transaction manager and the scheduled batch another, set in `JdbcTransactionConfig.java`.
- Promises: the changes of one operation are stored together or dropped together. Applied to all operations that say "all stored or nothing", to one run of a scheduled job other than O4, and to one batch in O5.
- Does not cover: the scheduled interest run as a whole; the job record claim, which is stored on its own; random numbers and generated numbers used by a dropped operation; notices sent out.

### R3 Isolation between operations in progress
- Source: `spring.datasource.hikari.transactionIsolation` in `application.properties`, `TRANSACTION_REPEATABLE_READ` unless `FINERACT_HIKARI_TRANSACTION_ISOLATION` is given; `ExtendedJpaTransactionManager.java`, which refuses another level per operation; the comments in `ScheduledJobRunnerConfig.java`; `--innodb-snapshot-isolation=OFF` for MariaDB in `README.md` and `kubernetes/fineractmysql-deployment.yml`; `Isolation.READ_UNCOMMITTED` on the scheduled batch.
- Configurations: the level can be changed by the operator. The project names the same level for all three engines and has nothing that says how each carries it out. The MariaDB option is given only in the files named.
- Promises, by its name: rows read by an operation read the same again within it. The scheduled batch asks for the lowest level, for its own statements.
- Applied to: every operation's reads. The page reads of O4 are made outside the batch that later stores them.
- Does not cover: two operations that each read first and then store. For these the code uses R1 and R4.

### R4 Lock on the account and its recent entries
- Source: the pessimistic-write queries in `SavingsAccountRepository.java` and `SavingsAccountTransactionRepository.java`, reached through `SavingsAccountRepositoryWrapper.java` and `SavingsAccountAssembler.java`.
- Configurations: used only in short-history mode, which is off as seeded. In whole-history mode none is taken.
- Promises: a second operation asking for the same lock waits until the first ends. Applied to the load step of O1 to O3, O10 to O13, O23 and O37, and for recent entries in O27.
- Does not cover: operations that load plainly (T2), fixed and recurring deposits, and the reads of the scheduled run. How long a wait lasts before it is refused was not found in the project.

### R5 One run of a job at a time
- Source: `SchedulerVetoer.java`, `SchedulerTriggerListener.java`, `SchedulerJobListener.java` and `processJobDetailForExecution` in `SchedularWritePlatformServiceJpaRepositoryImpl.java`; Quartz, with concurrent runs switched off in `JobRegisterServiceImpl.java`; the node number in the server settings. No Quartz documentation is in the project.
- Configurations: Quartz keeps its schedule in memory, so its own bar on concurrent runs is for one server. The stored running mark is shared by all servers on the store. A job belongs to one node by its node number.
- Promises: a job marked running is not started again. Applied to O4 step 1 and to every scheduled job.
- Does not cover: a claim that fails on every try, where the fallback lets the job start; the mark set to "no" by start-up and rescheduling; a mark left set by a server that stopped; the time after the run ended.

### R6 Trying a request again
- Source: `SynchronousCommandProcessingService.java`, `RetryConfigurationAssembler.java`, and the retry settings for requests in `application.properties`.
- Configurations: three tries in all, starting one second apart and doubling, as shipped. The operator can change them.
- Promises: a request that lost on the change count or by contention in the store is run again whole, with a fresh read. Applied to all requests.
- Does not cover: other errors; scheduled jobs' own operations; single requests inside a batch treated as one, where the batch is tried again; a loss on the last try.

### R7 Trying a scheduled batch again
- Source: `@Retry(name = "postInterest")` in `SavingsSchedularInterestPoster.java` and the `postInterest` settings in `application.properties`.
- Configurations: three tries, one second and doubling, as shipped.
- Promises: a batch that ends with one of the listed contention errors is run again on the same copies. Applied to O5.
- Does not cover: errors gathered in the batch, which are wrapped as a job error, a kind that is not in the list; an account left out by its change count, which is not an error; a fresh read of the accounts. The list of finished copies kept by the batch is not emptied between tries.

### R8 Key against repeated requests
- Source: `CommandSourceService.java` and `SynchronousCommandProcessingService.java`, and the unique key on the request record in the database set-up files.
- Configurations: the same in all.
- Promises: one record for one action, kind of thing and key. Applied to requests (T12).
- Does not cover: requests without a key or with another key, for which a new key is made; scheduled runs.

### R9 No uniqueness in the store for a posting
- Source: the database set-up files under `fineract-provider/src/main/resources/db/changelog/tenant`. They have a unique external id and a primary key for account entries. I found no rule on account, date and kind.
- Promises: none for postings. The code finds an existing posting only by the searches I1 and I2, on the entries it loaded.
- Does not cover: two live postings on one day, which the store accepts.

### R10 Generated numbers and random reference numbers
- Source: identity columns in the database set-up files; `UUID.randomUUID` from the Java library. The library's documentation is not in the project.
- Promises: a new number for each entry, and reference numbers taken as never repeating. Applied to finding entries by number (I5, I11), to the fee search by next number (I16), and to reading back (I12).
- Does not cover: reference numbers, which the store does not hold to be unique; numbers that follow each other without a gap when other operations add entries between.

### R11 Business date and time zone
- Source: `DateUtils.getBusinessLocalDate` and the business date records; `BusinessDateFilter.java`, `JobStarter.java` and `SchedulerVetoer.java`, which take the date at the start; the tenant's time zone in the tenant's record; the job's schedule in the seed file `0002_initial_data.xml`.
- Configurations: with the business-date feature on, the date is the one stored. With it off, it is the calendar day in the tenant's zone.
- Promises: one day for the whole of one request or one job run, taken when it starts. Applied to "up to" in O6 and O7, to the filter in I8 and to refusals by date.
- Does not cover: a date moved while a request or run is in progress, which goes on with the earlier one, so two operations in progress can hold different days; a date moved back.

### R12 Settings and product mapping staying as they are
- Source: the setting records in `0002_initial_data.xml`, read through `ConfigurationDomainServiceJpa.java`. The text of "post at the period's last day" says it is recommended to be changed only once, at the start of production. For the mapping, the product's ledger choices, written by `ProductToGLAccountMappingWritePlatformServiceImpl.java`. I found no statement that it stays the same.
- Configurations: both values of each setting are supported. The mapping can be present or absent.
- Promises: no more than that recommendation. Applied to the posting day in I1 and I2, to the periods, and to the components in O7.
- Does not cover: a change after postings exist. The posting's day under the earlier value is not stored as such.

### R13 Threads of the scheduled run
- Source: the task executor and futures used in `PostInterestForSavingTasklet.java`, from Spring and the Java library. No documentation of them is in the project.
- Configurations: thread count and batch size from the job's settings.
- Promises: each part is run once, and its failure is given to the one that waits for it. Applied to O4 steps 4 and 5.
- Does not cover: parts whose result is no longer waited for after a first failure; parts in progress when the server stops.

### R14 Callers passing a loaded account
- Source: none found that states it. `SavingsAccountDomainServiceJpa.java` and `SavingsAccountPostInterestServiceImpl.java` take an account their caller loaded.
- Promises: none stated. The code takes the entries passed as all that matter for the mode passed. Applied to O6, O8, O11 and O12.
- Does not cover: an account loaded in another mode than the one passed.

### R15 Order of entries
- Source: the ordering on the list of entries in `SavingsAccount.java`, `SavingsAccountTransactionComparator`, `SavingsAccountTransactionDataComparator`, and the order in the page query in `SavingsAccountReadPlatformServiceImpl.java`.
- Configurations: a loaded account orders by date, time created and number. A scheduled copy is read by date, creation times and number, and sorted by date, day entered and number.
- Promises: a fixed order of stored entries. Applied to running balances, to "the first" in I1, I2 and I4, to manual dates and to interest posted till.
- Does not cover: entries added in memory, which stand at the end of the list for "the first found" until the account is read again.

### R16 No other writer of postings
- Source: none found that states it. A search of the project's direct store statements found the scheduled batch as the only one that writes account entries, apart from O55, whose table is chosen by its owner.
- Promises: none. Applied to every search in memory (I1 to I4) between reading and storing.
- Does not cover: O55, other programs with access to the store, and changes made by hand.

### R17 Ledger service
- Source: `JournalEntryWritePlatformService` as called in the savings services, and the direct statements in `SavingsSchedularInterestPoster.java`.
- Configurations: products with no accounting, cash or accrual accounting. Without accounting no lines are written.
- Promises: lines for the entries added and reversed, stored with them, or a refusal, such as for a day in a closed ledger period, that drops the operation. Applied to the ledger step of every request.
- Does not cover: O5, which writes its own lines, makes no check of closed periods, and writes none for reversed entries.
