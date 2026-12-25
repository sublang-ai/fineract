# Brief: instructions for a new step in drafting a guard

You are writing instructions that other agents will follow. Read first, in this folder:
- `skill-R/guard/SKILL.md` and its `references/`: how a guard is drafted today (a guard is a formal model of one rule of a project, drafted from the code and checked against the running code);
- `decisions/`: four decision records that define guards, and `meta.md`, the format of a project's spec items;
- `papers/`: reading reports on how three other teams tie specifications to code.

Read nothing else on this machine and use no network or git.

## The need

A guard's model is drafted for one rule, from the code. It can miss a real defect when its boundary is badly chosen: an operation that changes what the rule speaks of is not in the model; two operations that can be in progress together are modeled as one after the other; a record an operation uses is taken to be the one intended when the way it is identified could pick another; or a mechanism the code leans on is trusted for more than it promises. A boundary can also be drawn too wide, giving a model that is larger than the rule needs.

The teams in the reports keep a standing model of a component and check many properties against it. We want the equivalent for application logic, written as ordinary spec items.

## The design to write instructions for

Before the model is drafted, a separate reader derives two things from the code, for the rule to be guarded. The reader is not told what to model or what could go wrong, and gives no opinion on either.

1. **The spec of boundary behavior.** Ordinary spec items in the project's spec format (`decisions/meta.md`), in product terms only, so that another implementation of the same application would have to behave the same way: what the component the rule lives in holds; every operation that reads or changes it, however it is started; how each operation identifies the other records it uses; and which operations can be in progress together.
2. **The statement of what is trusted.** Everything the code relies on, for what the rule speaks of, that the code itself does not establish: each mechanism or outside party, what it covers, exactly what it promises (for each variant the project supports where the promise differs), and what it does not cover. This part may name implementation mechanisms.

The drafter of the model then has to account for every entry of both, instead of choosing the boundary freely.

## What to write

Three files in `out/`, each self-contained, each at most 500 words, for any project, language and domain. Use no example taken from a real project.

- `derive.md`: the reader's instructions. The caller supplies the project folder, the rule, and two output paths: one for the spec package, one for the statement of what is trusted.
- `use-boundary.md`: instructions to the drafter for using the spec package when writing the model's declaration and planning the driver that will run the real code. They apply whether or not a statement of what is trusted is supplied.
- `use-trusted.md`: further instructions to the drafter that apply only when the statement of what is trusted is supplied.

The drafter's instructions say what must be accounted for and what must be recorded in the review note. They must not make the model larger than the rule needs.

Your final message is one line saying the files are written.
