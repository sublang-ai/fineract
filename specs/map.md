<!-- SPDX-License-Identifier: Apache-2.0 -->
<!-- SPDX-FileCopyrightText: 2026 SubLang International <https://sublang.ai> -->

# Spec Map

Quick-reference index for locating decisions and spec packages.
Spec items are the source of truth.
Code can be inconsistent with specs during development.

## Authoring and reviewing specs

Know the rules in [`meta.md`](meta.md) before authoring, modifying, or reviewing a DR, IR, or item.

## Layout

```text
decisions/    Decision records (DRs)
intents/      Intent records (IRs)
packages/     Spec packages (one file per package)
map.md        This index
meta.md       The spec of specs
```

## Decisions

| ID | File | Summary |
| --- | --- | --- |
| [DR-000](decisions/000-spec-structure-format.md) | 000-spec-structure-format.md | Spec structure, format, and naming conventions |

## Packages

| File | Summary |
| --- | --- |
| [maker-checker](packages/maker-checker.md) | Independent Approval of Changes |
| [command-retries](packages/command-retries.md) | Command retries |
| [savings-journal-routing](packages/savings-journal-routing.md) | GL accounts of savings movements |
| [daily-close](packages/daily-close.md) | Scheduled working-capital loan close |
| [loan-dates](packages/loan-dates.md) | Loan repayment dates |
| [savings-accruals](packages/savings-accruals.md) | Savings interest accruals after late deposits, withdrawals and repeated runs |
| [savings-replay](packages/savings-replay.md) | Savings replay |
| [savings-journal](packages/savings-journal.md) | Cash accounting for savings payouts and interest |
| [interest](packages/interest.md) | Monthly savings interest |
| [transfer-undo](packages/transfer-undo.md) | Transfer undo |
| [loan-repayment-links](packages/loan-repayment-links.md) | Repayment links to installments |
