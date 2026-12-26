# interest-4: findings and questions left for you

The table and questions 1 to 8 and 10 below are copied unchanged from the earlier report, `phase-a/report.md`. Question numbers are its own.

On December 25, 2026 the coordinating agent (Claude) decided to leave all of this out of the guard interest-4 for now, because of what it would cost to check. You have not confirmed that decision. Nothing below is settled. "As read" means that the code was read and not run.

One row of the table is now in the guard: the posting that comes between the job's read and its store. Its two cases, 13 and 14 in the list at the end, were reworded after an independent review to say that the job completes successfully, and were approved for you by the coordinating agent on that review (`boundary/guard-replay/final/approval-review.md`). You can change or withdraw them. Everything else here is outstanding: decided by nobody. The case numbers in the questions are those of the list of proposed cases, copied at the end. Of these, 13 and 14 are now in the guard item, not approved, and the others are not.

## What was left out and can break the rule

"Split account" means overdraft allowed and an interest receivable mapping, so that credit and charge are posted apart.

| Left out | What the code does, as read |
| --- | --- |
| Posting by hand and close of business on a split account | They work out one net amount. After the job left 7 and 5, they reverse the first and add a credit of 2, and the charge of 5 stays: the balance is -3 instead of 2. By hand alone, one net credit of 2 is left until the next job |
| The mapping added or removed between runs | After removal, the next job leaves a credit of 2 beside the old charge of 5. After adding, the next job makes 7 and 5 |
| An overdraft that is undone, on a split account | The job no longer works out an overdraft part, so the old charge of 5 stays beside the 7. The guard only had an overdraft that still exists and costs nothing |
| An account with nothing on it at both ends of the month, not split | The job drops the month and posts nothing for the 7 earned. Posting by hand posts it |
| A posting that comes between the job's read and its store | The job's change of the account is refused by the version, and the job leaves the account out and ends successfully. If the database reported another count than 0 for the row it did not change, a second full credit would be stored: 62 |
| The job's second try after a failure at the end of its unit of work | The second try works on objects the first one already changed. It finds nothing to store, and the job ends successfully with nothing posted |
| A manual posting undone | The next job pays the whole month once |
| Operations that load recent transactions alone (a setting, not delivered on) | After a manual 24 the job adds March 24-31 for 8, in all 32. A rerun after a full month adds 1 more for March 31. A posting by hand after another works out zero and replaces it. After the only posting is undone, the job posts nothing. The first two only with interest dated at period end |
| Interest dated on the day after the period (the delivered setting), and the change of that setting | All postings are dated April 1. After the change, the next job posts March again: 62. A second job on the same business day does not select the account |
| Manual posting for March 25 made in April | It also posts March 25-31 |

The guard's `amountChanged` and `other` covered dates only in part. The date of each posting is now a field of its own.

## Questions for you


Until you answer, each of these differences stays in the model. No case speaks of questions 1, 2, 4 and 6, nor of the dating part of 5. I add them after your answers.
I say what each answer covers and give no preference.

1. **Is a job run complete for an account it left out?** The job ends successfully and logs a warning when another change came first. With the delivered dating, a second job on the same business day does not select the account.
   - Yes: the rule must hold for that account at the job's end. A correction made during the job, or earlier that day, must then already be posted.
   - No: the rule does not speak of that account until a later run takes it. Then nothing says that a run left out must be made good.
2. **What should stand after the cutoff when a person posts as of an earlier day?** The rule says "each period due through that cutoff and no others". The guide `savings-interest-posting.adoc` says the period "is split at the manual date". An existing integration test's comment says that posting as of a past date "would also post the interest due up to the business date, leaving nothing to the job".
   - Nothing after the chosen day: a posting for March 25-31 by that run is forbidden.
   - Everything due by the business day: both postings are required at once.
   - Either: the rule covers the days up to the cutoff only.
3. **Does the rule hold after a posting by hand without a chosen day, after close of business, and after postings made by a correction?** It names "a manual credit or month-end savings interest run".
   - All of them: cases 1, 2 and 18 apply as written.
   - Only the job and posting by hand: the state close of business or a correction leaves is not judged until the next run. Case 18 is then dropped.
   - Only the job and posting with a chosen day: cases 1, 2, 13, 14 and 15 also need another other-writer or are dropped.
4. **Does it hold with interest dated on the day after the period?** That is the delivered setting. Its description says: "When set as false(default), interest will be posted on the first date of next period. If set as true, interest will be posted on last date of current period." The rule says "dated at period end", and interest-1 speaks of "monthly savings interest dated at period end".
   - Period end means the last day alone: an installation with the delivered setting is outside the rule.
   - Period end means the date the setting gives: both settings are covered, and the words of the rule should say so.
5. **Does it hold across a change of settings?** The dating setting's description says "Recommended to be changed only once during start of production", and its API text says to set it "before any savings interest is posted". Nothing I found says this of the mapping.
   - Covered: old postings must be recognized after the change.
   - Not covered: runs after such a change are not judged. This can be answered apart for the dating and for the mapping. Without the mapping, cases 7 and 8 are dropped.
6. **Does a net interest of zero call for a posting on an unsplit account?** Posting by hand stores a credit of zero and the job stores none. Your case "phantom component" forbids a zero posting on a split account alone.
   - A posting of zero is required, forbidden or allowed: each makes a different statement of "applicable component".
7. **Does it cover fixed and recurring deposits?** Their monthly postings go through the way used by hand. At maturity and at early closure other steps post interest.
   - Covered with maturity and early closure: these need their own events, best in a guard of their own.
   - Monthly only: the present model applies, with evidence for a deposit account.
   - Not covered: the rule should say plain savings.
8. **Does it hold where operations load recent transactions alone?** The setting's description says "Avoid retrieving all transactions in a savings account".
   - Covered: cases 18, 19 and 20 apply, and cases for undoing and for posting by hand twice should be added.
   - Not covered: installations with this setting are outside the guard, and those three cases are dropped.
10. **May these stay unchecked?** What the job sees if a change is stored while it reads its page; "relaxing days" above 0; a business date set back; reversing all transactions with one reference where the posting has none; several receivable mappings on one product; which of two postings on one date is found first after one was replaced for its overdraft part; settings served from a cache. I could neither build nor rule out a harmful history from the project alone.
    - Leave open: the rule is not checked there.
    - Settle first: each needs a test on a running server or the documentation of the libraries.

## The proposed cases the questions name


Your approval covers each. Change the words or drop a case where it does not say what the rule should mean.
For the cases marked with a star, the code as read does not end as the permitted case says, so the check would report it.

1. permitted*, posted again by hand: a split account that holds a credit of 7 and a charge of 5 for March still holds exactly those two after a person has the month posted by hand.
2. forbidden, net credit beside a charge: the same hand posting leaves a credit of 2 beside the charge of 5.
3. permitted, manual credit on a split account: a split account earning 7 on March 1–7 and owing 5 for March 27–31 is credited 7 by a manual credit through March 24, and the job then charges the 5 for March 25–31 alone.
4. forbidden, lost charge: after the same manual credit of 7 the job completes and nothing is charged for March 25–31.
5. permitted*, overdraft undone: a split account holds a credit of 7 and a charge of 5, the withdrawal that overdrew it is undone, and the next job leaves only the credit.
6. forbidden, charge without an overdraft: after the same undoing the next job completes and the charge of 5 is still live beside the credit of 7.
7. permitted*, mapping removed: a split account holds a credit of 7 and a charge of 5, the interest receivable mapping is removed from its product, and the next job leaves one net credit of 2.
8. forbidden, charge left after the mapping: after the same removal the next job leaves the net credit of 2 beside the old charge of 5.
9. permitted*, emptied account: an unsplit account whose deposit of March 1 is taken out again on March 8 has earned 7, and the job pays it once.
10. forbidden, emptied account unpaid: for the same account the job completes and March has no posting.
11. permitted, undone manual credit: a manual credit of 24 for March 1–24 is undone, and the job then pays March once for 31.
12. forbidden, days lost after undoing: after the same undoing the job pays only March 25–31, leaving 7.
13. permitted, posted during the job: the job has read the account, a person then has March posted by hand for 31, and the job stores its results; the one credit of 31 stands.
14. forbidden, posted twice during the job: in the same overlap the job adds a second credit for March, leaving 62.
15. forbidden, conflict not noticed: in the same overlap the job changes no row for the account because the hand posting came first, the database reports another number of rows, and the job adds a second credit for March, leaving 62.
16. permitted*, second try: the storing of the job's results fails at its very end and is undone, the job tries again and completes, and March is paid once for 31.
17. forbidden, nothing after a second try: the same second try completes and March has no posting.
18. permitted, close of business after the job: where operations work from recent transactions alone, the job pays March once for 31 and the interest step of close of business leaves that one credit.
19. permitted*, recent transactions only: where operations work from recent transactions alone, a manual credit pays March 1–24 for 24 and the job adds only March 25–31 for 7.
20. forbidden, a day paid twice: in the same setting and after the same 24 the job adds a credit of 8 for March 24–31, leaving 32.
21. forbidden, wrong date: where interest is dated at period end the job pays March once for 31 and dates it April 1.

The ten cases you approved keep their words. The rule is unchanged.
