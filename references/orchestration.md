# Orchestration: fleet sizing, Workflow, delegation, docs-vs-code

How to scale the agent fleet to risk, fan out with the Workflow tool, delegate specialist work, and cross-check code against real dependency docs. This is the detail behind Phases 2 and 4 of SKILL.md.

## Contents

1. Risk scoring and fleet sizing
2. Workflow fan-out patterns
3. Delegation map
4. Docs-vs-code with Nia and context7

---

## 1. Risk scoring and fleet sizing

Score the blast radius of the change. The fleet scales to it. Always log the choice in the ledger as `scaled to N agents because <risk>`. Never silently cap coverage. If you bound something (top-N routes, sampled inputs), say so in the report.

### Risk factors (each present factor raises the tier)

- Touches money, billing, or payments.
- Touches auth, sessions, permissions, or tenancy.
- Touches a database migration or schema change.
- Touches PII or regulated data.
- Has concurrency or shared mutable state.
- Is a background job, cron, queue, or worker.
- Is on a documented core user flow.
- Is hard or impossible to roll back.

### Tiers

| Tier | Example change | Fleet | Extra |
|------|----------------|-------|-------|
| Trivial | A pure util function, a copy change | ~3 agents | single-vote verify |
| Standard | A new endpoint, a new component | ~12 agents | per-finding verify |
| High | Auth, money, migrations, PII, tenancy | 50-200 agents | 3-5 vote adversarial, full chaos |
| Critical infra | Background job, cron, queue, anything that fails silently | 50-200 agents | full chaos + resume/overlap/idempotency drills |

These are starting points, not ceilings. Time and tokens are not constraints here, so when in doubt, scale up. The risk of under-testing a money path dwarfs the cost of extra agents.

---

## 2. Workflow fan-out patterns

Use the Workflow tool to run independent tests concurrently and to verify findings adversarially. The canonical shape is pipeline-by-default: each finding verifies as soon as its test completes, no barrier.

### Find then adversarially verify

```
const results = await pipeline(
  TEST_CASES,
  tc => agent(tc.prompt, {label: `test:${tc.id}`, phase: 'Execute', schema: RESULT_SCHEMA}),
  res => parallel(res.claims.map(c => () =>
    agent(`Try to REFUTE: ${c.claim}. Evidence: ${c.artifact}. Default to refuted if unsure.`,
          {label: `refute:${c.id}`, phase: 'Refute', schema: VERDICT_SCHEMA})
      .then(v => ({...c, refuted: v.refuted}))))
)
const confirmed = results.flat().filter(Boolean).filter(c => !c.refuted)
```

### Loop-until-dry for unknown-size discovery (edge cases, security holes)

Keep spawning finders until two consecutive rounds surface nothing new. Dedup against everything seen, not just confirmed, so rejected findings do not reappear forever.

### Scale to the user's ask

A quick check uses a few finders and single-vote verify. "Battle test this" or "prove it ships" uses a large finder pool, 3-5 vote adversarial, and a synthesis stage. Lean toward thoroughness; this skill is the no-mercy one.

### Note on opt-in

The Workflow tool needs explicit opt-in. Running `/last-line-of-defence` is that opt-in for this run. If the user has not opted in and you are only offering, describe the fan-out and its rough cost first.

---

## 3. Delegation map

Do not reinvent what other skills already do well. The skill owns the core (detection, execution, evidence, verdict, fix loop) and delegates the deep specialist passes.

| Need | Delegate to | Then |
|------|-------------|------|
| Security depth (OWASP, STRIDE, secrets, supply chain, authz) | `cso` skill | Record its findings in the security section of the checklist |
| Root-causing any failure | `investigate` skill | No fix without a root cause; use its output in the fix loop |
| Browser QA, user-flow dogfooding, screenshots | `qa` or `browse` skill | Attach its screenshots as artifacts |
| Current dependency docs | context7, Nia | See section 4 |
| Cross-model second opinion on a tricky finding | `codex` skill (challenge mode) | Optional, for high-stakes findings |

Bring the delegated results back into the ledger and the checklist. Delegation does not move the evidence bar: a delegated pass still needs its artifact.

---

## 4. Docs-vs-code with Nia and context7

A change can compile, run, and pass the happy path while using a library wrong in a way that bites in production (a misused retry, an ignored error return, a deprecated call, a wrong default). Catch that class here.

### Method

1. From Phase 1 you have the list of nontrivial dependencies the changed code uses.
2. For each, pull the real current docs:
   - context7 for library/framework/SDK/API docs (resolve the library id, then query the docs).
   - Nia (`jarvis_search`, `nia search`, `nia sources`) for indexed docs, code, and packages.
3. For each nontrivial call into a dependency, place the doc excerpt (with its source URL) next to the code and confirm: correct arguments, error handling present, not deprecated, version matches what is installed.
4. Known-footguns sweep: for the libraries in play, check GitHub issues, changelogs, and community reports (Reddit, discussions) for known traps at the installed version. Use Nia research or web search. Record anything relevant.

### Evidence

The artifact is the doc excerpt plus the source URL, paired with the line of code, and a one-line note: agrees, or disagrees (which is a finding). A claim that "the code uses X correctly" with no doc excerpt behind it is a GAP, not a PASS.

### Spawn it as subagents

Reading docs and diffing against code is a good fit for subagents (Nia agents, general-purpose agents) so the raw doc dumps stay out of the main context. Have each return a short verdict per dependency, not the whole doc.
