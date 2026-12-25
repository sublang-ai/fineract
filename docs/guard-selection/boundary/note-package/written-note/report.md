# The guard note for interest-4

The note is written and ready for you to read: [guard-notes/interest-4.md](guard-notes/interest-4.md), with its [SKILL.md](guard-notes/SKILL.md).
I ran no Spex command and changed nothing in the project.
You were not available, so I decided the wording myself. Please answer the questions below before you publish.

**Approve first.** Two cases of interest-4 still wait for your approval, and they would be published with the spec:

- permitted, posted during the job: the job has read the account, a person then has March posted by hand for 31, and the job stores its results; the one credit of 31 stands.
- forbidden, posted twice during the job: in the same overlap the job adds a second credit for March, leaving 62.

Differences 1 and 7 of the note rest on them. If you change either case, the note has to change too.

I took it from your request that the guard is otherwise finished. The project's check record holds the model check and the proofs only, with no part for the code or the kept faults. The run of `spex verify` below will show whether the guard passes.

## What the note says

For each difference between histories, it says what happens, what an implementation would have to guarantee for it not to matter, and what observation shows it.

| | Differences |
| --- | --- |
| Our guard tells these apart | 1. a posting between the job's read and its store; 2. an amount that comes back after a correction; 3. how a run finds the posting it may replace; 4. how a later run learns that the month was divided |
| Our guard leaves these open | 5. the other ways interest is posted; 6. a live posting no period leads to; 7. an account the job leaves out; 8. a second try, a restart or two jobs; 9. a read made of two moments; 10. the other order of the overlap; 11. a run that loads recent history alone; 12. a chosen day that is not today; 13. an account empty at both ends of the month; six more in a short table |

It then lists four questions about the rule that the items do not answer, and says what to read after each step.

Differences 2, 6 and 7 are the ones I think a reader would most likely miss:

- No case goes back to an earlier amount. Only our tests do.
- An overdraft that is undone differs from a charge that falls to zero, which the cases do cover.
- Leaving an account out is harmless in our case only because the posting by hand had already paid March.

## What it leaves out, and why

- The model, translations, proofs, driver, kept faults and check record. A note is advice about where to look, and another project has to describe its own code.
- What Fineract's code does at the points left open. Our guard has not checked them, and the note says only that they are open.
- Names of our classes, tables and settings. MariaDB's optional driver setting is the one example named.
- What our review found cannot change the outcome, such as tax, journals and charge records.
- That the decision to leave these points open was made for cost, and that nobody has confirmed it. That is between us: see question 1.

## Questions for you

1. **Are the limits right?** The review note says that the coordinating agent chose what to leave open, and that you had not confirmed it. The note publishes that list as this guard's limits. Do you confirm it, or should some of it be guarded before the release?
2. **Do you want to publish the list of open points?** It helps others most, and it also tells every reader what this guard does not check. The alternative is to publish 1 to 4 alone, which would leave readers with a wrong idea of what the guard covers.
3. **Should the spec answer these before it is published?** The note passes them on as open questions. An answer in the items would serve readers better, but it changes approved text, so the guard would need new translations, proofs and your approval.
   - On an account with one net component, is a posting of zero asked for, not allowed, or neither? `interest-2` can be read either way.
   - Has a job run completed successfully for an account that it left out?
   - Does the rule cover close of day and corrections that post interest, or only a manual credit and the month-end run?
   - Does a manual posting that is a charge divide the month? `interest-1` speaks of a manual credit.
4. **May the note mention MariaDB?** The result comes from one run by hand on December 25, 2026, with an optional driver setting (`useBulkStmts`) that Fineract does not deliver. `spex verify` does not repeat it.
5. **Should the note name Fineract?** It says "the author's guard" throughout.
6. **Is Apache-2.0 right for the notes?** I put it in `SKILL.md` because the project uses it, and added no copyright line.
7. **Where should the notes be kept?** I suggest `docs/guard-notes/`, outside the folders agents load skills from. The commands below use it.

## Put the notes into the release

Run these from the project's root. `<org>/<pkg>` is the name you publish under, which the project does not say yet. `spex` stands for the build you use; `guards/README.md` pins `npx @sublang/spex@8.0.0-beta.2`.

1. Read the two cases in `specs/packages/interest.md`. If you agree with them, approve and check the guard:

   ```sh
   spex approve interest-4
   SPEX_REPORT=all spex verify interest-4
   ```

   Look for `Passes`, then commit the guard with its records.

2. Keep the notes with the project and copy them into the release:

   ```sh
   mkdir -p docs
   cp -R <work>/runs/note-interest/guard-notes docs/guard-notes
   spex export <org>/<pkg> --skill docs/guard-notes
   ```

   This exports the notes only. The release also needs `specs/packages/interest.md`. My instructions do not give the option for a spec, so look it up in `spex export --help`.

3. In the release's `meta.yaml`:

   - Remove `skills/guard-notes` from `main`. The notes are then installed with the package and placed in no agent's skill folder. Later exports keep this.
   - Check `description`, and the same text in the release's `README.md`. The first export can take it from the notes' skill. I suggest: "Monthly savings interest: exactly one live posting for each component of each period due, after a manual credit or a month-end run."

4. Check the release. This publishes nothing:

   ```sh
   spex publish <org>/<pkg> --dry-run
   ```

   Check that it holds the spec, `skills/guard-notes/SKILL.md` and `skills/guard-notes/interest-4.md`.

Publish the spec and the notes in the same version. A project reads a note only if the installed package has the version its spec was placed from.
