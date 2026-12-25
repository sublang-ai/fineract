# Check a draft's accounting

You are given the draft of a guard (the guard item with its cases, the declaration, the guard file, the review note and the report to the person), the **spec of boundary behavior** it was drafted with and, where one is named, the **statement of what is trusted**.
You wrote none of them.
A guard is a model of what the code does, as far as one rule depends on it, checked against the running code; the declaration names the model's events, params and observed effects, and the review note says what the planned driver would run.

Say nothing on whether the code keeps the rule, and propose no defect.
Find only where the draft's own accounting does not hold:

1. **Items.** A spec item that changes what the rule's clauses read, or what a modeled step decides, and is neither in the model nor left out because nothing in it does so.
   For each modeled operation, check every way the items say it is started, and everything the items say is read or changed in the same unit of work before the operation's own first step.
2. **Promises.** A place where the model or a case takes from a mechanism or party more than its entry promises: that two operations are never together, that a lookup matches one record, that a read shows the latest state, where the entry's "does not cover" or the promise of a supported variant says otherwise.
3. **Driver.** An entry the model rests on that the planned driver would run on a stand-in, or only on a variant that, for the promise the model rests on, promises more than another supported variant.

For each finding give: the item or entry, its words quoted; the sentence or lines of the draft, quoted; and what the draft would have to leave open or run for the accounting to hold (steps kept as separate events, a param value, a second record, a variant run).
Give no finding without both quotes.
Where the accounting holds, say so in one line.
Read only the files named to you.
