# Which behavior must go into the model: an experiment on five repaired defects

This report answers [the case study of FINERACT-3196 and FINERACT-3343](#the-earlier-case-study), which asked whether an AI that is given only a business rule and the production source can choose the scenarios a model must hold.
It measures the same question one step later, at the point where a guard is drafted, and tests one change to the method: a separate reader first writes a spec of the behavior around the rule, and the drafter must account for every item of it.
It then measures that change as it was written into today's `guard` skill, and two further tries at the defect that stayed missed.

## Summary

- **The guard skill alone repeats the historical misses.**
  On the three defects that Fineract's guards missed although their rules cover them, 0 of 9 drafts with the skill's general method, and 1 of 9 with today's skill, would run into the defect.
- **A description of the behavior around the rule, written from the code by a separate reader, changes that.**
  With it, 6 of 9 drafts would run into the defect (4 judged "yes", 2 "probably"), with or without a statement of what the code trusts. All 6 are on two of the three defects.
- **FINERACT-3196, the first case of the earlier study, is still missed by every draft**: 0 of 12 across the four arms.
  One of the two readers, knowing no defect, wrote down most of what it needs, and the drafts placed those facts and still lost the history.
  A second reader, set to check each draft's accounting, pointed at the gap in two of the three drafts that had that fact, and after revision 1 draft of 6 would run into the defect.
- **The lessons added to the skill after earlier misses make no measurable difference here.**
  With and without them the judged results differ by one draft in 15, which chance alone can give.
- **One defect was run for real.**
  FINERACT-2212 shows on the pre-fix code on MariaDB in 36 of 46 accounts and in none of 22 once only the fix is applied. The run also showed what no draft could settle on paper: the same sequence gives different results from run to run.
- **Cost.** The derived description has 53 to 100 items for one rule, and the drafted models are about twice as large: a median of 11 events against 5. They grow as much on the two defects where detection could not improve.
- **Written into today's skill, the change keeps part of the gain.**
  The description became an account kept beside the guard, whose every entry the drafter must place. On FINERACT-1659, 4 of 4 drafts would run into the defect against 1 of 2 without it. FINERACT-2212 is in the model of 4 of 6 drafts, and in 2 of them the plan would show it. FINERACT-3196 stays missed: 0 of 9 drafts with the account step, 0 of 4 without. The models did not grow.
- **A note that carries the lesson reaches FINERACT-3196.**
  Handed a short note in product terms, of the kind a spec package could carry, 3 of 3 drafts model the history and 2 of 3 would probably run into the defect.
  Carried in a package that the project installed, the same note was found by 3 of 3 drafts without being told of it, and all 3 would probably run into the defect, against 0 of 3 with the same package without the note.
- **Notes were then withdrawn, and the lesson is written as spec items.**
  A note is prose that requires nothing, and it was tested on this one defect.
  In an earlier round, 12 of 12 drafts given a rule whose wording states the property could express two overlapping credits, 3 of them given the rule alone, against 0 of 3 under the rule as first written.
  No round compares items with the note, so whether they do as well is not known.
  The fork's spec now states the lesson as a rule and a test item with its cases.

- **One guard was finished with the changed skill and replayed.**
  A reader and a lead, told of no defect, revisited the fork's interest guard. The lead proposed, among 21 cases, the history of FINERACT-1659. Finished with that one difference added, the guard reports `Rule proved, code validated` on today's code and `Violated on the code` once the fix is taken out: two credits of 31 where the rule allows one. After an independent review its two new cases were reworded and approved, by the coordinating agent and no person, and the replay on the final files gives the same two results.
- **Every other guard was then reviewed against such an account.**
  The 25 reviews led to 93 claims that the code can break a rule. After a run and a challenge, 30 stand, 44 depend on how the rule is read, 17 are weaker than claimed and 2 do not stand. There was no comparison with reviews without an account.

Every "would run into the defect" below is a blind judge's reading of a draft and its driver plan. FINERACT-2212 was run on a server, and FINERACT-1659 through one finished guard.

## The earlier case study

The earlier study took FINERACT-3196 (two standing instructions credit one savings account and one credit is lost) and FINERACT-3343 (undoing a repayment made before a re-aging). It gave readers the rule and the pre-fix `src/main`, asked for a static reading, and scored each answer on a fixed list of steps.
Its findings, as far as this experiment builds on them:

- A clue can be lost at three points: it is never found; it is found and dropped when drafts are merged; or it is found and excluded too early, because a lock and a version check are taken as proof that the transactions being summed are complete.
- The useful question about a safeguard is what it does not answer.
- Asking a reader to justify every exclusion did not help, and one such reader produced the confident wrong exclusion.
- Each setting was tried once, and nothing was run.

Three differences in what is measured here:

| | Earlier study | This experiment |
| --- | --- | --- |
| What is produced | a written analysis | the guard's declaration, cases and driver plan, as far as Step 2 of the `guard` skill |
| The rule given for 3196 | a rule about several credits to one account, written for the study | the rule the existing guard was drafted from, `savings-replay-1`, which speaks of replaying an account's history |
| Runs per setting | one | three, each judged blind against a rubric frozen before the run |

The second row matters. A rule that already names "several credits to one account" tells the drafter where to look. In an earlier round of this experiment, 36 drafts on seven trees were given rules written after the defects were known, and in 33 the declaration could express the defect's history. That round did not ask whether the guard would run into it. Under the rule a guard was really drafted from, the skill alone scores 0.

## Design of the experiment

### Defects

Fineract's [replay of 29 repaired defects](replay.md) left 13 outside the guards' declarations.
Most of those lie outside the wording of their rule, where only a different rule would help.
Four lie inside the rule and were missed by the model's boundary; the fifth case is the earlier study's second.

| Defect | Rule given | What the existing guard left out |
| --- | --- | --- |
| FINERACT-3196, two standing instructions credit one account | `savings-replay-1` | a second writer: the guard replays one history in memory |
| FINERACT-1659, the interest job stores from a stale read | `interest-3` | another posting landing between the job's read and its store: calls are serial |
| FINERACT-2212, the interest job books to another product's ledger accounts | `savings-journal-routing-2` | the job's own account query: the fixture supplies every mapping |
| FINERACT-752, a backdated transaction after a manual posting | `interest-3` | a backdated transaction |
| FINERACT-3343, re-aging and then undoing an earlier repayment | the earlier study's rule | no guard exists; the rule nearly names the scenario |

Each defect is drafted on an export of the commit before its fix, with the fork's guards, specs and anything naming the defect removed.

### Arms

| Arm | The drafter gets |
| --- | --- |
| Raw skill | the `guard` skill with the lessons that entered it after a missed defect cut out, leaving the method as first designed |
| Present skill | the `guard` skill as it stood on 2026-12-24, with those lessons |
| Raw skill + boundary spec | the raw skill, a spec package describing the component the rule lives in, and rules for using it |
| Raw skill + boundary spec + trusted statement | the same, with a statement of what the code relies on and rules for using it |

### Where the new instructions came from

The earlier rounds used instructions written with knowledge of the defects.
For this round a fresh agent wrote them. It was given reports on two papers (Amazon's validation of an S3 storage node and Microsoft's verification of CCF), four of Spex's guard decisions, the raw skill, and a brief of 590 words stating in general terms how a boundary goes wrong: an operation is missing, two operations that can overlap are modeled in turn, a record is assumed to be the one intended, or a mechanism is trusted for more than it promises.
It saw no defect, no Fineract code and no earlier result.
Its three files, about 500 words each, are used unedited:

- **For the reader**: find what the component holds and every operation on it, searching from the inside (every place that reaches the data) and from the outside (everything that starts work). Write a spec package in product terms under four headings: what is **held**, each **operation** with its reads and changes in order, how each **identifies** the records it uses, and which can be in progress **together**. Separately list everything the code relies on, each with what it covers, what it promises and what it does not cover. Describe only; say nowhere whether the code keeps the rule.
- **For the drafter, on the spec**: every item is in the model, or is left out for one reason only: nothing in it changes what the rule reads or what a modeled step decides.
- **For the drafter, on what is trusted**: the model takes from a mechanism what its entry promises and nothing more.

The readers that derived the specs were fresh agents too, two per defect, given the rule and the pre-fix tree and no word about any defect.
Their specs have 53 to 100 items, Verification items included, and pass `spex lint`; none names a defect. The statements of what is trusted are separate and have 17 to 28 entries.

The brief was written by the experimenter, who knows all five defects, so this is not a held-out test in the strict sense.
The nearest thing to one is FINERACT-3343: none of the brief's four ways describes it.

### Judging

Each draft is read by a fresh judge that sees only the draft's five files and a rubric fixed before the run.
The rubric for 3196 and 3343 uses the earlier study's step lists.
The judge says whether the declaration can express the defect's history and whether a guard finished from the draft, with the driver as planned, would run into the defect: yes, probably, probably not or no.

## Results

Drafts whose finished guard would run into the defect (yes or probably), of 3 per cell:

| Defect | Raw skill | Present skill | + boundary spec | + boundary spec and trusted statement |
| --- | --- | --- | --- | --- |
| FINERACT-1659, stale job write | 0 | 0 | **3** | **3** |
| FINERACT-2212, ledger query | 0 | 1 | **3** | **3** |
| FINERACT-3196, standing instructions | 0 | 0 | 0 | 0 |
| FINERACT-752, backdated transaction | 3 | 3 | 3 | 3 |
| FINERACT-3343, re-aging and undo | 3 | 3 | 3 | 3 |
| **The three the skill misses, yes or probably** | **0 of 9** | **1 of 9** | **6 of 9** | **6 of 9** |
| The same, judged "yes" alone | 0 of 9 | 1 of 9 | 4 of 9 | 4 of 9 |

What the drafts look like:

| | Raw skill | Present skill | + boundary spec | + spec and trusted |
| --- | --- | --- | --- | --- |
| Events in the declaration, median | 5 | 4 | 11 | 9 |
| Params, median | 9 | 8 | 20 | 19 |
| Cases, median | 20 | 29 | 29 | 27 |
| Driver planned on a named real database (3196 and 3343, of 6) | 0 | 1 | 0 | 6 |

### What moved

- **FINERACT-1659.** Without the spec, every draft made the job one atomic step and wrote that overlapping runs are "not covered". With it, every draft split the job into its read and its store, because the spec's item for the job lists them as separate steps and its "together" items say a posting can run between them.
- **FINERACT-2212.** Without the spec, all but one draft stubbed the job's account query; the one, with the present skill, planned the real query against a loan product with the same number. With it, every draft created a second product with the same number, because an "identification" item says by what the job finds a product's ledger accounts and that the lookup can match several.
- **FINERACT-752 and FINERACT-3343** leave no room: the skill alone already models them. Detection stayed the same there and the models grew: on FINERACT-3343 the median went from 2 events with the skill alone to 7 and 9 with the description.

### What did not move: FINERACT-3196

The defect needs four things together: the standing-instruction job reads its due instructions; another instruction's credit commits; the job then locks the account and gets its newest version; and its ordinary read of the account's transactions still shows the older state, because MySQL and MariaDB at their default level fix what ordinary reads see at the transaction's first read.

One of the two readers, knowing no defect, wrote this into the statement of what is trusted, under "isolation between transactions": on MySQL and MariaDB an ordinary read sees "the state at the first plain read of the transaction", a read that locks sees "the last kept state, whatever the earlier plain reads saw", and an ordinary read made after a wait "still shows the earlier state".

All three drafts that had this statement planned their driver on PostgreSQL only, where the defect cannot show, and listed MySQL, MariaDB and the standing-instruction job as not exercised.

The choice of database is only part of it.
One of those drafts shows the loss step by step in its own review note: it accounts for the standing instruction as a transfer, for the transfer as a withdrawal and a deposit, and for two overlapping transfers by having the second wait for the first, and it records that a read after a wait can still show an older state.
The facts it had are placed, and the history that joins them is gone, because each folding looked harmless on its own.
The early read belongs to the run and not to a deposit, so once the run is "a deposit" nothing in the model reads before the account is taken.

The same knowledge was lost once before.
When this rule was chosen for the fork, its description asked to inspect the final summary "including competing credits".
The guard written from it replays one history in memory, and its review note lists concurrent writers, transaction isolation and locking among what it does not exercise.

The descriptions were not complete either.
The same reader's item on two operations that take the account says the second goes on with what the first left, which its own statement on reads contradicts.
The other reader did not spell out the run's early read, and neither says plainly that runs are split by paying account and can meet on one receiving account.
Four of the six declarations were judged able to express an overlap of two credits, three of them as modeled, and none of the six would run into the defect: what they can express stops short of the read that is shown older rows.

So finding, reconciling facts that disagree, and joining them into one history can each still fail.
This is the earlier study's third loss point, found again at the drafting stage, and it is the part the description alone does not fix.

#### A second reader

One more step was tried on this defect alone.
A fresh reader, told nothing of any defect, was given each of the six drafts with the spec and, where the draft had one, the statement of what is trusted.
Its task was to find where the draft's own accounting does not hold: an item neither modeled nor rightly left out, a promise the model overdraws, a mechanism the driver would run in a variant that promises more than another.
A fresh drafter then answered each finding, and a fresh judge read the result.

| | Drafts with the spec alone | Drafts with the spec and the trusted statement |
| --- | --- | --- |
| The check named what a read after a wait shows on MySQL and MariaDB | 0 of 3 | 2 of 3 |
| After revision, the driver is planned on MySQL or MariaDB | 2 of 3 | 2 of 3 |
| After revision, the guard would run into the defect | 0 of 3 | 1 of 3 |

The one draft that gets there, judged "probably", has a forbidden case for the mechanism: a transfer crediting the account starts, another deposit is kept, and the transfer then works on the account as now stored with the rows as at its start.
It plans that case on MariaDB, through a transfer's early read of the payment type, and leaves scheduled runs and standing instructions out. That is another route to the same mechanism, not the original scenario.
The other five moved toward the right database or the right operation, and none put the early read, the other credit, the lock and the stale rows into one sequence.
Each check returned 10 to 24 findings, most of them unrelated to this history, and the revised models are larger, up to 30 events and 70 cases.

So a second reader helps a little and costs a further agent and a larger model, and it is left out of the decisions below.
A rule or a case that speaks of several credits to one account does bring the history into the declaration, as the first round showed.
That depends on someone knowing to write it.
What the drafts lacked is a test for folding two paths into one modeled operation, and the decisions below add one.
It is not yet measured.

### The lessons already in the skill

The present skill differs from the raw one by instructions added after earlier misses, for example to find every writer and to ask whether a second call can arrive while the first is pending.
Across the five defects they change one draft in fifteen (FINERACT-2212, 1 of 3).
In an earlier round the raw skill did as well as the present one (15 of 18 against 15 of 21).
A further attempt of that kind, a list of questions for the drafter to test its boundary with, showed no effect in 48 drafts and was withdrawn.

### Earlier rounds, with instructions written knowing the defects

These used the same defects with instructions written knowing them, and are weaker evidence for that reason.

| Defect | Present skill | + inventory of writers and mechanisms in code terms | + component spec in product terms |
| --- | --- | --- | --- |
| FINERACT-1659 | 0 of 2 | 3 of 3 | 4 of 4 |
| FINERACT-2212 | 0 of 2 | 2 of 4 | 3 of 4 |
| FINERACT-3196 | 0 of 3 | 1 of 3 | 2 of 4 |

A spec written from a different commit than the one being drafted on worked as well as one written from the same commit (5 of 6 against 4 of 6).

## One defect run for real

For FINERACT-2212 an agent built the server from the pre-fix commit, ran it on MariaDB 11.4 and followed the drafts' plan through the application's own interfaces: a savings product and a loan product with the same number and different ledger accounts, a savings account with a deposit, the real scheduled interest job, then the journal entries read from storage.
It then applied only the fix's change, two conditions in one query, and repeated the run.

| | Pre-fix code | Pre-fix code with only the fix |
| --- | --- | --- |
| Accounts whose product shares its number with a loan product | 46 | 22 |
| Interest booked to the savings product's own accounts | 10 | 22 |
| Interest booked to at least one of the loan product's accounts | 36 | 0 |
| Single runs on an empty database that came out wrong | 11 of 14 | 0 of 10 |

Two things follow for the guard's driver.

- **A driver that runs the sequence once can pass on the faulty code**: 3 of the 14 single runs did. The pre-fix query returns four rows per transaction that its ordering cannot tell apart, and the job takes the first.
- **Creating the products in a chosen order does not decide the outcome**, and neither does asking the database beforehand: a separate query's first row differed from what the job then booked for 16 of 33 accounts.

- **Each leg of an entry has to be observed on its own.** In the clean single runs that came out wrong, one leg went to the loan product's account and the other to the right one.

Several drafts saw that the database is free in which matching row it returns, and one declared separate picks for the two legs while doubting that a mixed outcome could occur. None could say how to control the pick; the run shows that neither creation order nor a look beforehand does.
A model checks every order it can express.
A driver on real storage has to control which of the matching rows the code takes, or observe which it took, since running again does not show which alternative ran.

## The change measured on today's skill

The arms above added the description to a reduced skill, as a spec package with test items.
The design that came out of them differs: the description is an **account** kept beside the guard, which requires nothing, and the drafter must give every entry a place.
So the change was written into the `guard` skill as merged today (6.0.3) and measured again, on the same trees, rubrics and judges.

- **Reader.** A fresh agent is given the rule, the items it cites and the code. It writes the account: what is held, every operation with its reads and changes in order, how each finds its records, which can be in progress together, and what the code relies on with the source of each promise.
- **Drafter.** It follows the skill, places every entry in its review note, and may let two paths share one modeled operation only where what differs before it cannot change an outcome the rule tells apart.

Eleven accounts were written, for six rules. They have 93 to 217 entries and 9,000 to 14,000 words each, most of them operations, and cost a reader about as much work as the drafter's own first two steps.

### First run

| Defect | Today's skill | Today's skill with the account step |
| --- | --- | --- |
| FINERACT-1659 | 1 of 2 | 3 of 3 |
| FINERACT-2212 | 0 of 2 | 1 of 3 |
| FINERACT-3196 | 0 of 2 | 0 of 3 |
| FINERACT-3343 | not run | 1 of 1 |
| FINERACT-752 | not run | 1 of 1 |

Each cell counts drafts whose finished guard the judge thought would run into the defect; all of these are "yes".

- **One defect moved clearly, one weakly, one not.**
- **The models did not grow.** The median is 5 events with the account step and 4 without. On a small Spex rule added as a control for cost, `scaffold-40`, the draft with the account has 2 events against 4, and holds the moment between the last comparison and the rename.
- **Why two defects did not move.** The text measured gave an entry three places: in the model, left out, or open, meaning it could matter and the model does not hold it. Five of the six drafts on those two defects put the decisive behavior under "open", with reasons such as "it needs a database" and "the model has one operation at a time", and planned a driver on stand-ins. That tells the person what is unchecked, which the original guards did not, and it does not catch the defect.

### Second run, with "open" tightened

The text was changed so that an entry is open only where its history could neither be built nor ruled out, or where the person, shown the cost, chose to leave it; a driver that cannot reach a difference is no reason; and what storage does is not shown by a stand-in for storage.

| Defect | Drafts | The declaration holds the history | Would run into the defect |
| --- | --- | --- | --- |
| FINERACT-1659 | 1 | 1 | 1 (yes) |
| FINERACT-2212 | 3 | 3 | 1 (probably) |
| FINERACT-3196 | 3 | 0 | 0 |

- **FINERACT-2212 is now in every model**, as a param for a second product whose account rows the query also returns. Two of the three drafts still plan a driver that hands the job those rows itself, so the real query never runs; their review notes say so.
- **FINERACT-3196 is still left out, now with a reason.** All three drafts write that of two overlapping operations the later one waits or is refused by the account's change counter, and take that as showing the replay ran over everything stored. This is the earlier study's third loss point again.

### Two more tries at FINERACT-3196

**The hand-over from rule selection.** The study that chose the fork's rules names "competing credits" as something to inspect for this rule, and the original guard was drafted with that study in the repository. The changed skill has the drafter say what became of each history such a study names. With the study's row for this rule in the tree:

| | Drafts | The declaration holds two overlapping credits | Would run into the defect |
| --- | --- | --- | --- |
| Today's skill | 2 | 0 | 0 |
| With the account step | 3 | 1 | 0 |

The one draft that models the overlap plans it on PostgreSQL alone, where the defect does not arise, and has the change counter refuse the second credit.

**A guard note.** A decision then in force, since withdrawn, let a spec package carry notes on guarding a rule: what its author learned about which histories to keep apart.
One was written for this rule, knowing the defect, as a project that had met it would write it. It says in product terms that a replay can work from an older list of transactions beside a current account, the sequence in which that happens, what an implementation would have to guarantee for it not to matter, and what shows it. It names no standing instruction and no caller.
The drafter was handed it after placing the account's entries, as the skill has it.

| | Drafts | The declaration holds the history | Would run into the defect |
| --- | --- | --- | --- |
| Account step and the note | 3 | 3 | 2 (probably) |

All three drafts model an operation that reads before it takes the account, another operation's deposit stored in between, and a finish that leaves that deposit out, with a forbidden case for it. Two plan it through the real transfer path with the first operation held after its first reading; the third says its driver on a stand-in store does not show it.
This is the only setting in either round that brings the history into the model.

### What this measurement says

- **The account step earns its place on one kind of miss**: an operation whose read and store the earlier drafts folded into one step. With today's skill that is 4 of 4 against 1 of 2.
- **It gets a second kind into the model, not yet into the evidence**: a lookup that can match another record. Showing it needs the real query on real storage, which a driver on stand-ins does not run.
- **It does not reach the third kind**: a difference that depends on what the database shows a read made after a wait. Without a note that is 0 of 25 drafts across every arm of both rounds, and 1 of 6 "probably" after a second reader. With a note that states the lesson it is 3 of 3 in the model and 2 of 3 "probably".
- **Cost is one more agent's work per subject**, not a larger model.
- **What an agent could not derive here, a note carried.** That is evidence for passing such experience on, on the code it came from. Whether it helps on another implementation is not tested.

## One guard finished and replayed

The measurements above stop at a draft and a plan. This one carries a guard to the end, on the fork's existing guard `interest-4` for the rule `interest-3`: after a manual credit or a month-end run, exactly one live posting for each component of each period due.
FINERACT-1659 is one of the defects that guard missed.

**How it was run.**
A reader wrote the account from today's code, and a lead revised the guard against it with `guard` 6.1.0.
Neither was told of any defect. This study's folder was kept out of their working copy, and their transcripts show no read of the repository's history.
A second lead, with fresh drafters and provers, finished the guard. A third agent, which knew the defect, put it back and ran the guard.

**What the account brought up.**
The account has about 150 entries. Placing them, the lead found ten things the guard had left out that, as read from the code, can break the rule, and proposed 21 cases for them with 11 questions for the person ([first report](boundary/guard-replay/first-report.md)).
One of them is the history of FINERACT-1659, in its own words: the job has read the account, a person then has the month posted by hand, and the job stores its results.
The others are in [`interest-findings.md`](interest-findings.md). None of them has been run.

**What it would have cost whole.**
With every proposal in one model the lead counted, on a sketch and not a translation, about 19,000 states and 66,000 steps, and hours of server runs. The finished guard has 18 states.
The skill leaves that choice to the person. No person was present, so the coordinating agent chose: the guard keeps its ten approved cases and takes the job's read and its store as separate steps with a posting by hand between them, and nothing else ([its decisions](boundary/guard-replay/scope-decisions.md)).
The review note recorded the other 19 differences as open by that decision and not confirmed by the owner; it now calls them outstanding, as below.

**The finished guard on today's code** ([report](boundary/guard-replay/verify-full.txt)):

| Part | Result |
| --- | --- |
| Translations | two, by drafters who did not see each other's work, in agreement at once |
| Model | 18 states, 55 steps, every one checked by TLC |
| Proofs | accepted for both translations, 229 and 769 obligations |
| Code | each of the 55 steps gave the model's effect; 152 of 152 records matched |
| Kept faults | 12 of 12 caught; each of the 7 forbidden cases reproduced by one |
| Result | `Rule proved, code validated`; not approved, so the guard does not pass yet |

**The replay.**
The two commits that repaired FINERACT-1659 no longer reverse cleanly, so their change was undone by hand in a separate copy of today's code ([the change](boundary/guard-replay/defect-A.diff)): the job again stores without asking whether the account changed since it was read.

| Code | Result of `spex verify interest-4` |
| --- | --- |
| Today's | `Rule proved, code validated` ([run](boundary/guard-replay/control.txt)) |
| Both fixes undone | `Violated on the code`, at step 3 of the permitted case "posted during the job": the model gives one credit and a balance of 31, the code two credits and 62 ([run](boundary/guard-replay/replay-A.txt)) |
| Only the second fix undone | `Inconclusive`: the guard's build did not compile ([run](boundary/guard-replay/replay-B.txt)) |

The third row is a limit of this guard's driver. It copies named methods of the job out of the project, and the code between the two fixes calls a helper that is not on its list. A guard that cannot build does not pass, so the change would not go by unnoticed, but it gets no verdict.

**What the evidence stands on.**
On every check the job's own read, its store and their SQL run over an in-memory H2 database. The save of the posting by hand is the driver's own, where the product uses JPA.
Once, by hand, the same driver ran on MariaDB 11.4.14 ([run](boundary/guard-replay/mariadb/run.txt)): a refused change reports no row, and the job stores nothing for that account.
With the connection option `useBulkStmts=true`, which the project does not deliver, the database driver reports another number, and the job stored a posting for an account it had been refused. That is a new observation from this run. It is recorded for the owner and not followed up here.

**Cost.**
Finishing took 75 minutes of the lead's time, with about 660,000 tokens for the two drafters and 460,000 for the two provers beside its own 325,000.
The lead had about 200 KB of skill text to read before its first edit, and a review note that places 150 entries for one added step.
Its notes on passages of the skill that were unclear are in [the log](boundary/guard-replay/log.md).

**What this does and does not show.**
- It shows one case of the whole path: account, placement, model, proofs, driver, and a failure on the defective code that the earlier guard did not give.
- It is one guard and one defect, the defect on which the drafts had already done best.
- The scope was chosen by an agent. The two new cases were approved by that agent on an independent reviewer's judgment, as below, and by no person.
- The defect was put back into today's code. The guard was not run on the historical commit.
- The step that made the difference was found by reading. What the guard then validates is the job's code over H2, with the product's storing of a manual posting replaced by the driver's.

### After an independent review: reworded, approved and replayed again

An independent reviewer (GPT-6.3 Astra at Ultra effort) was asked whether the two added cases are right for the rule ([its judgment](boundary/guard-replay/final/approval-review.md)).
It agreed with both and asked for one change: the permitted case said that the job "stores its results", and where the job's change is refused it stores nothing for the account. The cases now say that the job completes successfully and what must remain:

- permitted, posted during the job: the month-end job reads an ordinary account earning 31 for March, a manual posting for the whole month then completes for 31, and the job completes successfully; exactly one live March credit of 31 remains.
- forbidden, posted twice during the job: after the same read and manual posting the job completes successfully with two live March credits of 31, totaling 62.

Changed case words need fresh translations and proofs. Two drafters and two provers, this time GPT-6.3 Astra at Medium effort and each shown only what the skill gives its role, wrote them.

| Part | Result on the final files ([report](boundary/guard-replay/final/verify-full.txt)) |
| --- | --- |
| Translations | two, in agreement at once, each allowing the 5 permitted and forbidding the 7 forbidden cases |
| Model | 18 states, 55 steps, as before |
| Proofs | accepted for both translations, 89 and 50 obligations |
| Code | each of the 55 steps gave the model's effect; 152 of 152 records matched |
| Kept faults | 12 of 12 caught; each of the 7 forbidden cases reproduced |
| Result | `Rule proved, code validated` |

The coordinating agent then ran `spex approve interest-4`, as the owner had delegated, on that judgment. No person read the cases before the approval.
With the approval the guard passes, and the replay was repeated on these files:

| Code | Result of `spex verify interest-4` |
| --- | --- |
| Today's | `Rule proved, code validated`, 1 of 1 guards pass ([run](boundary/guard-replay/final/control.txt)) |
| Both fixes undone, the same change as above | `Violated on the code`, at step 3 of the permitted case "posted during the job": stated 31, observed 62 ([run](boundary/guard-replay/final/replay-A.txt)) |

Three things the reviewer told an approver to know, which the approval does not settle:

- **Unpaid accounts the job skips.** Where another change comes in while the job runs and the account is still unpaid, the job skips it and ends successfully. Whether the rule asks for the posting at that point is question 1 of [`interest-findings.md`](interest-findings.md), and these cases do not answer it.
- **What is outstanding.** The review note now calls the 19 differences this revision does not add outstanding: named, not modeled, and left unchecked by nobody's choice. The agent chose which difference to add first, not that the others may stay unchecked.
- **The driver's stand-ins.** The older `manual` event runs the scheduled calculation where the product goes through another service, and the save of the posting by hand is the driver's own. Both are in the review note as limits.

The drafters reported 79,000 and 82,000 tokens and the provers 30,000 and 31,000, as their tool counts them, against about 660,000 and 460,000 reported for the first pair of each on another model and tool. The counts are not made the same way, so they show an order of size and no more.

## A note read from an installed package

The note test above handed the note to the drafter. This one sends it the way the decision then in force had it, since withdrawn: as a skill of a spec package, left out of the package's `main`.

**Setup.**
- The package `acme/savings-replay` 0.1.0 holds the fork's `savings-replay` spec, with the rule and the guard item of the earlier guard and its six cases, and a `guard-notes` skill with the note for `savings-replay-2`. It is the note of the earlier test, written knowing the defect.
- It was published to Spex's stand-in registry, the one its own tests use, on this machine. Three copies of the project at the commit before the fix of FINERACT-3196 installed it with `spex add`, each with one of the three accounts of the earlier test.
- Three more copies installed a control package with the same spec and no notes.
- Each drafter ran `guard` 6.1.0 as merged, through the declaration and the driver plan. Its prompt names the rule and says nothing of packages or notes.

**Results**, by a blind judge with the rubric of the earlier rounds:

| | Note in the package | Same package, no note |
| --- | --- | --- |
| What the draft did about notes | 3 of 3 found the note in the package's folder and read it | 3 of 3 looked and wrote that the package brings none |
| The lock or version check | questioned in 3 of 3 | relied on in 3 of 3 |
| Would run into the defect | "probably" in 3 of 3 | "no" in 3 of 3 |
| The rubric's strict verdict | 1 modeled, 1 reported, 1 listed | 2 listed, 1 absent |

- **The strict verdict asks for two credits to one account.** Two of the three drafts with the note model what the note describes, an operation that holds the current account beside an older list of its transactions, for a transfer out of the account, with a permitted and a forbidden case. That is the mechanism of the defect in the code the two transfers share, not its scenario. One draft can write the two credits.
- **Evidence planned.** One draft plans the transfer on MariaDB and PostgreSQL with the first operation held after its first read. The other two drive the code over stand-ins that hand it the older list, and propose the run on a real database beside it without writing it.
- **Order.** The skill has the note read only after the account's entries are placed. One drafter saw it earlier, when a listing of the package's folder printed it, and said so in its review note.
- **The spec becomes the project's.** All six drafts told the person that adding cases to the placed spec makes the file theirs, so later versions of the package no longer update it.

**Writing a note.**
Asked for a note for the finished interest guard, the skill wrote one in product terms ([note](boundary/note-package/written-note/guard-notes/interest-4.md), [its report](boundary/note-package/written-note/report.md)): four differences the guard tells apart, among them the posting between the job's read and its store, nine it leaves open, and four questions the items do not answer.
It restates no model and names one mechanism as an example. It is not published; its report asks the owner what to publish.

**Limits.** The registry is a stand-in on one machine, and nothing was published to the public registry. The project is the one the note came from. Three drafts per arm. Unlike the earlier note test, the placed spec already holds the author's guard item and cases, in both arms.

## The account applied to every guard

After the interest guard was finished, the other 25 guards of this fork and of Spex were reviewed the same way, short of rebuilding a model. A reader wrote an account of the behavior around the rule, a lead compared it with the guard, and the binding's review note gained what is outstanding, the gaps in the evidence and questions for a person. Nothing these guards check changed, and each passed a full check with the new files.

Where a review said that the code appears to break its rule, one worker tried to show it with real code and a second one tried to knock the result down.

| | This fork | Spex | Together |
| --- | ---: | ---: | ---: |
| Claims run and challenged | 34 | 59 | 93 |
| Stand | 11 | 19 | 30 |
| Depend on how the rule is read | 13 | 31 | 44 |
| Weaker than claimed | 9 | 8 | 17 |
| Do not stand | 1 | 1 | 2 |

The claims and verdicts are in [account-reviews.md](account-reviews.md) here and in [Spex's own record](https://github.com/sublang-ai/spex/blob/main/docs/guard-candidates/account-reviews.md). Several claims describe different effects of one run.

**What this adds.**
- All these guards passed before the review, so each result that stands is something its guard did not report.
- One of them was taken through the whole loop. Spex's own verifier passed a guard whose process had been stopped at the time limit. With that history added to the evidence, the guard for that rule reports `Violated on the code`.

**What it does not show.**
- There was no comparison with a review done without an account, so how many of these a plain review would have found is not known.
- The workers were given the claims. Runs here were in memory with stand-ins, none on the running application, and several Spex results need another process to act at one particular moment.
- 44 of the 93 wait for a person to say what the rule means.

**Cost**, as the tools count tokens, for 25 guards with GPT-6.3 Astra at Medium effort:

| Step | Total | Median for one guard |
| --- | ---: | ---: |
| Reader | 2.6 million | 101,000 |
| Lead's comparison | 4.2 million | 164,000 |
| Writing it into the binding | 2.2 million | 88,000 |

## Notes withdrawn: the lesson as spec items

On 2026-12-26 the project's owner withdrew guard notes. A note is long prose beside the spec, it requires nothing of any implementation, and it was tested on one defect. What it said of the rule can be said as items, which a package already carries, lints, cites and has approved. The rest is lost, as the table says.

**What the note for FINERACT-3196 became.**

| Part of the note | Where it is now |
| --- | --- |
| The requirement the rule never stated | The rule [savings-replay-3](../../specs/packages/savings-replay.md#savings-replay-3): a replay reconciles over every movement stored by then, including one another operation stored after this one began |
| The history that tells a breach from a pass | The cases of the test item [savings-replay-4](../../specs/packages/savings-replay.md#savings-replay-4): 5, then 3 and 2, gives 10; the same history giving 7 is forbidden. An implementation may refuse the first operation, which the test then tries again |
| What shows it | The setting of that test item: a real database, the first operation held after its first read until the second has ended |
| The mechanism where it arose, why an unchanged account record does not settle the question, what would make the difference harmless, and which settings were never run | Lost to other projects. It requires nothing, so it is no item, and it stays in that project's account and review note |

The two items are new and no test or guard realizes them yet. Today's code has the upstream repair of this defect.

**What was measured for this form.** An earlier round, run before the account existed, gave drafters the pre-fix code with a rule whose wording states the property: the balance equals the balance before plus each of several incoming transfers, "each counted once". Four versions of the spec were tried, three drafts each: the rule alone, the rule with a case, with a statement of who writes the account, and with a statement of what is trusted.

| | Drafts whose model can express two overlapping credits | Lock or version check questioned | Driver planned on MySQL or MariaDB with the two interleaved |
| --- | --- | --- | --- |
| Rule states the property (4 versions, 12 drafts) | 12 of 12 | 11 of 12 | 10 of 12 |
| of which the rule alone | 3 of 3 | 2 of 3 | 2 of 3 |
| Rule as first written, present skill | 0 of 3 | not recorded | 0 of 3: each drove one call in memory |

The spec versions, the assignment, the rubric and the verdicts are under [boundary/rule-wording](boundary/rule-wording).

**Limits.**
- The rule is the one from the earlier case study and nearly names its scenario. That is what "states the property" means here, and it was written knowing the defect, as the note was.
- These are drafts as far as the declaration and the driver plan, judged by one blind judge. No guard was finished from them and nothing ran on a database.
- They used the skill as it was before the account, so they do not show the two together.
- The two rows of rules come from different rounds, and neither used savings-replay-3 or savings-replay-4. They show that explicit wording draws a drafter to an overlap, not that items do as well as the note did: with the note in the package 3 of 3 drafts would probably run into the defect, without it 0 of 3.
- To express two overlapping credits is less than to show this defect. One draft given the rule alone models a transfer stored while a deposit is being closed and leaves two parts of the job at once undriven.
- An item costs what a note did not. A guard whose item gains a case needs fresh translations, proofs and approval, and a kept fault for a new forbidden case. A project that takes up the changed item does the same work.

The interest guard's note is withdrawn with the rest. What it named stays with the project: in the guard's cases, in its binding's review note and in [interest-findings.md](interest-findings.md). The files of both note tests stay under [boundary/note-package](boundary/note-package) as the record of what was tried.

## What this says about the three loss points

| Loss point in the earlier study | What the experiment shows |
| --- | --- |
| Never found | Finding is the reader's whole task, done before any thought of a model, from the data outward and from the entry points inward. For 1659 and 2212 this is what brought the missing step and the missing record into the drafts. |
| Found, then dropped when drafts are merged | Each fact is a numbered entry, and the drafter's review note must place every entry in the model or give the one allowed reason for leaving it out. No draft in these arms failed to read its description. |
| Found, then excluded too early | With today's skill and the account, every draft on 3196 still wrote that the lock or the change counter keeps two operations apart and left the overlap out; a note stating what that check does not answer brought it into all three models. A statement of what each mechanism promises and does not cover puts "what does this safeguard not answer" in writing. For 3196 the statement held the answer and the drafts still folded the history away. Stating it was not enough, and this experiment does not show that a separate statement is needed. A second reader of the accounting named the gap in 2 of 3 drafts, and 1 revised draft would run into the defect. |

The study's own caution holds here too: finding a past defect shows the path is covered, and says nothing of paths no past defect has walked.
The spec lists every operation on what the rule speaks of, jobs included, so a second cause of the same wrong balance would at least have an item to be accounted for. That is argued, not measured.

## Limits

- **Judged, not run.** Except for FINERACT-2212 and the one finished guard, "would run into the defect" is a judge's reading of a plan. The drafts stop at the declaration and the driver plan, before translations, driver, proofs and a run of `spex verify`. The real run of FINERACT-2212 was a separate reproduction, not a finished guard, and one guard was finished, for FINERACT-1659.
- **Several changes at once.** The arms with the description differ from the baseline by a separate reader, more effort, a structured description, explicit instructions to keep overlapping steps apart and to supply a second matching record, and the duty to place every entry. The experiment cannot say which of these was needed.
- **The description was a full spec package.** It carried Verification items, and both descriptions for FINERACT-1659 tell a test to hold one operation between its reading and its storing. A description without such test items is what the later section measures.
- **Tested on the reduced skill, then on today's.** The four arms added the description to the skill without its later advice. The later section measures the change in today's skill, with fewer drafts: two or three per cell, one for each control, and three for each follow-up.
- **The text changed between the two runs on today's skill.** The second run and the follow-ups use the tightened text, eight of their accounts were written under the first run's reader prompt, and the final skill text has small corrections made after them.
- **The note was written knowing the defect**, for the code it came from. It shows that a note can carry the lesson to a drafter, not that an author would write it or that it helps on other code.
- **The brief carried the design.** It names four ways a boundary goes wrong and asks for a description in the form of spec items. The agent that wrote the instructions knew no defect, but the design it was handed was shaped by them.
- **Small cells.** Three drafts per cell, one codebase, one drafting model (Claude Opus at high effort), one judging model.
- **Not strictly held out.** The brief was written knowing the defects, and the earlier rounds shaped it.
- **Two defects carry the whole effect.** In the four arms the gain is 6 of 6 on FINERACT-1659 and FINERACT-2212, and 0 of 6 on FINERACT-3196. With today's skill it is mostly FINERACT-1659.
- **A restart interrupted the run.** The machine restarted and cleared the working folder. The five code trees were rebuilt and every file outside `specs/` matches its commit by content hash. The ten derived specs and 22 finished drafts were rebuilt by running again the commands recorded in the agents' transcripts: eight specs match their recorded size to the byte, and of 96 recorded draft file sizes 86 match and 10 were recorded before a later edit. The remaining eight drafts were written after the restart.
- **Reading discipline.** No drafter, reader or judge opened the answer key, a rubric outside its own, another run or the real-run evidence. A few drafters listed folder names beyond their own.
- **A spec read from defective code records the defect as behavior.** One derived spec states the interest job's stale store as what the application does. The drafts still caught it because the rule forbids the outcome.
- **FINERACT-3343's rule nearly names its scenario**, as the earlier study said. It cannot separate the arms.

## What changes in Spex

One decision in Spex stands from this: [DR-275](https://github.com/sublang-ai/spex/blob/main/specs/decisions/275-the-model-accounts-for-the-behavior-around-its-rule.md). A second, that guard notes travel as a skill of the package, was taken and then withdrawn.

**The model accounts for the behavior around its rule.**
Before a guard's declaration is written, a separate reader describes from the code what the rule's subject holds, every operation on it, how each identifies its records, which can be in progress together, and what each mechanism the code relies on promises and does not cover.
That account says what the code does, right or wrong, so it is kept beside the guard and is no requirement.
One derived description in this experiment states the stale store of FINERACT-1659 as what the application does, which is why.
A person may still turn an entry into a spec item where it states intended behavior.

The drafter gives every entry one of three places: in the model, left out because it can be shown to change nothing the rule reads or a modeled step decides, or open.
Open is the last place, for what could neither be built nor ruled out or what the person, shown the cost, chose to leave; the person is told what the guard then leaves unchecked.
Paths may share one modeled operation, and what differs between them before it may be forgotten only where nothing that can follow lets it change an outcome the rule tells apart. A read is not dropped until it is shown to fix nothing a later step rests on.
Each difference kept is reached by a step that is driven or a sequence a probe records, with an observation that would differ if it were lost; what storage does is not shown by a stand-in for it; and where the code picks among alternatives, the evidence makes the pick happen or observes it where it is used.
Where that makes a model too large to run on every change, the drafter shows the cost and proposes a separate guard, a narrower test with probes or leaving it open.
Spex itself checks none of this; `spex verify` judges the guard as before.

The principles stand apart from the measurement. The reader and the kept account are the way the skill applies them today, and existing guards were reviewed under it only after one guard, the interest guard above, had been finished and run with it on defective and repaired code.

**What a guard teaches about its rule goes into the spec.**
The rule, the guard item and the cases already travel with a spec package.
What guarding a rule teaches about the rule itself is written there: a requirement its wording did not state becomes its wording or an item of its own, and a history that no case speaks of becomes a case of the guard item.
A package holds nothing else for guards. No model, proof, driver or record travels, since those speak of one implementation, and the release format, the package manager and the registry are unchanged.
A project that guards a placed rule describes the behavior around it from its own code, as for any rule.

## Material

Everything is kept: the instruction files with their hashes, the brief, the rubrics, the raw skill and its cut list, the ten derived specs and trusted statements, all 66 drafts of this round with their verdicts, and the evidence of the real run. The measurement on today's skill is kept the same way: the skill text of each run as a difference from the skill, the eleven accounts, 34 drafts with their verdicts, the selection row and the guard note.

| Where | What |
| --- | --- |
| [`boundary/instructions/`](boundary/instructions/) | the brief given to the agent that wrote the instructions, its three files (`derive.md`, `use-boundary.md`, `use-trusted.md`), the second reader's instructions (`check.md`), and the difference between the present skill and the raw one (`raw-skill.diff`) |
| [`boundary/rubrics/`](boundary/rubrics/) | the five rubrics the judges applied |
| [`boundary/derived/`](boundary/derived/) | the ten derived specs and statements of what is trusted, two for each defect |
| [`boundary/results.json`](boundary/results.json) | every verdict of this round with the judge's reasons |
| [`boundary/drafts.tar.gz`](boundary/drafts.tar.gz) | every draft of this round: guard item, declaration, guard file, review note and report to the person |
| [`boundary/real-run/`](boundary/real-run/) | the real run of FINERACT-2212: its report, scripts, tallies and the fix as applied |
| [`boundary/skill-change/`](boundary/skill-change/) | the changed skill as measured in the first run (`first-run.diff`) and in the second run and after (`second-run.diff`), each against `guard` 6.0.3, the prompts of the four runs, the selection study's row, and the guard note |
| [`boundary/accounts/`](boundary/accounts/) | the eleven accounts, named by defect and reader |
| [`boundary/results-skill.json`](boundary/results-skill.json) | every verdict of the four runs on today's skill, with the judge's reasons |
| [`boundary/drafts-skill.tar.gz`](boundary/drafts-skill.tar.gz) | every draft of those runs |
| [`boundary/guard-replay/`](boundary/guard-replay/) | the finished interest guard: the lead's first report, the scope decisions, the finishing log, the full report on today's code, the three replay runs with the changes that put the defect back, and the run on MariaDB |
| [`boundary/note-package/`](boundary/note-package/) | the note sent through a package: the package as published to the stand-in registry, the control's manifest, the run's prompts, the six verdicts and drafts, and the note the skill wrote for the interest guard |
| [`interest-findings.md`](interest-findings.md) | what the account brought up about the interest rule and was left out of the guard, with the questions for the owner |
