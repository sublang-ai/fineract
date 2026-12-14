<!-- SPDX-License-Identifier: Apache-2.0 -->

# loan-repayment-links: Repayment links to installments

## Intent

Each installment link records how much of a repayment went to that installment.
The total must agree with both the receipt and the installment balances, even if a payment reaches the same installment twice.
This package covers ordinary principal and fee repayments under the Overdue/Due Fee/Int,Principal strategy (`rbi-india-strategy`).

## External Behavior

### loan-repayment-links-1

When a repayment is undone, the loan shall reverse it and replay the remaining live repayments in date order, reversing and replacing any repayment whose portions change with a live repayment carrying the new portions.

### loan-repayment-links-2

Where a loan follows the Overdue/Due Fee/Int,Principal strategy and owes only principal and fees, when a repayment is posted as the latest or an undo replays the loan [[loan-repayment-links-1](#loan-repayment-links-1)], the loan shall keep each live repayment's installment links in agreement with what it paid.

- The posting's links to each installment must equal the principal and fee it added to that installment's paid amounts.
- After an undo, each installment's paid principal and fee must equal the corresponding amounts on the remaining live links. No reversed repayment may keep a link.
- Each live repayment must have at most one link per installment, and each link must name the repayment that holds it.
- Each live repayment's principal and fee portions must equal the respective sums of its links. Its excess must equal its amount less those portions.

## Verification

### loan-repayment-links-3

When `spex verify` checks two installments each owing 1 principal and 1 fee under the Overdue/Due Fee/Int,Principal strategy, it shall check repayment reconciliation [[loan-repayment-links-2](#loan-repayment-links-2)] in the following cases, where an early payment precedes both due dates and a late payment falls between them.

- permitted — a late repayment reaches the next installment: a late payment of 3 pays and links the first installment's fee and principal and only the second installment's principal. The receipt shows 2 principal, 1 fee and no excess.
- permitted — principal survives the later fee allocation: a late payment of 4 pays and links 1 principal and 1 fee to each installment. The receipt shows 2 principal, 2 fees and no excess. Each installment has one link owned by this payment.
- permitted — an early overpayment keeps its excess apart: an early payment of 5 pays and links 1 principal and 1 fee to each installment. The receipt shows 2 principal, 2 fees and 1 excess.
- permitted — an undo moves the later repayment onto the first installment: post an early 2 and a late 2, then undo the first. Only the first installment is paid. The remaining payment holds its link for 1 principal and 1 fee and shows those amounts with no excess. No reversed repayment keeps a link.
- permitted — an undo of the later repayment leaves the earlier one: post an early 2 and an early 3, then undo the second. Only the first installment is paid. The first payment holds its link for 1 principal and 1 fee and shows those amounts with no excess.
- forbidden — a fee replaces the principal on the next link: a late payment of 4 pays both installments in full. The receipt shows 2 principal, 2 fees and no excess. The first link holds 1 principal and 1 fee, but the second holds only its fee.
- forbidden — the first installment's fee repeated on the next link: a late 3 pays the first installment in full and only the second installment's principal. Both links hold 1 principal and 1 fee despite the receipt showing 2 principal and 1 fee.
- forbidden — an overpayment counted as paid: an early 5 pays both installments in full. The receipt shows 2 principal and 2 fees with no excess.
- forbidden — an undone repayment keeps its links: post an early 2 and a late 2, then undo the first. A reversed repayment still holds a link.
- forbidden — a replayed link names another transaction: post an early 2 and a late 2, then undo the first. A link on the remaining repayment names another transaction as its owner.
