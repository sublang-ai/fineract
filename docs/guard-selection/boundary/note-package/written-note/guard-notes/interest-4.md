# Guard note: interest-4

For the rule `interest-3`: after each successful run, exactly one live posting for each component of each period due, at the current amount, and no others.

This note names differences between histories that can change that outcome and are easy to miss when you read only the items.
It is no evidence about your code or the author's.
Take each difference, those in the short table included, as a history to look for in your own code. Where the guarantee it names holds there, the difference does not matter.
Sums are those of the cases: 24 for March 1-24, 31 for the whole month, a credit of 7 and a charge of 5 on accounts with an overdraft.
"The job" is the scheduled month-end run. "By hand" is a posting a person asks for.

## Differences the author's guard tells apart

### 1. Something was posted between the job's read and its store

- **What happens:** The job reads the account while March is unpaid. A person posts March by hand for 31. The job then stores the 31 it worked out from its read, and the account has 62. This can go wrong in two places: the store does not notice that the account changed, or it notices and the new posting is added all the same, because the check and the adding are separate steps.
- **Does not matter where:** Nothing can add, reverse or replace a posting between the read and the store. Or the store takes effect only if everything the job decided from is unchanged, and an account that fails this check gets none of its rows. A version number gives this only if every operation that changes a posting, or what the month earned, raises it. Or the storage itself refuses a second live posting for one account, period and component.
- **What shows it:** Hold the job after its read, post by hand, let the job go on, then read the stored postings afresh. What the job reports or holds in memory does not show it. Where the check rests on how many rows the database says it changed, run it on the database, driver, settings and batch form you use. For example, with one optional driver setting on MariaDB the count came back as "not known", which a test for zero takes for success.
- **Left open:** This guard has one order on one kind of account, without an overdraft, on a database that stands in for the real one. For the rest see 7 to 10.

### 2. An amount that comes back

- **What happens:** A month is a charge of 5, is corrected to a credit of 7, and is corrected again to a charge of 5. The first charge is still held, marked reversed. A search that finds it takes the month as already posted, and the wrong posting stays. The same happens on an account with two components when one falls to zero and later returns.
- **Does not matter where:** Every search for "what is already posted" sees live postings alone.
- **What shows it:** Several runs on one account, with the amounts going from one value to another and back, then one more unchanged run. Count the live postings after each. A test that starts each amount on a fresh account, or that stops after one correction, cannot see it.
- **In the items:** No case goes back to an earlier amount. The author's guard runs these histories in tests beside the cases, for the job alone.

### 3. How a run finds the posting it may have to replace

- **What happens:** With one net component, March can change from a charge to a credit. A search by date and kind misses the old charge, and both stay. With two components on one date, a search by date alone finds the wrong one, and a component is lost or replaced by the other. A search that is right for one kind of account is wrong for the other. A zero is a third trap: if a zero charge is stored as a credit of zero, a search for the charge never finds it and each run adds another.
- **Does not matter where:** Each posting is found by the period and the component it is for, whatever its sign or amount, and the search follows the same division into components as the posting.
- **What shows it:** The number of live postings for each period and component, and the amount of each one. The balance hides errors that cancel: a credit of 8 and a charge of 6 give the same 2 as 7 and 5.
- **Left open:** The author's guard shows this for the job alone. See 5.

### 4. How a later run learns that the month was divided

- **What happens:** A person has March 1-24 posted. A later run has to learn from what was stored that this posting ends a period. If the mark is not stored, not read back, or lost when the posting is copied or replaced, the run adds the whole month, and the account has 55.
- **Does not matter where:** The days a posting pays can always be told from the stored live posting itself.
- **What shows it:** A second run that starts from storage. Handing the first run's result to the second in memory does not show it.
- **Left open:** The author's guard checks that the job reads the mark. It does not check that a posting by hand stores it, nor a month with several cutoffs.

## Differences the author's guard leaves open

The author's guard says nothing about these, in either direction. Look at them in your own code first.

### 5. Which way the interest was posted

- **What happens:** Interest can be posted by the job, by hand up to a chosen day, by hand without one, in a close-of-day run, or as part of correcting a deposit or withdrawal of a past day. If these ways do not share one calculation, they can divide the month differently. Say the job leaves a credit of 7 and a charge of 5, and another way knows one net amount only. It looks for 2, finds one of the two, replaces that one and leaves the other.
- **Does not matter where:** Every way divides periods and components alike and finds existing postings alike.
- **What shows it:** On one account, one way after another, in each order, with a credit and a charge in the same month. Read the stored postings after each.

### 6. A live posting that no period of this run leads to

- **What happens:** A run works out its periods and looks for the posting of each. A posting for which it works out no period is never looked at and stays live. This is not the case in which the charge falls to zero, where the run may still work out a charge, of zero. It can happen where:
  - the withdrawal that overdrew the account is undone, so that the month has no overdrawn day and no charge is worked out at all;
  - overdraft or the receivable mapping is added or removed between two runs, so that one component becomes two or two become one;
  - a manual posting is undone after the rest of the month was paid, or is made after the whole month was paid;
  - the setting for the posting date changes, so that the same period now has another date.
- **Does not matter where:** A run also goes through the live postings it finds and reverses each one that no current period and component accounts for.
- **What shows it:** Post, make the change, run again, then count all live interest postings of the account, not only those on the expected dates.

### 7. An account the job leaves out

- **What happens:** In the case in which March is posted during the job, leaving the account out is harmless, because the posting by hand has already paid March. If what came between was something else, such as a hold or a deposit, the same refusal leaves March unpaid, while the job may still end as successful. An account can also be left out by the job's own selection.
- **Does not matter where:** The job takes a left-out account again from a fresh read before it ends, or does not report success for it.
- **What shows it:** Change something other than a posting between the job's read and its store, then read the account's postings after the job has reported success.

### 8. A second try, a restart, or two jobs

- **What happens:** The job works out an account in memory, its store fails as it completes, and it tries again with what it holds. Its own posting, never stored, looks as if it were already there. The try can then end as successful with nothing posted. A run started again after a stop, or a second run beside the first, meets accounts that are already done or in progress.
- **Does not matter where:** Each try begins with a fresh read of storage and carries nothing over, and two runs on one account meet the check in 1.
- **What shows it:** A failure at the very end of the store, not before it, followed by the job's own second try. Then read the stored postings.

### 9. A read made of two moments

- **What happens:** The job reads the account's version after a posting by hand and the postings from before it. The version matches at the store, and March is paid twice. The check in 1 passes although the read was out of date.
- **Does not matter where:** Version and postings are read as of one moment, or the version is read no later than the postings.
- **What shows it:** A posting that is stored while the job reads, on the real database and at the isolation the job runs with. A stand-in can be stricter than the real one.

### 10. The other order of an overlap

- **What happens:** The person's request reads the account, the job stores March, then the request saves its own posting of March. Or something changes the account between the job's check of it and the adding of its new posting.
- **Does not matter where:** The posting by hand is protected as 1 asks of the job, and the job's check and its new postings take effect together.
- **What shows it:** Hold the request, not the job, between its read and its save.

### 11. A run that loads recent history alone

- **What happens:** To save time, some operations load only what follows the last posting. A manual posting before that point no longer divides the month, or an earlier posting is not found and is made again.
- **Does not matter where:** What is loaded holds every live posting and every cutoff of each period the run works out.
- **What shows it:** The same histories as in the cases, with this way of loading switched on.

### 12. The chosen day is not today

- **What happens:** On April 10 a person has interest posted as of March 25. Two limits are at work, the chosen day and today. If the run divides the month at the first but posts up to the second, March 25-31 is posted too, which the rule does not allow through that cutoff. The cases do not say what today is. A business date that is set back raises the same question for the job.
- **Does not matter where:** The chosen day limits which periods are posted, not only where a period ends.
- **What shows it:** A posting as of a day well before today, with at least one period ending between the two.

### 13. An account that is empty at both ends of the month

- **What happens:** Money comes in on March 5 and leaves on March 20. If a period is skipped because its opening and closing balances are zero, the interest of those days is never posted.
- **Does not matter where:** A period is skipped only when it earned nothing.
- **What shows it:** Such an account, with interest worked out from its real balances and not given by the test.

### Others, in short

| Difference | How it could change the outcome |
| --- | --- |
| A setting, mapping or date changes, or is served from a cache, while a run works | One run works with two values |
| The read returns one posting twice, as when a product has several mappings that match | A component is worked out from doubled entries |
| The order of two postings on one date changes when one is replaced | A search that takes the first finds the other |
| Several postings are undone together by a reference they share, or by an empty one | A posting is lost beside the one meant |
| Fixed and recurring deposits, maturity, early closure | The last period ends on another day and may have its own way of posting |
| Interest is worked out from real balances | The author's guard gives each period its interest and checks only what is posted |

## Questions the items leave to you

Settle these with the person who owns your spec. This note takes no side.

- Is a posting of zero asked for on an account with one net component, or not allowed, or neither?
- Has a run "completed successfully" for an account that it left out?
- Which runs does the rule speak of beside a manual credit and the month-end run: close of day, or a correction that posts interest?
- Does a manual posting that is a charge divide the month as a manual credit does?

## What to read after each step

- Read from storage, after the step has ended. For each period and component, count the live postings and look at each one's date and its amount against what the period earns now. Look for any other live interest posting too.
- A stored posting may hold its date but not the days it pays. A posting for the whole month and one for its last week then have the same date. Tell them apart by amount or by what your test recorded when each was made.
