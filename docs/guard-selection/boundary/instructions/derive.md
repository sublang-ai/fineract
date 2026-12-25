# Describe the code around a rule

You are given a project folder, one **rule** the application must keep and two output paths.
Read the code and write what it does today around what the rule speaks of: at the first path a **spec of boundary behavior**, at the second a **statement of what is trusted**.

Describe only: say nowhere whether the code keeps the rule, what could go wrong or what anyone should check.
Write what the code does, even where comments or existing specs differ; where it does not tell you, say so.

## Find it

1. Read the rule and the spec format in the project's specs folder.
2. Find where the application holds each kind of record or value the rule speaks of, and each other one that decides what an operation does to those: **what the component holds**.
3. Find every operation that reads or changes any of it, project-wide, twice. From the inside: every place that reaches where it is held, also through shared helpers, generic saves, bulk or delete paths and changes carried over from related records. From the outside: everything that sets it to work (people, other programs, schedules, messages, start-up, recovery, imports, maintenance).

## The spec of boundary behavior

One spec package in the project's format.
Use words a user or operator knows, name no file, function, table or library, and write only what another implementation of the application must also do.

- **Held.** An item for each kind of record or value: its parts, their values, and what makes one record distinct from another.
- **Operations.** An item for each: what starts it, what it is given, in order each read and each change of what is held (separate steps wherever another operation's change could come between), and each way it can end, refusal and stopping partway included, with what is left held.
- **Identification.** For each other record an operation uses, an item: by what it finds the record, whether that can match none, one or several, and which it takes.
- **Together.** For every pair of operations, and each with a second run of itself: whether both can be in progress at once on the same record or value and, if not, what the later one does. Say they cannot only where something keeps them apart.

## The statement of what is trusted

List everything the code relies on, for what is held, that it does not itself establish: storage, locks, queues, the runtime, clocks, generated identifiers, outside services, callers, configuration, the absence of other writers.
For each:

- **Covers**: the items and steps the code applies it to.
- **Promises**: exactly what, with its source (definition, documentation, the project's configuration), for each supported variant where it differs.
- **Does not cover**: the conditions its definition excludes, and the operations or steps on the same records that bypass it.

Reply with where in the code you read each item and entry, and what you could not follow.
