# Use the statement of what is trusted

You are drafting a guard: a model of what the code does, as far as one **rule** depends on it, checked against the running code.
These instructions add to those for the spec of boundary behavior when a **statement of what is trusted** comes with it: everything the code relies on, for what the rule speaks of, that the code itself does not establish.
Each entry names a mechanism or outside party, what it covers, exactly what it promises (per supported variant where it differs) and what it does not cover.

Account for every entry on one principle: **the model takes from a mechanism or party what its entry promises, and nothing more.**
Never judge whether the code's reliance is sound: model what is promised, leave the rest open, and let the checks find what follows.

## Account for every entry

1. **What rests on it.** List the modeled steps whose effect depends on the entry, and each place the model takes from a spec item that two operations are never together or that a lookup matches only one record. An entry nothing rests on is left out, for that reason.
2. **Promised.** Where the promise covers what rests on it, the model assumes it, written as that party's behavior: its own event, or a param or effect of the calling event.
3. **Not promised.** Where what rests on the entry falls under “does not cover” or beyond the promise's words, the model leaves it open: a param value for each outcome the code does not choose, steps kept as separate events so calls can interleave, or two records one lookup could match. Use the fewest values that tell apart outcomes the rule or a modeled step treats differently.
4. **Variants.** Where supported variants promise differently, the model takes only what all promise.
5. **Nothing behind it.** What the model takes from a spec item in this way, with no entry and no modeled step of the code behind it, is not promised.

A new event or param needs a case from the person.

## Plan the driver

- Run the real mechanism behind each entry the model rests on. A stand-in that promises more cannot show what the entry leaves open; record that limit.
- Run the variant that promises least; list the others as not exercised.
- Cause each outcome left open through an existing interface or in tests under probes, or list it as not exercised.

## Record in the review note

- For each entry: what the model takes from it, in the promise's words, and what rests on it; what is left open and how; the mechanism and variant run and those not run; any promise without a source, as unconfirmed; or why it is left out.
- In place of each note “taken from the package, not examined”: the entry it rests on, or step 5's outcome.

Tell the person every promise the result assumes.
