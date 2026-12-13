# daily-close: Scheduled working-capital loan close

## Intent

Define what successful completion means for the healthy loans assigned to scheduled working-capital close workers.

Assignment comes from the scheduled partition ranges. A healthy loan can share a chunk with a failing neighbor. Completion refers to the worker results after recovery or exhaustion of the skip budget.

## External Behavior

### daily-close-1

When all partitions of a scheduled working-capital loan close report successful completion, Fineract shall have committed the configured work for the scheduled date, recorded that date as last closed and released the processing lock for every assigned eligible healthy loan (one whose load, configured work and flush succeed in isolation), including those sharing a chunk with a skipped loan.

## Verification

### daily-close-2

When `spex verify` exercises two overlapping partitions with three loans in the first and one in the second, it shall check healthy loan completion [[daily-close-1](#daily-close-1)] in these cases:

- permitted — both queues drained: on October 6 all four loans are healthy and one skip is available. Both partitions finish successfully with all four loans worked for that day, advanced and unlocked.
- permitted — recovery around a failure: on October 7 the middle loan of the first partition fails and one skip is available. Both partitions finish successfully with both neighbors and the other partition's loan worked for that day, advanced and unlocked.
- permitted — recovery exhausted: on October 7 the same loan fails with no skip available. The run fails with incomplete healthy work, progress and lock release.
- forbidden — lost partition: on October 6 with four healthy loans and one skip available, both partitions report success while an assigned loan remains untouched, behind and locked.
- forbidden — lost neighbor: on October 7 with the same middle loan failing and one skip available, both partitions report success but a healthy neighbor remains untouched, behind and locked.
- forbidden — work omitted: on October 6 with four healthy loans and one skip available, both partitions report success with every loan advanced and unlocked but a loan lacks work for that date.
- forbidden — stale progress: on October 6 with four healthy loans and one skip available, both partitions report success with every loan worked and unlocked but a loan remains behind.
- forbidden — stranded lock: on October 6 with four healthy loans and one skip available, both partitions report success with every loan worked and advanced but a processing lock remains.
