# From a rule to a running guard

Start in the repository root with Node 22.15+, JDK 25 on `PATH` (with `JAVA_HOME` unset or pointing to the same JDK), Python 3 and curl. Spex downloads TLC on first use. Some bindings also fetch checksum-pinned jars from Maven Central. For fresh proofs, [install TLAPM](https://github.com/sublang-ai/spex/blob/main/docs/guards.md#what-spex-verify-needs) and set `SPEX_TLAPM` to its executable.

## Try one

```sh
npx @sublang/spex@8.0.0-beta.2 lint
npx @sublang/spex@8.0.0-beta.2 verify maker-checker-2
```

Compare the [rule and cases](../specs/packages/maker-checker.md) with the [steps](maker-checker-2/guard.yaml) and [Java observations](bindings/maker-checker-approval/review.md). The proof covers the model. The Java checks cover the exercised scenarios. See [which rules passed and what they cover](../docs/guard-selection/implementations.md). For a real defect caught during drafting, see [the repayment example](../docs/guard-selection/implementations.md#what-the-repayment-guard-caught).

## Revisit a guard

Ask “Revisit maker-checker-2 and strengthen validation against the implementation. Decide what evidence adds meaningful coverage.” Check the named test sequences with `verify --keep` when tests contribute observations. See [the ten reviews](../docs/guard-selection/revalidation.md) for the comparison, the driver-only transfer check and unresolved issues with scheduled savings postings and command receipt retention.

## Add one

1. Install both skills with `npx skills add sublang-ai/spex --skill rule-miner guard`. Ask “Use rule-miner to suggest three unguarded rules from tests, fixes and recent changes.” Discovery works without `specs/`.
2. Pick one. In a new project run `spex scaffold` once. Fineract already has a [spec map](../specs/map.md). Ask “Use guard to protect this rule. Include only the supporting requirements needed to decide the cases.”
3. Review the cases and direct citations. Have the agent compare two independent translations, obtain proofs, drive the production code and reproduce each forbidden case with a fault on a copy. If the code breaks the rule, keep the counterexample and leave the draft unapproved.
4. Run `spex verify --full <guard-id>`. If only approval remains and you agree with the items, run `spex approve <guard-id>`, then `spex verify <guard-id>`. Look for **Passes**. Commit the specs, binding, guard and Spex records. Use `spex verify` for the whole suite.

Above, `spex` stands for the pinned invocation in the example. When drafting, if `verify --keep` omits proof statements, run `npm ci && npm run build` in a [Spex checkout](https://github.com/sublang-ai/spex). From this project use `node /path/to/spex/dist/cli.js` in place of `spex`. A version change requires fresh proofs.
