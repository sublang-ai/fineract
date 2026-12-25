# Running log, phase B of interest-4

Times are PST, December 25 2026. Lead: a Claude subagent with its own subagents for Drafters and Provers.

## Before Step 1

- Read SKILL.md and nine reference files, the report, the scope decisions, the account, the review note, both versions of the declaration, the binding and the code it touches. My context was compacted once during this reading, so SKILL.md, evidence.md and formats.md were read twice.
- `spex guard tools`: Java 25.0.5.1, TLC 2.19 present, **proof system none**. `<home-cache>/fineract-guards/tlapm-stretch.sh` names a build folder that no longer exists (`build.5rI18Y`). Another build of the same version 342a744 is on the machine. I wrote my own wrapper over it in `phase-b/tlapm-stretch.sh`, and `phase-b/env.sh`. Nothing was installed and the stale file was left alone. Then: `Proof system: 342a744, from SPEX_TLAPM`.
- `spex guard read` (kept in `reads/before.json`): ten guards, no problems; interest-4 `changed` (item interest-4), the other nine approved. Every check record is unreadable (`format must be 2`), so any verify redoes the model check, proofs and faults.
- Copies of the earlier lead's uncommitted files are in `prior/`, of the approved ones in `head/`.

Trouble with the text:

- prerequisites.md, "Where no person answers, install nothing": no word on a stale `SPEX_TLAPM` where a working copy of the same version is on the machine and no person is there. I took "use what is there" as allowed.
- Reading order: about 200 KB of text is to be read before the first edit, and much of it (module, probes, faults, proofs) is used hours later.

## Step 1, the items (done by 14:01)

- `specs/packages/interest.md`: the ten approved cases word for word, and cases 13 and 14 of the report in its words. The other 19 proposed cases are out. Rule and cited items unchanged. (The scope file says 18 are left out; 21 proposed less 2 is 19.)
- `spex lint`: `0 errors, 2 warnings`, both in other packages.
- `spex guard read`: only interest-4 differs from the first reading.

Trouble: account.md, "Until the person answers, it stays in the model" and "never leave it open by your own choice", has no place for a scope set by someone who is not the person. I followed the scope file and record every entry as open and not confirmed by the owner.

## Step 2, the declaration and the guard file (done by 14:02)

- Kept the four approved events and added `jobRead`, `postByHand` and `jobStore` on the ordinary account, on April 1, after which the March events no longer come. Effect fields and ranges unchanged: they already hold 62.
- `code` grew from 2 files to 9: the job's store, its read (service and mapper) and the way a posting by hand works out and adds its postings. `SavingsAccount.java` alone is 184 KB, for six short methods the rule depends on.

Trouble: SKILL.md Step 3, never "narrow `code` to fit": a rule that needs six methods of a file of 3,670 lines makes every Drafter read all of it. There is no way to declare a part of a file.

## Step 3, the drafts (14:02 to 14:05)

- Old translations a, b, c and their proofs moved to `old-drafts/`.
- `spex guard bundle interest-4 phase-b/bundle`: nine code files, `Facts: 510e5a55be30466195b14134ee5c4cacf437a5ea6a4a3551cbcd5bea8985c29d`.
- Two fresh Drafters started together (Opus, high effort), prompts `prompts/drafter-a.md` and `prompts/drafter-b.md`, answers `replies/drafter-a.md` and `replies/drafter-b.md`. About 2 minutes 20 each, 335k and 324k tokens. Files saved by script from the answers, unchanged but for the license header.

Trouble: SKILL.md Step 3, "Where the last one is not known, count the inputs as unchanged": the digest of the drafts of the approved version is not known, though the items and events plainly changed. Read literally, this set would already be the one permitted redraft. I count it as a first draft from changed inputs, because the change can be seen.

## Step 4, the comparison (14:05)

- `spex verify interest-4` (`runs/verify-1.txt`): `each of 2 translations allows the 5 permitted cases and forbids the 7 forbidden cases`, `2 translations, in agreement at every step TLC reached`, `18 states, 55 steps; the rule applied at 49 steps`. Nothing to settle, no redraft used.
- Still inconclusive at that point because the module had no function for `jobRead`, as expected.

## Step 5, the driver, the kept faults and the note (14:05 to 14:20, the note 15:01 to 15:05)

- `Overlap.java.in` (new), `libraries.sha256` (new), `Fixture.java.in`, `Build.java`, `binding.mjs`: the job's own read, store and SQL and the by-hand calculation run over H2 in memory. The tables, the save of the posting by hand and the job's call into the calculation are stand-ins.
- Four kept faults added: `unversioned-store`, `unnoticed-conflict`, `mark-not-read`, `blind-by-hand`. The eight older ones are unchanged.
- `spex verify interest-4` (`runs/verify-2.txt`, about 6 minutes): `55 steps tested … each gave the model's effect`, `152 records in 69 sequences: 152 matched`, all 12 faults caught, all 7 forbidden cases reproduced. Only the proofs and the approval were missing.
- `sinks` added afterwards: the text of the job's insert.
- `review.md` written again for the narrowed scope. `to-owner.md` holds the table and questions 1 to 8 and 10 word for word.

Run on MariaDB 11.4.14 in Docker, Connector/J 3.5.2 (`mariadb/Counts.java`, `mariadb/run.sh`, `mariadb/run.txt`):

- With the connection properties the project delivers, a refused change reports 0, and a batch of four reports `[0, 1, 0, 1]`. The job stored nothing for the refused accounts. Five histories of the driver gave the model's effects.
- With `useBulkStmts=true`, which the project does not deliver, the driver reports `[-2, -2, -2, -2]` and the job stored a posting for the refused accounts.
- My first run of the harness was wrong and is not kept: accounts 2 to 4 had no transactions, so the job did not select them, and my count took the opening deposit for a posting. `run.txt` is from the corrected harness.
- The container and the image were removed after the run. Docker Desktop did not quit when first told to at 14:20 and stood idle until 15:02, partly while the Provers ran. That is a slip against "one heavy job at a time".
- The driver version the project names, 3.5.10, was not on the machine. I did not download it.

Trouble with the text:

- SKILL.md Step 5.6, "Name in `sinks` the texts …": the search covers only files already under `files`. Here each of them is under `code`, a probe or a test of this guard, so the sink cannot find a new writer elsewhere. The text reads as if it could. A writer through JPA has no text to name.
- SKILL.md Step 5.7, "Prefer one causal defect. Try removing each independent change in turn", and "take it as a finding against the model": a SQL condition and its bound value are two edits of one defect. The text gives no such example and at first reads as if it asked for a new event.
- SKILL.md Step 5, "on each supported configuration that behaves differently": it does not say how to record evidence run by hand that `spex verify` cannot repeat. I put it in the note under a heading of its own with the date and versions.
- SKILL.md Step 5 comes as one long passage with nine numbered parts, the first check last. The note (part 8) is best written after the first check, not before.

## Step 6, the proofs (14:18 to 15:01)

- `spex guard bundle --provers interest-4 phase-b/provers`: first in name order `a`.
- Two fresh Provers started together (Opus, high effort), prompts `prompts/prover-a.md` and `prompts/prover-b.md`, answers `replies/prover-a.md` and `replies/prover-b.md`. a: 3 min 44, 199k tokens, 229 obligations. b: 40 min 35, 262k tokens, 769 obligations. Saved by script from the answers, unchanged but for the license header.

Trouble: proofs.md, "Provers can work in parallel", gives no idea of cost. The second translation's proof took eleven times as long as the first, as it proves the agreement too. Nothing says to choose the simpler translation as first in name order.

## The finish (15:05 to 15:09)

- `spex verify --full interest-4` (`runs/verify-full-3.txt`, about 4 minutes): `Proofs: accepted`, `Result: Rule proved, code validated`, 12 of 12 faults caught, 7 of 7 forbidden cases reproduced, `Check record: written`. Last lines: `Does not pass — not approved`, `0 of 1 guards pass.`
- `spex lint`: `0 errors, 2 warnings`, both in other packages.
- `spex guard read` (`reads/after.json`): the other nine guards read as before. I changed no file another guard names, so their checks were not run again.
- Docker Desktop is stopped. No container or image of mine is left. Nothing was committed, pushed or approved.

Trouble: SKILL.md, "The finish", asks for the whole item, rule, cited items, each case with its steps, every `assumes` line and every open entry to be shown to the person. With no person there, all of it has to go through a report. Nothing says which part may be a pointer to a file.

## Other trouble, over the whole run

- The scope of a guard is the most costly decision, and the skill has only the person settle it. It has no form for "narrowed by someone else, for now". I wrote "open by the decision" with the name and date.
- A review note that has to give the place of about 150 entries of an account is long: 80 lines of table for a guard with one added step. The entries that matter are hard to find among those that do not.
- `manual` is an approved event that runs the scheduled calculation, though a person's request goes another way. The skill has no word on an approved event whose driver runs the wrong path when the scope forbids touching it. I kept it and said so in the note.
