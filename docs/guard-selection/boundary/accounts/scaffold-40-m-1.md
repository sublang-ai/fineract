<!-- SPDX-License-Identifier: Apache-2.0 -->
<!-- SPDX-FileCopyrightText: 2026 SubLang International <https://sublang.ai> -->

# What the code does around starter files on an update

"The update" is `spex scaffold --update`.
"Plain scaffold" is `spex scaffold` without `--update`.
"The tool" is one installed release of Spex.

## Held

### H1 Starter file (seed)

One of exactly four files at fixed places in a project's specs folder: the spec index, the sample intent record, the commit-message starter package and the licensing starter package.
The list is fixed in the tool, not read from the project.

- **What makes one distinct:** the project's top folder and which of the four places it is.
- **What stands at the place:** nothing, a regular file, a link (to a file, to a folder, to nothing, or to itself), a folder, or something else such as a pipe.
- **Bytes:** its exact content, line endings and any byte order mark included.
- **Permissions:** its own mode bits.
- **Other names:** another path can be the same file through a hard link.

The code keeps no mark in or beside the file saying whether a person changed it.
It derives that each time from the bytes, as one of:

| Standing | Meaning in the code |
| --- | --- |
| missing | no file is found at the place, a link that leads to nothing included |
| recognized | the normalized digest (H9) is in the recognized list for this run (H3) |
| customized | any other content |

Content that can stand there and how the code reads it:

- The current template of the language in use: recognized, and equal to the template.
- An earlier released version of the same starter file, in English or in a language recognized for this run: recognized.
- Either of these with every line ending changed to CRLF or CR: the same standing, since line endings are normalized first.
- A version released in a language that is neither English nor recognized for this run: customized.
- A version of a different starter file: customized, since each place has its own list.
- The licensing starter package after plain scaffold filled in its year, and its holder or license where known (O10): customized, since the year at least differs from the placeholder.
- A spec placed there by a package (O12): customized, since it opens with the placement line.
- An empty file, or one with a byte order mark added: customized.

### H2 Bundled templates

Inside the tool's own installed folder: one English template for each starter file and each spex-owned file (H4, H5), and a Chinese one for each.
Distinct by language and place.
The template used is the one for the language in use where it exists, else the English one.
Nothing a project command does writes them.

### H3 Recognized versions

Inside the tool's own installed folder: one record holding, for each place and language, an ordered list of normalized digests, one per released version and a last one for the present template.
In this snapshot the last digest of every list equals the present template of that place and language.
English lists have four to nine entries per place, Chinese ones two to nine.

The recognized list for one file in one run is the union of:

- the English list for that place, always;
- the list of the language in use, where that is not English;
- the lists of the languages also recognized on a language switch (O8).

For the four starter places no digest is in both the English and the Chinese list.
A place with no list gives an empty one.
A missing record is an error.

### H4 Spec format definition

A spex-owned file in the project's specs folder.
It carries, on a line of its own, the project's authoring language, `en` or `zh`.
Its bytes decide the language of a run and so which lists count for the starter files.
It is itself replaced by the update before the starter files are looked at (O2).

### H5 Format decision record

The second spex-owned file in the project's specs folder.
It takes part here only because the update replaces it before the starter files and can stop on it.

### H6 The project's Git standing

The last commit, the staged content and the working files, as Git reports them.
The update reads two things: whether Git reports any change under the specs folder, and the content the last commit holds for H4 and H5.
It does not read what the last commit holds for a starter file.

### H7 Per-file lock

A file beside the file it is for, with the same name and an added `.lock`.
It holds the machine's name, a process number and the time it was made.
It exists only while one Spex writer compares and replaces, or removes, that file, or where such a writer was stopped before releasing it.
For a file reached through a link it stands beside the real file.

### H8 New content waiting beside the file

A complete copy of the new bytes, in the same folder as the file, named after it with a random identifier and `.tmp`.
It exists from the start of a replacement until the rename, a refusal or a failure.
A process killed between leaves it.

### H9 What one update holds in memory

- The project's top folder.
- The language in use, and the languages also recognized, both settled before anything is written.
- Whether the tree looks like an older generation of specs.
- The agent files chosen (H10).
- For the starter file in hand: the bytes read, their fingerprint (SHA-256 of the exact bytes, or none where nothing stood), their normalized digest (SHA-256 after CRLF and CR become LF; of the exact bytes where they hold a NUL), the template's bytes, and how many times it has been tried.

None of it is stored, so a later run starts with none of it.

### H10 Agent instruction files

Three files at the project's top folder, for Claude Code, for Codex, Kimi Code and OpenCode, and for Gemini CLI.
Each may hold one section Spex manages among the reader's own text.
Each may be a link to another file, a starter file included.

### H11 Folders on the way to a starter file

The specs folder and its folders for intents and packages.
Each may be absent, a folder, a file or a link to a folder elsewhere.

### H12 A project's package environment

- The requests: which packages the project asks for.
- The lock record: which releases were chosen, and whether each has a public spec.
- The installed releases, kept in the project's Spex folder.
- The placement record, in the same folder: for each package with a placed spec, the place, the version, the fingerprint of the bytes written, and the packages its links wait for.
- The placement line: the first line of a placed spec, naming its package and version.

A package named `<org>/git` or `<org>/licensing` with a public spec has the place of the commit-message or the licensing starter package as its spec's place.
No package's spec has the place of the spec index or the sample intent record.

### H13 What the licensing starter package is filled from

The current year, the Git user name and email in force in the project, and whether the project's license file is the bundled Apache-2.0 text.

### H14 Older-generation evidence

Seven older folder names under the specs folder, and a second record in the tool of digests for starter files that no longer ship, each at a place other than the four of H1.
They decide only which prompt the update prints.

### H15 Git line-ending rules

A file at the project's top folder.
A package command adds rules there that make Git check out every file in the packages folder of the specs with LF.

## Operations

### O1 Start an update

- **Started by:** a person, script or agent running `spex scaffold --update` anywhere inside a Git repository.
- **Given:** optionally a language and a list of agents. A folder argument is refused.

Steps, in order:

1. Check the arguments.
2. Ask Git for the repository's top folder. That is the project acted on, whatever folder the command ran in.
3. Ask Git once whether anything under the specs folder is changed, staged or untracked.
4. Read the spec format definition and settle the language: its language line; else English where its content is a recognized English version; else unknown.
5. Settle the language in use (the one asked for, else the one found, else English) and the languages also recognized (O8).
6. Read for older-generation evidence.
7. Read the agent files and settle which are wanted. At a terminal, ask the person and wait for the answer with no time limit.
8. Go on to O2, then O3 for each starter file, then O6, then O7.

Ends:

- Refused at step 1, 2, 3, 4 or 7: nothing is written, exit 1 with the reason. Step 3 refuses where Git reports anything. Step 4 refuses where the definition stands, names no language and is no recognized version, unless a language was asked for; and where it names a language the tool does not have.
- Where the definition is absent and no language was asked for: a warning, then the run goes on in English.
- Interrupted while waiting for an answer: nothing is written.
- Otherwise as O2, O3, O6 or O7 ends.

Step 3 is not repeated later in the run.

### O2 Replace the spex-owned files

- **Started by:** O1, before any starter file is read for refreshing.
- **Given:** the project, the language in use and the languages also recognized.

Steps:

1. For both files, read and judge: missing, equal to the template, recognized, or changed. A changed file is accepted only where the last commit holds its bytes; otherwise the run stops.
2. For each file in turn, find where its links lead, read and judge it again.
3. Equal: leave it.
4. Missing: make its folder, then create the file only where nothing stands.
5. Recognized, or changed and held by the last commit: replace it as in O5.
6. Where the file changed since step 2, repeat steps 2 to 5 once.
7. Print one line for the file.

Ends:

- Both done: the run goes on to the starter files.
- Stopped at step 1: nothing is written and no starter file is refreshed.
- Stopped at a later step: a file already replaced stays replaced, and no starter file is refreshed.

Where one of the two places is a link to a starter file, the starter file is the file read, judged by the spex-owned place's own list and by the last commit, and replaced.
Where a starter file shares its bytes with a spex-owned file through a hard link, the replacement puts a new file at the spex-owned name and the starter file keeps the earlier bytes.

### O3 Refresh the starter files in turn

- **Started by:** O1, once O2 has ended without stopping.
- **Given:** the project, the language in use and the languages also recognized.

The order is fixed: spec index, sample intent record, commit-message starter package, licensing starter package.
Each is brought to an end through O4 before the next is read.
There is no reading of all four before the first write.

For one file:

1. Run O4.
2. Where O4 reports that the file changed under it, run O4 again from its first step. O4 is run at most three times for one file.
3. Print one line: created, updated, unchanged, or kept as user-modified.

Ends:

- All four done: the run goes on to O6.
- An error on one file: exit 1 with the reason. Files done earlier in the run, the spex-owned ones included, stay as written. Files later in the order are not read. The agent files are not touched. The completion message, the prompts and the warning about replaced spex-owned files are not printed.
- The process is killed: as after an error, and with what O4 or O5 leaves partway.

### O4 Read one starter file and act on that reading

- **Started by:** O3.
- **Given:** one place, the language in use, the languages also recognized, and whether another try is allowed.

Steps:

1. Follow any links and read the whole file once. Take its fingerprint from those bytes.
2. Choose the template.
3. Where nothing was found:
   1. make the missing folders on the way;
   2. copy the template to the place, only where no entry stands there, a link leading to nothing counting as an entry;
   3. end as created.
4. Otherwise take the normalized digest of the bytes of step 1 and load the recognized list.
5. Not in the list: end as kept. Nothing at the place, beside it or in its folder is written, and no lock is taken.
6. In the list: read the template. Where the two normalized digests are equal, end as unchanged, with nothing written. A file that differs from the template only in line endings ends here too.
7. Otherwise follow the links at the place again to a real file and replace it as in O5, under the fingerprint of step 1.
8. End as updated.

Where step 3 finds an entry already there, or step 7 finds other bytes than the fingerprint, an absent file or an absent folder:

- The place is read once more, apart from step 1, and judged by the same list.
- Customized now: end as kept, with nothing written by this try.
- Recognized or missing now: report a change to O3 where another try is allowed, else stop with an error naming the file.

Other ends:

- The place, or a folder on the way, cannot be read, is a folder, leads to itself or is a pipe or the like: the read fails and the run stops, with nothing written for this file.
- The folders cannot be made or the template cannot be written: the run stops. Folders made stay.
- Another Spex process holds the file's lock beyond a second, or the lock is lost: the run stops and the file is as it was. This is not counted as a change, so there is no second try.
- Killed during the copy of step 3: the place may hold nothing or part of the template. The code has no step that finds or completes such a file later. It is read like any other content.
- Killed during step 7: as O5.

### O5 Replace a file under a fingerprint

The one shared step by which the update, the package commands and other programs using the library replace a file.

- **Started by:** O2, O4, O6, O11, O12, O21.
- **Given:** the real file's path, the new bytes, the fingerprint the caller read (or none, for a file expected absent), and optionally a mode.

Steps:

1. Note the file's present mode, else read-write for the owner and read for others.
2. Create a new file beside it, write all the new bytes, set that mode and have the system store it durably.
3. Take the file's lock, waiting up to a second (O14).
4. Read the file at the path again and compare its fingerprint with the one given.
5. Check that the lock is still this writer's.
6. Rename the new file over the path.
7. Release the lock.
8. Except on Windows, have the system store the folder durably.

Ends:

- Replaced: the path holds the new bytes whole. Another path that was the same file by a hard link keeps the earlier bytes.
- Fingerprint differs, or the file or its folder is gone: refused as changed. The path is untouched, and the waiting copy is removed.
- Lock not obtained or lost: refused as busy, the same way.
- Any other failure before the rename: the path is untouched and the waiting copy removed.
- A failure at step 8: the path already holds the new bytes, and the caller gets an error.
- Killed before the rename: the path is untouched. The waiting copy, and the lock from step 3 on, may remain beside it.
- Killed after the rename: the path holds the new bytes, and the lock may remain.

Between steps 4 and 6 the file is not read again.

### O6 Reconcile the agent files in an update

- **Started by:** O1, after O3 has ended without an error.
- **Given:** the project and the agent files wanted.

For each of the three files in turn: read it, find the managed section, and

- where wanted: create the file, replace the section, append it, or leave the file;
- where not wanted: remove the section, or the whole file where nothing else is in it, unless a link makes it the same file as a wanted one.

A write follows a link to the real file and goes through O5, or creates a file only where nothing stands.
A removal of the whole file removes a link itself, not what it leads to.
A file that changed since it was read is read and reconciled again once; a second change stops the run.

Where an agent file is a link to a starter file, the starter file is what is read, and gets the managed section added, replaced or removed, whatever its standing under H1.
The line printed names the agent file.
Where they share bytes by a hard link, only the agent file's name gets the new file.

Ends: done, or an error with the starter files and earlier agent files as written.

### O7 Finish an update

- **Started by:** O1, after O6.

It warns about spex-owned files that held changes, prints that the update completed, and prints the prompt for merging, or for migrating where O1 found an older generation, and after a language switch one for translating.
It reads no starter file and writes no file.
The process ends with success.

### O8 Switch the language on an update

- **Started by:** a person running the update with a language.
- **Given:** `en` or `zh`.

It is O1 to O7 with these differences:

| Language found in the project | Language asked for | Used for templates | Also recognized |
| --- | --- | --- | --- |
| named, or English by content | the same | that one | none |
| named, or English by content | another | the one asked for | the one found |
| unknown | either | the one asked for | English and Chinese |

A starter file still at a released version in a recognized language is replaced by the asked language's template.
A customized one is kept in its language.

Where the run stops after the spec format definition was replaced, the definition names the new language.
A later run then finds that language, and asking for it again counts as "the same", with none also recognized.
After a stopped switch from English to Chinese, English versions are still recognized.
After a stopped switch from Chinese to English, Chinese versions are not, unless the definition is put back first.

### O9 Create missing files with plain scaffold

- **Started by:** a person, script or agent running `spex scaffold`, with or without a folder.
- **Given:** optionally a folder, a language and a list of agents. Without a folder it acts on the Git repository's top folder, else the current folder.

Steps:

1. Settle the folder and the language. A language other than the one found is refused.
2. Refuse where an older-generation folder stands.
3. Settle the agent files, asking at a terminal.
4. Note whether the licensing starter package stands.
5. Make the missing specs folders.
6. For each bundled file, in name order: look whether an entry stands at the place, following links; where one does, print that it already exists; else make its folder and copy the template there. The copy itself has no condition that the place still be empty.
7. Where step 4 found no licensing starter package, run O10.
8. Run O11.

It does not ask Git whether the specs are clean, takes no lock on a starter file and compares no digest.

Ends: done; refused at steps 1 to 3 with nothing written; an error partway, with what was made so far left; killed partway, where the file being copied may hold part of the template.

### O10 Fill in the licensing starter package

- **Started by:** O9, where the licensing starter package was absent at its step 4.
- **Given:** whether the project's license is the bundled text.

Steps:

1. Stop here, with nothing done, where the file is absent.
2. Read the Git user name and email.
3. Read the file.
4. Replace every year placeholder, the license placeholder where the license is known, and the holder placeholder where a name is set.
5. Write the result straight over the file, following a link, with no fingerprint, no lock and no waiting copy.
6. Warn for each placeholder left.

It acts on whatever file stands at the place at step 3, whether or not step 6 of O9 made it.

Ends: filled in; an error before the write, with the file as it was; killed during the write, with whatever part was written.

### O11 Reconcile the agent files with plain scaffold

- **Started by:** O9, as its last step.

The same steps and ends as O6, including where an agent file is a link to a starter file.

### O12 Place a package's spec at a starter file's place

- **Started by:** O15, O16, O17, O18, or another program through the library (O19), once the chosen releases are installed.
- **Given:** the project, the lock record and the installed releases.

It concerns a starter file only for the packages named under H12.
It runs only where the project has a specs folder.

Steps:

1. Read the placement record, each release's spec, every file under the specs folder by name, and for each place its fingerprint and first line. A link or a folder at the place counts as something that is no file.
2. Remove recorded copies no longer placed (O13).
3. Decide each package's spec:
   - Blocked, nothing written: a file stands there that the record does not name for this package and whose first line does not name this package. So does a folder or link at the place, a folder on the way leading out of the project, or a file of the same name elsewhere under the specs folder that is not this package's copy.
   - Edited, nothing written: the file is this package's by its first line or the record, and its bytes are neither what would be written nor what the record holds.
   - In place, nothing written: the bytes are already what would be written.
   - To be written: nothing stands there, or the bytes are those the record holds for this package.
4. For each one to be written: make the folder, then replace as in O5 under the fingerprint of step 1, or as expected absent.
5. Write or remove the placement record where it changed.

A starter file in any version from H2 or H3 has no placement line, so step 3 finds it blocked unless the record names that package for the place.

Ends: done; an unreadable file at step 1, with nothing removed or written; the file changed or its lock is busy at step 4, where the command ends with an error, and earlier removals and writes stay while the record is not written.

### O13 Remove a placed spec

- **Started by:** O12, for a recorded copy whose package no longer places it.

Steps: read the file and compare it with the fingerprint in the record; where equal, remove it.
The removal takes no file lock.
A file with other bytes stays.
After the removal nothing stands at the starter file's place, and a later update finds it missing.

### O14 Take or take over a file's lock

- **Started by:** O5 and the shared removal under a fingerprint (used by O6 and O11).
- **Given:** the real file's path.

Steps:

1. Create the lock beside the file where none stands, with this machine, process and time.
2. Where one stands, decide whether its holder has ended: on this machine, the process no longer runs, or the lock is older than the machine's last start, or it carries this process's own number from before this process began; from another machine, or naming no process, it is older than ten minutes.
3. Ended: remove that lock where it is unchanged and try again.
4. Not ended: try again at short intervals up to one second in all.

Ends: held; busy, with the file unchanged; an error where something other than a file stands at the lock's place or the folder is absent.

### O15 Add a package

- **Started by:** a person or script running `spex add`.
- **Given:** a package and optionally a version or a folder.

It settles and writes the requests and the lock record, installs the releases, adds the line-ending rules of H15 where they are missing, then runs O12.
It touches a starter file only through O12 and O13.
A failure to write puts the requests and lock record back where they still hold what this command wrote; it does not undo placed specs.

### O16 Install what is locked

- **Started by:** a person or script running `spex install`.

It writes the lock record only where that is absent or out of date, installs, adds the line-ending rules where missing, then runs O12.
It touches a starter file only through O12 and O13.

### O17 Update packages

- **Started by:** a person or script running `spex update`.

It chooses the newest releases the requests allow, writes the lock record, installs, adds the line-ending rules where missing, then runs O12.
It is apart from the update of O1: it reads neither H2 nor H3.

### O18 Remove a package

- **Started by:** a person or script running `spex remove`.
- **Given:** a requested package.

It takes the package from the requests, settles the lock record, installs what remains, then runs O12, whose O13 removes that package's unchanged copy.

### O19 Another program places specs through the library

- **Started by:** a host such as the Spex app, which calls the published library's placement.

The steps and ends are those of O12.
What starts it and when is outside this project's code.

### O20 A person, editor or agent changes a starter file

- **Started by:** anyone outside the tool, at any time: saving, creating, deleting, moving, changing permissions, or putting a link or folder in its place.

It goes through no code here.
The bundled instructions and prompts tell an agent to edit specs, the starter files included, among them the prompts an update prints.
How the editor writes, in place or by replacing the file, is its own.
Whatever it leaves is what the next read finds.

### O21 Another program writes a starter file through the library

- **Started by:** a host that uses the published file operations, such as an app's spec editor.
- **Given:** a path, bytes, and for the fingerprinted form the version it read.

With a version it is O5 and takes the lock.
The library also has a form without a version, which writes beside and renames, with neither a comparison nor a lock.
Which form a host uses on a starter file is not told by this project's code.

### O22 Git changes the working files

- **Started by:** a person, agent or program running a Git command that writes the working files, such as a checkout, pull, merge, restore or stash.

It may create, replace or delete starter files and any folder on the way, and may convert line endings.
It takes none of the tool's locks.
The update itself runs no Git command that changes working files.

### O23 Run an update again

- **Started by:** a person, after a run that stopped or completed.

It is O1 from the start; nothing remembers the earlier run.
The files the stopped run wrote, and any waiting copy or lock it left under the specs folder, count as changes for O1's step 3 unless Git ignores them, so the run is refused until they are committed, removed or put back.
After that each file is read afresh: starter files already at the template are unchanged, later ones are refreshed, and customized ones are kept.
After a completed run with nothing changed since, no file is written.

### O24 Check the specs

- **Started by:** `spex lint`, by a person, script or agent.

It reads the starter files among all specs and writes nothing.

### O25 Read placements and list packages

- **Started by:** `spex list`, or a host through the library.

It makes the decisions of O12's steps 1 and 3 and writes and removes nothing.

### O26 Build a package folder from project files

- **Started by:** `spex export`, optionally naming a spec file.

It may read a starter file as the source.
It writes only in its own package folder at the project's top.

### O27 Convert an older package folder

- **Started by:** `spex migrate`, with a source and a new destination.

It writes one new folder at the destination, and refuses where anything stands there already.
It replaces no existing file.

### O28 Check or approve guards

- **Started by:** `spex verify` or `spex approve`.

They read the project, the specs included, and copy it to a temporary folder for the checks.
In the project they write only a guard's own records, outside the specs folder; where such a record's place is a link, the link is replaced, not followed.

### O29 Install another release of the tool

- **Started by:** a person or a package manager.

It replaces H2 and H3, and with them which content counts as recognized.
It touches no project file.
There is no step at installation or start-up that updates a project, and no schedule in the project's code that does.

### O30 Prepare new templates and lists

- **Started by:** a maintainer of the tool, by editing the bundled templates and the record of digests before a release.

No program in the project writes the digest record.
Tests compare it with the templates and with earlier releases.

## Identification

### I1 The project of an update

By the current folder: Git's answer for its top folder.
None outside a repository, which is refused; otherwise one.
A linked working copy or a nested repository is its own project.

### I2 The project of plain scaffold

By the folder given, which must exist; else Git's top folder; else the current folder.
Always one.

### I3 A starter file by its place

By the project's folder and one of four fixed paths.
It finds none or one.
Links in any part of the path are followed, so the file found may lie elsewhere under the project or outside it, and two places may lead to one file.
On a file system that ignores letter case, a file whose name differs only in case is found.
A file moved or renamed elsewhere is not looked for.

### I4 The file a replacement lands on

By following the links at the place once more, after the reading and before the replacement.
It finds one, or none where the file or a link's target is gone; then the place itself is used and the fingerprint comparison refuses.
Where a link now leads to another file, that file is found, and is replaced only where its bytes have the fingerprint first read.

### I5 The template

By language and place.
It finds the one in the language where present, else the English one.

### I6 The recognized list

By place and language, exact text.
It finds one list or none, a place without one counting as empty.
Lists of several languages are joined.

### I7 A recognized version

By normalized digest, anywhere in the joined list.
It answers only whether one matches, not which version or language.

### I8 The project's language

By the first line of the spec format definition that has the form of a language line.
Several can match; the first is taken.
None gives the choice described in O1.
A later line, and one naming a language the tool lacks, are not weighed against each other: an unknown first one is an error.

### I9 A file's lock and waiting copy

The lock by the real file's path with an added ending: none or one.
The waiting copy by the same path with a new random identifier: each writer finds only its own, and none looks for another's.

### I10 A package's spec at a starter file's place

By the package's short name.
Several packages of different organizations can have the same place.
The one whose copy stands there, by the first line and then by the record, is taken, else the first by organization name.
The others are blocked.

### I11 The placement record's entry

By organization and package name: none or one.
A record that cannot be understood in any entry counts as holding none.

### I12 Agent files

By three fixed names at the project's top folder, each none or one, links followed when read or written.

## Together

### T1 Steps of one run

O1 to O8 of one update, O9 to O11 of one plain scaffold, and O12 to O14 of one package command never overlap within that run.
Each run is one process doing one step at a time, and none of these steps hands over while it waits.
A package command waits for the network only before O12.

### T2 Different projects, different starter files

Any two operations on different real files can be in progress at once and share nothing but the tool's own bundled files, which they only read.
Two places linked to one real file are the same record; within one update the second is read after the first is finished.

### T3 Two updates on the same project (O1 to O8 and O23, each with a second run)

Both can be in progress at once.
Nothing covers a whole run.

- An update started after the other has written anything Git reports under the specs folder is refused at O1's step 3.
- Where both have passed that step, both read each file. At a replacement the file's lock lets one compare and rename at a time; the later waits up to a second, then finds another fingerprint and reads again. With the same release and language it then finds the template and leaves it. With another language it judges what stands by its own lists.
- At a creation, only one can create the entry. The later finds it, reads what stands at that instant, which may be part of a copy still being written, and ends as kept where that is not recognized, else tries again.
- Reading, and ending as kept or unchanged, is held apart from nothing.
- On an agent file, or a starter file reached through one, the later reads again once and then stops where it changed again.

### T4 An update and a person, editor, agent or Git changing the file (O2 to O6 with O20 or O22)

Both can be in progress at once.
Nothing keeps them apart; the other takes no lock.
Where the change to a starter file comes:

- before the read of O4: the update judges the changed file;
- after the read, where the update ends as kept or unchanged: nothing is written, and the change stands;
- after the read and before the comparison in O5: the update finds another fingerprint and judges again;
- after the comparison and before the rename in O5: the update does not read again, and the rename puts the template at the path;
- after the rename: it lands on the template;
- where the file was missing, before the template is created: the update finds the entry and judges it; during the copy: both write to one entry.

A change to the spec format definition after O1's step 4 does not alter the language of the run.
A change under the specs after O1's step 3 does not stop the run by itself.
A deletion after the read is found as a changed file, and the next try creates the template.

### T5 An update and plain scaffold (O2 to O6 with O9 to O11)

Both can be in progress at once.
Plain scaffold takes no lock for the copy and the filling in.

- Where a starter file stands, plain scaffold leaves it, and the update acts as if alone.
- Where it is missing, both may create it. The update's creation needs the place empty. Plain scaffold looks first and copies after, and its copy overwrites a file that appeared between.
- O10 reads and then writes with no comparison. An update that finishes a replacement between the two is written over by the filled-in earlier text; one that compares after O10's write finds another fingerprint.
- An update started while plain scaffold's new files are not committed is refused at O1's step 3.
- On agent files both use fingerprints and the lock, as in T3.

### T6 Two plain scaffolds on the same project (O9 to O11 with themselves)

Both can be in progress at once, with nothing between them on starter files.
Each skips what it finds and copies what it did not find at its look.
Both may fill in the licensing starter package; the later write stands.

### T7 Plain scaffold and a person, editor, agent, Git or library program (O9, O10 with O20, O21, O22)

Both can be in progress at once, with nothing between them on starter files.
The copy and the filling in write over what appeared after their own look or read.
A program writing under a version finds another fingerprint where plain scaffold wrote after its read.

### T8 An update and package commands (O2 to O6 with O12, O13, O15 to O19)

Both can be in progress at once.
An update does not take the lock package commands share for their installed releases.
On the place of the commit-message or the licensing starter package:

- Two replacements are kept apart by the file's lock and the fingerprint. The later update reads again; the later package command ends with an error that the file changed.
- Where the file is missing and both create: the update needs the place empty, and the package command compares under the lock and then renames. The update's creation takes no lock, so it can come between that comparison and that rename, and then the rename replaces what it made. Where the package's spec is there first, the update judges it customized. Where the template is there first, the package command ends with an error.
- O13 compares and removes with no lock. A file put there between the two is removed.
- An update started after a package command wrote an uncommitted file under the specs is refused at O1's step 3.

### T9 Plain scaffold and package commands (O9, O10 with O12, O13, O15 to O19)

Both can be in progress at once, with nothing between them but the package command's own comparison.
Plain scaffold skips a placed spec it sees and copies over one that appears after its look.
O10 fills in placeholders in whatever file then stands at the licensing place, where that place was empty at O9's step 4.

### T10 Package commands with each other (O12, O13, O15 to O19, each with a second run)

They can run at once, but O12 and O13 on one project are kept apart by one lock over the project's installed releases.
The later waits up to a second, then ends saying the place is busy.
Once it has the lock it checks that the lock record and installed releases still stand as it left them, else it ends with an error.

### T11 Package commands and a person, editor, agent or Git (O12, O13 with O20, O22)

Both can be in progress at once.
A change before the comparison ends the package command with an error at a write and leaves the file at a removal.
A change after the comparison is not read.

### T12 Replacements by any two Spex writers under a fingerprint (O5, O14 with themselves; O21 with a version)

They can both prepare at once.
The compare-and-rename of one real file is one at a time by its lock.
The later waits up to a second; then it finds the new fingerprint and is refused as changed, or is refused as busy.
Two that take over the same ended lock: one gets it and the other waits.
The creation of a missing file in O4 step 3 is outside this: it takes no lock, needs the place empty, and may come between another writer's comparison and rename, which then replaces it.

### T13 A library write without a version (O21) with any writer of the same file

Both can be in progress at once, and nothing keeps them apart.
The last rename stands.

### T14 People, editors, agents and Git with each other (O20 and O22, each with itself, the other or O21)

They can be in progress at once.
Nothing in this project's code keeps them apart.

### T15 Reading operations (O24 to O28) with everything, themselves included

They can be in progress with any operation on a starter file and hold nothing it waits for.
A read during a replacement finds the earlier or the new file.
A read during a creation or during O10 may find part of a file.
O26 and O27 write in other folders, so they meet no starter file writer there.

### T16 Another release being installed (O29) with a running command

Both can be in progress at once.
A command reads the templates, the digest record and the prompts when each step needs them, and again at every try, from the installed folder.
Nothing keeps that folder unchanged during a run.
O30 happens in the tool's own source project and meets no running installed command.

### T17 Two of O29 or O30

This is left to the package manager and the maintainer.
The code tells nothing.

## Relied on

### R1 Rename in one folder replaces the path whole

- **Source:** the project's own statement is in comments of `src/lib/files.ts` and in `specs/decisions/111-the-core-coordinates-as-git-does.md`. The promise itself belongs to the platform: Node's file system documentation (<https://nodejs.org/api/fs.html#fsrenamesyncoldpath-newpath>) and the POSIX `rename` definition. Those were not among the files read; what follows of them is general knowledge.
- **Configurations:** macOS and Linux: an existing file is replaced in one step. Windows: Node asks the system to replace the existing file; the call can fail while another program holds the file open. The full checks run on `ubuntu-latest`, `macos-latest` and `windows-latest` (`.github/workflows/full-checks.yml`).
- **Promises:** anyone opening the path finds the earlier or the new file; other hard-linked names keep the earlier one.
- **Applied to:** O5 step 6, so O2, O4 step 7, O6, O11, O12 step 4 and O21.
- **Does not cover:** it has no condition on what stands at the path. It says nothing of file systems that do not follow it, such as some network ones. O4 step 3, O9 step 6 and O10 step 5 write without it.

### R2 A copy or creation that needs the place empty

- **Source:** `COPYFILE_EXCL` and the `wx` flag in Node's documentation (<https://nodejs.org/api/fs.html#fscopyfilesyncsrc-dest-mode>, <https://nodejs.org/api/fs.html#file-system-flags>), not among the files read; the uses are in `src/copy-templates.ts`.
- **Configurations:** on macOS, Linux and Windows the call fails where the entry exists. The documentation says the exclusive flag might not work on network file systems.
- **Promises:** a failure rather than an overwrite where an entry stands at the instant of creation; on POSIX a link counts, wherever it leads.
- **Applied to:** O4 step 3 for starter files, O2 step 4, and creation in O6 and O11.
- **Does not cover:** Node promises no atomic copy, so the bytes arrive after the entry appears. O9 step 6 copies without the condition. O5 for a file expected absent uses a comparison and a rename instead.

### R3 The per-file lock

- **Source:** `storage-69` in `specs/packages/storage.md`; `withFileLock` and `lockEnded` in `src/lib/files.ts`; the library `@openclaw/fs-safe` 0.26.13 (`package.json`, `package-lock.json`). The library's own documentation and code are not in the project folder, so its promise was not found there.
- **Configurations:** the same calls on every platform. The library brings a native part per platform as an optional dependency; the code does not tell what the lock does without it.
- **Promises, as the project states them:** one holder at a time among writers that take it; a holder still running on this machine is never displaced; one that ended is taken over; one from another machine or without a process after ten minutes; a wait of up to one second.
- **Applied to:** steps 3 to 7 of O5, and removal of a whole agent file in O6 and O11.
- **Does not cover:** anyone who does not take it: O20, O22, O4 step 3, O9, O10, O13 and the library's write without a version (O21). Spex releases older than the lock do not take it. It covers the comparison and rename, not the earlier read.

### R4 Process numbers, machine name and clock for an ended lock

- **Source:** `lockEnded` in `src/lib/files.ts`; Node's `process.kill` with signal 0, `os.hostname` and `os.uptime`, whose documentation was not among the files read.
- **Configurations:** the answers come from the running system. Containers or machines that share a folder have their own names and process numbers.
- **Promises:** whether a process of that number runs here; this machine's name; the time since it started.
- **Applied to:** O14 step 2.
- **Does not cover:** another process that has since been given the same number, which reads as still running; two machines with one name; a clock that was changed.

### R5 The fingerprint stands for the exact bytes

- **Source:** SHA-256 through Node's crypto; `readVersioned` and `sha256` in `src/lib/files.ts`. No document of the promise was found in the project.
- **Configurations:** the same everywhere.
- **Promises:** different bytes give different fingerprints for practical purposes.
- **Applied to:** O4 steps 1 and 7, O5 step 4, O12, O13.
- **Does not cover:** permissions, links or which file it is. A file changed and changed back has the same fingerprint. The normalized digest of H9 is another value and leaves line endings out.

### R6 The normalized digest

- **Source:** `scaffold-21` in `specs/packages/scaffold.md`; `canonicalContentHash` in `src/copy-templates.ts`; Node's UTF-8 decoding.
- **Configurations:** the same everywhere.
- **Promises:** contents that differ only in LF, CRLF or CR endings are one version; content with a NUL byte is taken exactly.
- **Applied to:** O4 steps 4 and 6 and its second reading, O2, and the reading of the project's license for O10.
- **Does not cover:** differences of line endings, which it does not see. Bytes that are not valid UTF-8 are replaced by one substitute character before digesting, so such bytes are not told apart from each other.

### R7 The record of released versions

- **Source:** `scaffold-21` and `scaffold-22` in `specs/packages/scaffold.md`; `scaffold/.file-history.json`; the checks in `src/file-history.test.ts`.
- **Configurations:** one record per release of the tool, for English and Chinese.
- **Promises, as the spec states them:** every released version of each place and language in order, then the present one, with none removed.
- **Applied to:** O4 step 5 and its second reading, O2, O8, and O1 step 4 for the English definition.
- **Does not cover:** versions released after the installed tool, which an older tool reads as customized. The check against past releases is made only in a Git checkout with its release tags; without the whole history it is skipped, except on the build server where it fails. A person's file whose content equals a released version is recognized.

### R8 Git's report that the specs are clean

- **Source:** `scaffold-16` in `specs/packages/scaffold.md`; `assertCleanSpecsTree` in `src/scaffold.ts`; `git status --porcelain` (<https://git-scm.com/docs/git-status>), not among the files read.
- **Configurations:** Git's own settings apply, among them ignore rules, whether untracked files are shown, and line-ending conversion. The code sets none of them for this call.
- **Promises:** at the moment asked, a line for each tracked change, staged change and shown untracked file under the specs folder.
- **Applied to:** O1 step 3 only, and so the start of O8 and O23.
- **Does not cover:** ignored files, files marked in Git as not to be looked at, content reached through a link out of the folder, and anything after that moment.

### R9 The last commit holds a file's bytes

- **Source:** `scaffold-43` in `specs/packages/scaffold.md`; `isHeldByHead` in `src/copy-templates.ts`; `git rev-parse` and `git hash-object`.
- **Configurations:** compared both with the filters Git applies to that path and without them.
- **Promises:** that the commit has the same content for that path.
- **Applied to:** O2 only.
- **Does not cover:** the starter files, for which O3 and O4 ask Git nothing.

### R10 Following links

- **Source:** Node's `realpathSync` and ordinary reads; `writeTarget` and `settledTarget` in `src/copy-templates.ts`.
- **Configurations:** symbolic links on macOS and Linux; symbolic links and junctions on Windows.
- **Promises:** the real file at the moment asked.
- **Applied to:** O2, O4 steps 1 and 7, O6, O11.
- **Does not cover:** a link changed between the reading and the second following; there the fingerprint of the file then found is what is compared. O10 and O9's copy leave links to the ordinary write. O12 refuses links instead of following them at the place itself.

### R11 No other writer in the last step

- **Source:** none found as a promise. `specs/decisions/111-the-core-coordinates-as-git-does.md` says only processes that take the lock are protected from each other.
- **Configurations:** the same everywhere.
- **Promises:** none.
- **Applied to:** between steps 4 and 6 of O5; between comparison and removal in O13; between look and copy in O9; between read and write in O10.
- **Does not cover:** O20, O22 and the library's write without a version, which can act there.

### R12 One step at a time in a run

- **Source:** the calls in `src/scaffold.ts` and `src/copy-templates.ts` are all synchronous; Node runs a program's own code on one thread. Its documentation was not among the files read.
- **Configurations:** Node 22.15 or later (`package.json`); the full checks use 22 and 24.
- **Promises:** no other work of the same run comes between two steps.
- **Applied to:** O1 to O11, and O12 and O13 once started.
- **Does not cover:** other processes.

### R13 Durable storing

- **Source:** the system's `fsync` through Node; `publish` in `src/lib/files.ts`. No document was found in the project.
- **Configurations:** the file on every platform; the folder on macOS and Linux only, as a comment there says Windows does not support it.
- **Promises:** what was stored survives a loss of power as far as the system and disk keep their word.
- **Applied to:** O5 steps 2 and 8.
- **Does not cover:** O4 step 3, O9 step 6 and O10, which do not ask for it.

### R14 Random names for waiting copies

- **Source:** Node's `randomUUID`; `publish` in `src/lib/files.ts`.
- **Configurations:** the same everywhere.
- **Promises:** no two writers use one name for practical purposes; the creation fails if one exists.
- **Applied to:** O5 step 2.
- **Does not cover:** removal of a copy left by a killed process.

### R15 The tool's installed folder

- **Source:** `getScaffoldDir` in `src/bundled-scaffold.ts` and the `files` list in `package.json`. No promise that it stays unchanged during a run was found.
- **Configurations:** a global install, a project install or a one-off run by a package runner.
- **Promises:** none found.
- **Applied to:** O2, O3, O4, O6, O7, O9, O11.
- **Does not cover:** an installation at the same time (O29), or templates edited in place.

### R16 The language line of the spec format definition

- **Source:** `meta-27` in `scaffold/specs/meta.md` and its Chinese counterpart; `resolveActiveLanguage` in `src/scaffold.ts`.
- **Configurations:** `en` and `zh`.
- **Promises:** by the bundled definition's own rule, the line names the language the project is written in.
- **Applied to:** O1 step 4, and by it O4 and O8.
- **Does not cover:** the language each starter file is in, which the code does not look at apart from the lists.

### R17 File permissions

- **Source:** the operating system; the mode kept in `publish` in `src/lib/files.ts`.
- **Configurations:** mode bits on macOS and Linux; on Windows the new file takes the folder's inherited permissions and Node's mode is limited to the read-only mark.
- **Promises:** a rename needs leave to change the folder, not the file.
- **Applied to:** O5, O4 step 3.
- **Does not cover:** a file marked read-only in a folder that can be written, which on macOS and Linux a rename still replaces. The code makes no check of its own for it. What Windows does there the code does not tell.

### R18 The placement record and line

- **Source:** `environments-41` in `specs/packages/environments.md`; `src/lib/environment/placed-record.ts`, `src/lib/environment/marker.ts` and `planSpecs` in `src/lib/environment/exports.ts`.
- **Configurations:** the same everywhere; a fresh clone has the line and not the record.
- **Promises:** the record names what an install wrote; the line names the package a file came from.
- **Applied to:** O12, O13, O25.
- **Does not cover:** who wrote them. A record or a first line made by hand in the right form is taken as it reads. The update of O1 reads neither.

### R19 The lock over a project's installed releases

- **Source:** `withInstalledTree` in `src/lib/environment/install-record.ts`, on the library of R3.
- **Configurations:** the same on every platform.
- **Promises:** one placement at a time in one project; a wait of up to a second; an ended holder taken over at once on this machine, else after ten minutes, or thirty seconds where the lock names no holder.
- **Applied to:** O12 and O13.
- **Does not cover:** O1 to O11, O20, O21 and O22, which do not take it.
