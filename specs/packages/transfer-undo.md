# transfer-undo: Transfer undo

## Intent

Let an operator undo a single occurrence of a recurring savings transfer without disturbing another occurrence.

An instruction describes a recurring transfer. Each execution has its own ID and owns a withdrawal and a deposit. The dates, amounts and account pair can coincide across executions.

## External Behavior

#### transfer-undo-1

Where both offices are accessible and both savings accounts are active without charges or accruals, when an operator requests undo by the public execution ID of one of two live transfers of equal amounts between the same savings accounts in isolation, the transfer service shall mark only that execution reversed, request undo exactly once for its withdrawal and once for its deposit with their respective account and movement IDs and transfer authorization, request no other savings undo, reverse exactly those two savings movements, and preserve both executions’ links to their instructions and movements.

## Verification

#### transfer-undo-2

When `spex verify` exercises undo of one of two transfers, it shall find that the service confines reversal to the selected execution and preserves ownership [[transfer-undo-1](#transfer-undo-1)] in these cases:

- permitted — undo the second run: one instruction runs twice on the same day, the second execution has the lower ID and movement IDs interleave, and undoing the second reverses it alone with one request per owned leg, no others, only its own two movements reversed and all links intact.
- permitted — undo the first run: in the same circumstances undoing the first reverses it alone with one request per owned leg, no others, only its own two movements reversed and all links intact.
- permitted — separate instructions: two instructions run on different days with increasing execution IDs and interleaved movement IDs, and undoing the second reverses it alone with one request per owned leg, no others, only its own two movements reversed and all links intact.
- forbidden — sweep both runs: in the first case undoing the second reverses both executions and requests undo of both pairs of movements, reversing all four.
- forbidden — omit the deposit: in the first case undoing the second marks it alone reversed and requests and reverses only its withdrawal, leaving its deposit live.
- forbidden — cross the deposits: in the first case undoing the second marks it alone reversed but requests and reverses its withdrawal and the first run’s deposit.
- forbidden — lose a link: in the first case undoing the second reverses it alone with one request per owned leg and only those two movements reversed but detaches the first run’s deposit.
- forbidden — request without reversal: in the first case the service marks the second execution reversed and requests undo of both its legs exactly once with all links intact. Both savings movements stay live.
- forbidden — same day collateral reversal: in the first case the service marks the second execution reversed and requests undo of both its legs exactly once with all links intact. The savings accounts reverse all four movements because their dates coincide.
