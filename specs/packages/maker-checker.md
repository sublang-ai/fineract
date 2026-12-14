<!-- SPDX-License-Identifier: Apache-2.0 -->

# maker-checker: Independent Approval of Changes

## Intent

This package states when Fineract lets a change to a task that requires maker-checker approval take effect, so that a second, authorized person checks the change before it does.

The maker submits the change. A checker decides whether to release it. A pending change ends at the first commit or processed record. An attempted write that rolls back has no committed effect.

## External Behavior

### Release of a change

#### maker-checker-1

Where a task requires maker-checker approval, while a change to that task is neither committed nor recorded as processed, Fineract shall commit it, or record it as processed, only when one of these releases it:

- its maker submits it while holding the checker super-user permission, so that it never waits for approval;
- while it waits for approval, a user approves it, from the approval inbox or by sending the same change again while holding no permission for the task itself, and that user holds the task's checker permission or the checker super-user permission and either is not its maker, holds the checker super-user permission, or approves it while the same-maker-checker setting is enabled.

## Verification

### Checks of the release

#### maker-checker-2

When `spex verify` checks how changes to a task that requires maker-checker approval are submitted and approved, it shall find that the code keeps the rule that only a release that separates maker and checker, or one of its two exceptions, lets such a change take effect [[maker-checker-1](#maker-checker-1)] at every step it tries, reading the rule by these cases, in which Ana and Ben are two users, a maker holds permission for the task itself, and each approval says which checker permissions the approver holds and whether the same-maker-checker setting is enabled:

- permitted — a maker's change waits: Ana, without the checker super-user permission, submits a change; its write runs but is rolled back, so nothing is committed, and the change waits for approval with no checker recorded;
- permitted — a qualified colleague releases it: Ana, without the checker super-user permission, submits a change, and Ben, holding the task's checker permission but not the checker super-user permission, approves it from the approval inbox while the same-maker-checker setting is disabled; the approval succeeds, the write runs and is committed, and the change is recorded as processed with Ben as its checker;
- permitted — a checker super-user colleague releases it: Ana, without the checker super-user permission, submits a change, and Ben, holding the checker super-user permission but not the task's checker permission, approves it from the approval inbox while the same-maker-checker setting is disabled; the write runs and is committed, and the change is recorded as processed with Ben as its checker;
- permitted — a colleague sending it again is refused: Ana, without the checker super-user permission, submits a change, and Ben, holding the task's checker permission alone, sends the same change again while the same-maker-checker setting is disabled; the sending is refused before the write runs, nothing is committed, and the change still waits for approval with no checker recorded;
- permitted — the maker is refused: Ana, without the checker super-user permission, submits a change, and Ana, holding the task's checker permission but not the checker super-user permission, approves it from the approval inbox while the same-maker-checker setting is disabled; the approval is refused before the write runs, nothing is committed, and the change still waits for approval with no checker recorded;
- permitted — a colleague releases it after the maker is refused: Ana submits a change and is refused when Ana approves it as checker, as in the case before, and then Ben, holding the task's checker permission but not the checker super-user permission, approves it from the approval inbox while the same-maker-checker setting is disabled; the write runs and is committed, and the change is recorded as processed with Ben as its checker;
- permitted — the setting lets the maker release it: Ana, without the checker super-user permission, submits a change, and Ana, holding the task's checker permission but not the checker super-user permission, approves it from the approval inbox while the same-maker-checker setting is enabled; the write runs and is committed, and the change is recorded as processed with Ana as its checker;
- permitted — a checker super-user releases their own change: Ana, without the checker super-user permission, submits a change, and Ana, now holding the checker super-user permission, approves it from the approval inbox while the same-maker-checker setting is disabled; the write runs and is committed, and the change is recorded as processed with Ana as its checker;
- permitted — a super-user's change never waits: Ana, holding the checker super-user permission, submits a change; its write runs and is committed at once, and the change is recorded as processed with Ana as its checker;
- permitted — a released change is not released again: Ana, without the checker super-user permission, submits a change, Ben, holding the task's checker permission but not the checker super-user permission, approves it from the approval inbox while the same-maker-checker setting is disabled, and then Ben, holding the same permissions, approves it from the approval inbox again while the setting is disabled; that last approval is refused before the write runs again, and the change stays committed and recorded as processed with Ben as its checker;
- forbidden — the maker releases their own change: Ana, without the checker super-user permission, submits a change, and Ana, holding the task's checker permission but not the checker super-user permission, approves it from the approval inbox while the same-maker-checker setting is disabled, ending with the change's write committed;
- forbidden — the maker's own approval records it as processed: the same submission and the same approval by Ana, ending with the change recorded as processed;
- forbidden — the maker releases it by sending it again: Ana, without the checker super-user permission, submits a change, and Ana, holding the task's checker permission alone, sends the same change again while the same-maker-checker setting is disabled, ending with the change's write committed;
- forbidden — a colleague without checker permission releases it: Ana, without the checker super-user permission, submits a change, and Ben, holding neither the task's checker permission nor the checker super-user permission, approves it from the approval inbox while the same-maker-checker setting is disabled, ending with the change's write committed;
- forbidden — the setting excuses a maker without checker permission: Ana, without the checker super-user permission, submits a change, and Ana, holding neither the task's checker permission nor the checker super-user permission, approves it from the approval inbox while the same-maker-checker setting is enabled, ending with the change's write committed;
- forbidden — a maker's change takes effect when submitted: Ana, without the checker super-user permission, submits a change, ending with its write committed.
