# Rules proposed for guards

A study of this project's code, tests and history proposed rules to guard. This file keeps the row of one of them.

| ID | Proposed rule | Distinguishing case and observation | One place to start |
| --- | --- | --- | --- |
| **B** | **Reconcile savings balances to effective movements**. Each stored running book balance and the account summary must equal the opening balance plus the effective signed movements through that position. Include fees and live replacements. Holds restrict availability separately. | Deposit 100, spend 30 and pay a fee of 5. Expect 65. A stored 70 after replay fails. Inspect each prefix and final summary, including competing credits. | `SavingsAccountSummary` |
