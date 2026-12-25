# Notes for guarding the replay of a savings account

What guarding this rule taught one project, for a project that guards the same rule on its own code.

## A replay can work from an older list of transactions beside a current account

- **The difference.** An operation that adds a transaction and replays the account may hold the account's own record as it is stored now, and replay over the account's transactions as they were at an earlier moment. A transaction another operation stored in between is then missing from the replay, and the balance the operation stores leaves that amount out, although both transactions are stored.
- **Why it matters, as a sequence.** Operation A begins and reads something, anything. Operation B stores a transaction on the account and ends. A takes the account and is given its current record. A reads the account's transactions, adds its own, replays and stores. Where A's reading of the transactions is shown them as they were when A began, B's transaction is not in A's replay.
- **What an implementation would have to guarantee for it not to matter.** Every reading of the account's transactions that an operation makes after it has taken the account shows all that was stored up to that moment, whatever the operation read before; or no operation reads anything before it takes the account. A check that the account's own record is unchanged since it was read does not give this: it speaks of the record, not of the list of transactions.
- **A mechanism where it arose.** A database that fixes what a unit of work is shown at its first reading, while a reading that also reserves a row shows that row as stored now.
- **What shows it.** Two operations on the real storage, each in its own unit of work, the first held after its first reading until the second has ended. Then compare the stored balance with the sum of the stored transactions.
- **What that project's guard leaves open.** Storage settings other than the one it runs on.
