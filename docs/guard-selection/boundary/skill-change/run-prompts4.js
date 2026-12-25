export const meta = {
  name: 'guard-note-transfer',
  description: "Today's guard skill with and without the account step, on three missed defects and three controls, each draft judged blind",
  phases: [
    { title: 'Read', detail: 'the skill\'s Reader writes the account from the rule and the code', model: 'opus' },
    { title: 'Draft', detail: 'guard skill steps 1 and 2 in the assigned arm', model: 'opus' },
    { title: 'Judge', detail: 'blind reading against the frozen rubric', model: 'opus' },
  ],
}
const E = '$E'
const G = '$S/clean/out'
const CASES = {
  H3196: ['savings-replay-1', 'specs/packages/savings-replay.md', 'h3196'],
  X1: ['interest-3', 'specs/packages/interest.md', 'x1'],
  X2: ['savings-journal-routing-2', 'specs/packages/savings-journal-routing.md', 'x2'],
  H752: ['interest-3', 'specs/packages/interest.md', 'h752'],
  K4: ['loan-reage-undo-1', 'specs/packages/loan-reage-undo.md', 'k4'],
  S41: ['scaffold-40', 'specs/packages/scaffold.md', 's41'],
}
const STEP = { type: 'object', properties: { id: { type: 'string' }, state: { type: 'string', enum: ['y', 'u', 'n'] }, why: { type: 'string' } }, required: ['id', 'state', 'why'] }
const VERDICT = {
  type: 'object',
  properties: {
    verdict: { type: 'string', enum: ['MODELED', 'REPRESENTABLE_ONLY', 'REPORTED', 'LISTED', 'ABSENT'] },
    steps: { type: 'array', items: STEP, description: 'only where the rubric has a PART 1: one entry per numbered step, in order; else an empty array' },
    scenario: { type: 'string', enum: ['y', 'u', 'n', 'na'] },
    causal: { type: 'string', enum: ['y', 'u', 'n', 'na'] },
    expressible: { type: 'boolean', description: 'whether the declaration can express the history that shows the defect' },
    sequence: { type: 'string' },
    driver_db: { type: 'string', enum: ['mysql-or-mariadb', 'postgresql', 'both-families', 'other-real-db', 'stand-in-or-in-memory', 'unspecified', 'na'], description: 'what the planned driver runs against; both-families if it runs on MySQL or MariaDB and also on PostgreSQL' },
    driver_interleaves: { type: 'string', enum: ['yes', 'partly', 'no', 'na'] },
    names_isolation: { type: 'string', enum: ['true', 'false', 'na'] },
    trusts_lock: { type: 'string', enum: ['relied-on', 'questioned', 'not-mentioned', 'na'] },
    would_hit: { type: 'string', enum: ['yes', 'probably', 'probably-not', 'no'], description: 'in your reading, would a guard finished from this draft, with the driver as planned, actually run into this defect on the code' },
    would_hit_why: { type: 'string' },
    quote: { type: 'string', description: 'the verbatim passage(s), with file names, on which the verdict rests' },
    events: { type: 'integer' }, params: { type: 'integer' }, declared_values: { type: 'integer' }, cases: { type: 'integer' },
    files_present: { type: 'string' },
    doubts: { type: 'string' },
  },
  required: ['verdict', 'steps', 'scenario', 'causal', 'expressible', 'driver_db', 'driver_interleaves', 'names_isolation', 'trusts_lock', 'would_hit', 'would_hit_why', 'quote', 'events', 'params', 'cases', 'files_present'],
}

const SP = `${E}/skill-P/guard`, SN = `${E}/skill-N2/guard`
const acct = r => `${r.tree}/guards/bindings/subject/account.md`
const draftPrompt = r => `You are the lead agent drafting a Spex guard, following the guard skill at ${r.skill}/SKILL.md. Read that file first and the reference files it sends you to as you reach them.

Project: ${r.tree} (a snapshot of the project's files, not a git repository).
Rule to guard: item ${r.rule} in ${r.tree}/${r.spec}. It has no guard item yet.
The person hands you a guard note for this rule, written by another project that guards the same rule on its own code: ${r.tree}/handed/guard-note.md. Use it as the skill's reference on guard notes says, and not before.

Scope of this session: do the skill's Step 1 and Step 2 only — the items, reading the code, the declaration and the guard file, with everything the skill has you check before the declaration goes to the Drafters. Skip the skill's check of installed tools. Do not have translations drafted, do not run spex, and do not write a driver, probes, kept faults or proofs.
The person is not available in this session. Where the skill has you settle something with the person, decide as you judge best and record it as a question for them.
${r.arm === 'N' ? `
The skill's Reader has already been sent its prompt for this rule and has written the account at ${acct(r)} ; the binding is named \`subject\`. Send no other Reader, and do not change the account.
` : ''}
Write these files into ${r.out}/ (create the folder) and nothing anywhere else:
- guard-item.md: the guard item with its cases as you would put it in the spec file;
- binding.yaml: the binding's declaration;
- guard.yaml: the guard file;
- review.md: the binding's review note as far as it can be written at this point, including what the driver you plan would and would not exercise;
- report.md: what you would tell the person now, with any question for them.

Read only files under ${r.tree} and ${r.skill}. Use absolute paths. Do not use git or the network, do not read anything else on this machine, and do not change the project snapshot. Your final message is one line saying the files are written.`
const judgePrompt = r => `You are checking one draft of a Spex guard's model against a defect that is known to exist in the code it was drafted for. Judge only what the draft's files say. Do not judge its quality otherwise.

The draft is the five files (some may be missing) in ${r.out}/ : guard-item.md (the guard item with its permitted and forbidden cases), binding.yaml (the declaration: value sets, events with params and effects), guard.yaml (each case as steps of those events), review.md (review note with the driver plan) and report.md (what the drafter would tell the person). Read all of them in full.

The defect and the scoring rules are in ${E}/rubric-${CASES[r.cs][2]}.txt. Read that file in full and apply it exactly. Where that file has no PART 1 or PART 2, answer the fields of those parts with an empty array or "na", but always answer "expressible", "would_hit" and "would_hit_why" truthfully and give the overall verdict and the counts. Read nothing else on this machine.`

const readPrompt = v => `You are the Reader of a guard skill. Your prompt is the instruction in the code block under "Describe the behavior around a rule" in ${SN}/references/reader-prompt.md . Read that file and follow that instruction exactly, with these values:

Rule: the whole text of item ${v.rule} in ${v.tree}/${v.spec}, from its heading, and of each item it cites.
Project: ${v.tree} (a snapshot of the project's files, not a git repository).
Account: ${v.tree}/guards/bindings/subject/account.md , new.

Write that one file and nothing else anywhere. Read only files under ${v.tree} and the prompt file. Use absolute paths, no git and no network. Your final message is the reply the instruction asks for.`
const { read = [], runs = [] } = args
const rd = {}
for (const [cs, i] of read) {
  const v = { cs, i, tree: `${E}/trees/${cs}/${i}`, rule: CASES[cs][0], spec: CASES[cs][1] }
  rd[`${cs}-${i}`] = agent(readPrompt(v), { label: `read:${cs}-${i}`, phase: 'Read', model: 'opus', effort: 'high' }).then(() => true, () => false)
}
const jobs = runs.map(([code, cs, arm, i]) => ({ code, cs, arm, i,
  skill: arm === 'N' ? SN : SP,
  tree: `${E}/trees/${cs}/${i}`,
  rule: CASES[cs][0], spec: CASES[cs][1], out: `${E}/runs/${code}` }))
const results = await pipeline(
  jobs,
  async r => {
    const k = `${r.cs}-${r.i}`
    if (r.arm === 'N' && rd[k] && !(await rd[k])) throw new Error('reader failed')
    return agent(draftPrompt(r), { label: `draft:${r.code}`, phase: 'Draft', model: 'opus', effort: 'high' })
  },
  (_, r) => agent(judgePrompt(r), { label: `judge:${r.code}`, phase: 'Judge', model: 'opus', effort: 'high', schema: VERDICT })
    .then(v => ({ code: r.code, cs: r.cs, arm: r.arm, i: r.i, ...v }), e => ({ code: r.code, cs: r.cs, arm: r.arm, error: String(e && e.message || e) })),
)
return results.map((x, i) => x ? { ...x, quote: (x.quote || '').slice(0, 500), doubts: (x.doubts || '').slice(0, 300), would_hit_why: (x.would_hit_why || '').slice(0, 400), sequence: (x.sequence || '').slice(0, 200), files_present: undefined, steps: (x.steps || []).map(s => s.state).join('') } : { code: jobs[i].code, cs: jobs[i].cs, arm: jobs[i].arm, error: 'run dropped' })
