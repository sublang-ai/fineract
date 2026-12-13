# Comparing the Fineract guards

The [reference](README.md) defines the target behavior. Each candidate exercises a slice of it. The [quickstart](../../guards/README.md) explains how to reproduce the checks.

Two agents designed candidates independently from the same reference and Fineract revision (`ed10504a1f`). GPT-6.3 Astra ran at medium effort and Claude Opus 5.5 ran through Claude Code. Each used the guard skill, separate translation sessions and the Spex CLI. We compared the observed production effects, the ability to expose the reference failure, proof results and the cost of maintaining the binding. A candidate with incomplete proofs or code checks could inform a design but could not ship on its own.

The counts below are from fresh runs with Spex 8.0.0-beta.2, TLC 2.19, TLAPM `3d9a552` and JDK 25. Steps are distinct model transitions. Records include repeated steps from different histories and explicit cases. Faults are changes applied to temporary copies. These counts do not measure all possible Java executions or establish that the historical defects were reproduced.

| Reference and spec | Steps | Records | Faults | Selection and limits |
| --- | ---: | ---: | ---: | --- |
| [R5](../../specs/packages/maker-checker.md) | 196 | 483 | 4 | [Opus, refined](../../guards/bindings/maker-checker-approval/review.md) follows submission, both approval routes and the committed effect. Astra proved a model of a pending code change but did not complete the binding. The selected fixture simulates persistence and transactions. Unexpected exceptions fail the check. A repeat attempt by the same qualified colleague exercises refusal after the pending obligation has ended. |
| [R2a](../../specs/packages/command-retries.md) | 138 | 380 | 2 | [Astra](../../guards/bindings/command-retries/review.md) observes a separate H2 connection after each transaction and varies each coordinate of the command scope. Opus exercised more retry policy with an in-memory transaction substitute. Here the receipt and business write commit together. The check distinguishes rollback on a failed flush from losing the reply after commit. |
| [G1](../../specs/packages/savings-journal-routing.md) | 420 | 434 | 5 | [Combined](../../guards/bindings/savings-journal-routing/review.md) follows the accounting bridge through GL lookup and journal saves as in Opus. It adds checks for malformed entries before netting. Astra stopped at processor requests. Both supply the amount crossing zero. Payment-type overrides are outside the fixture. |
