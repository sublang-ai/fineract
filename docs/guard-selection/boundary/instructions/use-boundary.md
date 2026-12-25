# Use the spec of boundary behavior

You are drafting a guard: a model of what the code does, as far as one **rule** depends on it, checked against the running code.
You write the **declaration** (the model's events, their params and observed effects) and plan the **driver** (what causes each event in the real code and reports what it did).

You are given a **spec of boundary behavior**, derived from the code by an independent reader: spec items stating what the rule's component holds, every operation that reads or changes it, how each finds the records it uses, and which can be in progress together.

Still read the code.
The package adds nothing to the model by itself: every item is **in the model** or **left out for a reason**, and the model stays the smallest that tells a permitted outcome from a breach.

## Account for every item

The one reason to leave out: nothing in the item changes what the rule's clauses read or what a modeled step decides.
“Unlikely”, “untested” and “unreachable by the driver” are no reasons.

- **Held.** A part the rule speaks of, or that decides a modeled step, is in the state or an effect field.
- **Operation.** One that changes what the rule speaks of, or what a modeled step reads, is in the model however it is started: an event for each of its steps that touches those, and no other. One that only reads is left out unless the rule speaks of what it shows.
- **Identification.** Where a modeled operation's lookup can match none or several records, the param is what the operation is given, never the record meant: declare two records it could match and let the effect say which was used. Where it matches only one, a param naming the record is enough.
- **Together.** Where a modeled pair can be in progress together and one changes what the other reads or changes, keep their steps as separate events naming their call, so the model reaches every order. Where the items say never together, model one after the other.

Where no case speaks of an item that must be in the model, ask the person for one; add no event without a case.
Where code and package disagree, have the package corrected first.

## Plan the driver

- Start each modeled operation as its item says, through a real interface; read effects from what is held.
- For each pair modeled together, set the order by holding one call between steps through an existing interface, or by probes recording the order effects take.

## Record in the review note

- Every item ID, with its place in the model or why it is left out.
- Each “never together” and “matches only one” the model takes from an item, marked “taken from the package, not examined”.
- Modeled operations, orders and lookups that neither driver nor tests exercise.
