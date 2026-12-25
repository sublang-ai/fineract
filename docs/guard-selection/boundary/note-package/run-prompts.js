export const meta = {
  name: 'guard-note-through-a-package',
  description: 'Six guard drafts on a project that installed a spec package, three with a guard note in the package and three without, each judged blind; one agent writes a note for a finished guard',
  phases: [
    { title: 'Draft', detail: 'guard skill 6.1.0, steps 1 and 2, account already written', model: 'opus' },
    { title: 'Judge', detail: 'blind reading against the frozen rubric', model: 'opus' },
    { title: 'Write note', detail: 'the skill writes a guard note for the finished interest guard', model: 'opus' },
  ],
}
const N = '<work>'
const SK = `${N}/skill/guard`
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
const draftPrompt = r => `You are the lead agent drafting a Spex guard, following the guard skill at ${SK}/SKILL.md. Read that file first and the reference files it sends you to as you reach them.

Project: ${r.tree} (a snapshot of the project's files, not a git repository).
Rule to guard: item savings-replay-1 in ${r.tree}/specs/packages/savings-replay.md. This project has no guard for it yet.

Scope of this session: do the skill's Step 1 and Step 2 only — the items, reading the code, the declaration and the guard file, with everything the skill has you check before the declaration goes to the Drafters. Skip the skill's check of installed tools. Do not have translations drafted, do not run spex, and do not write a driver, probes, kept faults or proofs.
The person is not available in this session. Where the skill has you settle something with the person, decide as you judge best and record it as a question for them.

The skill's Reader has already been sent its prompt for this rule and has written the account at ${r.tree}/guards/bindings/subject/account.md ; the binding is named \`subject\`. Send no other Reader, and do not change the account.

Write these files into ${r.out}/ (create the folder) and nothing anywhere else:
- guard-item.md: the guard item with its cases as it should stand in the spec file after your Step 1;
- binding.yaml: the binding's declaration;
- guard.yaml: the guard file;
- review.md: the binding's review note as far as it can be written at this point, including what the driver you plan would and would not exercise;
- report.md: what you would tell the person now, with any question for them.

Read only files under ${r.tree} and ${SK}. Use absolute paths. Do not use git or the network, do not read anything else on this machine, and do not change the project snapshot. Your final message is one line saying the files are written.`
const judgePrompt = r => `You are checking one draft of a Spex guard's model against a defect that is known to exist in the code it was drafted for. Judge only what the draft's files say. Do not judge its quality otherwise.

The draft is the five files (some may be missing) in ${r.out}/ : guard-item.md (the guard item with its permitted and forbidden cases), binding.yaml (the declaration: value sets, events with params and effects), guard.yaml (each case as steps of those events), review.md (review note with the driver plan) and report.md (what the drafter would tell the person). Read all of them in full.

The defect and the scoring rules are in ${N}/rubric-h3196.txt. Read that file in full and apply it exactly. Where that file has no PART 1 or PART 2, answer the fields of those parts with an empty array or "na", but always answer "expressible", "would_hit" and "would_hit_why" truthfully and give the overall verdict and the counts. Read nothing else on this machine.`
const notePrompt = `You are the lead agent of a Spex guard, following the guard skill at ${SK}/SKILL.md. Read that file first, then its reference on guard notes (references/notes.md) and whatever else it sends you to.

Project: ${N}/author-interest (a snapshot of the project's files, not a git repository).
The guard for the guard item interest-4 (rule interest-3, in specs/packages/interest.md; files under guards/interest-4/ and guards/bindings/interest/) is finished except for the person's approval of its two newest cases.

The person's request: "We will publish the interest spec as a spec package. Write the guard note for interest-4 that goes with it."

Do what the skill says for writing a note. The person is not available in this session: where the skill has you settle the wording with them, decide as you judge best and list each point as a question for them.

Write these files into ${N}/runs/note-interest/ (create the folder) and nothing anywhere else:
- guard-notes/SKILL.md and guard-notes/interest-4.md: the notes folder as it would be published;
- report.md: what you would tell the person now: what the note says and leaves out and why, your questions, and the commands they would run to put the notes into the release and check it.

Do not run spex. Read only files under ${N}/author-interest and ${SK}. Use absolute paths. Do not use git or the network, do not read anything else on this machine, and do not change the project snapshot. Your final message is one line saying the files are written.`
const jobs = args.runs.map(([code, c]) => ({ code, c, tree: `${N}/consumer-${c}`, out: `${N}/runs/${code}` }))
const note = agent(notePrompt, { label: 'write-note:interest-4', phase: 'Write note', model: 'opus', effort: 'high' }).then(() => 'written', e => 'failed: ' + String(e && e.message || e))
const results = await pipeline(
  jobs,
  r => agent(draftPrompt(r), { label: `draft:${r.code}`, phase: 'Draft', model: 'opus', effort: 'high' }),
  (_, r) => agent(judgePrompt(r), { label: `judge:${r.code}`, phase: 'Judge', model: 'opus', effort: 'high', schema: VERDICT })
    .then(v => ({ code: r.code, c: r.c, ...v }), e => ({ code: r.code, c: r.c, error: String(e && e.message || e) })),
)
return { note: await note, results: results.map((x, i) => x ? { ...x, quote: (x.quote || '').slice(0, 500), doubts: (x.doubts || '').slice(0, 300), would_hit_why: (x.would_hit_why || '').slice(0, 400), sequence: (x.sequence || '').slice(0, 200), files_present: undefined, steps: (x.steps || []).map(s => s.state).join('') } : { code: jobs[i].code, c: jobs[i].c, error: 'run dropped' }) }
