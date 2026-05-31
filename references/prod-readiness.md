# Prod-readiness checklist and verdict

The rubric the report is graded against. Walk every section. Each item names what to check, what evidence proves it, and whether it is critical. A critical item without passing evidence forces NOT READY.

This checklist is adaptive: skip items that do not apply to the detected project type (a CLI has no RLS; a pure library has no background jobs). Skipping a non-applicable item is fine. Skipping an applicable item is a gap.

## How to grade each item

For every applicable item, mark one of:

- PASS: verified with a saved artifact.
- FAIL: verified to be broken, with a saved artifact. This is a finding.
- GAP: could not verify. Goes in the gap ledger with a criticality.

Never mark PASS without an artifact. "Looks fine" is a GAP, not a PASS.

---

## Correctness and testing  (critical)

- The happy path works end to end against a real (safe) target, not a mock. Evidence: real run output.
- Edge cases handled: empty, null, max length, unicode, negative, zero, boundary values. Evidence: tests or curls per case.
- Failure modes handled: third-party API down, rate-limited, timeout, malformed response, partial failure. Evidence: fault-injection runs (see chaos-and-safety.md).
- Tests exist and actually test (coverage + mutation). Evidence: coverage report + mutation kill rate.
- Concurrency and race conditions tested under real parallel load, not single-user happy path. Evidence: load run output + logs showing no corruption. This is critical wherever shared state exists.
- Tests are real, not count theater: production-shaped inputs, assert real outcomes and the negative case, deterministic across repeated randomized runs, honest mocking. A test count is not evidence. Evidence: test-quality audit (see test-quality.md), with STRONG/WEAK/FAKE per critical path.

## Resilience and background jobs  (critical where jobs/crons/workers exist)

- If a server fails and comes back hours later: the task resumes correctly, does not stall, does not silently drop. Evidence: kill-and-restart run.
- Idempotent on retry: running the same unit twice does not double-charge, double-send, or double-write. Evidence: duplicate-delivery run.
- Overlap handled: a new run starting while the previous is still going does not corrupt state. Evidence: overlap run.
- Failure alerts fire: a failed job is observable, not silent. Evidence: the alert/log on a forced failure.
- Graceful degradation: if a non-critical subsystem dies, the core product still works. Evidence: subsystem-down run.

## Scale and performance  (critical for user-facing paths)

- Handles expected load with headroom. Evidence: load test at or above target concurrency.
- Database: N+1 queries checked, indexes present for the query patterns, connection pool sized. Evidence: query logs / EXPLAIN / pool config.
- Row Level Security verified where multi-tenant data exists: a user cannot read or write another tenant's rows. Evidence: a cross-tenant access attempt that is denied. Critical.
- No unbounded queue, cache, loop, or recursion that can exhaust memory. Evidence: the bound, or a soak run.

## Security  (critical)

Delegate the depth to the `cso` skill, then record its findings here.

- Authn and authz on every protected route and action. Evidence: an unauthenticated and a wrong-user attempt, both denied.
- Injection (SQL, command, template), SSRF, IDOR, XSS, CSRF surface checked. Evidence: cso run.
- Secrets: none hardcoded, env validated at boot, prod and staging isolated. For a cloud job, the secret is actually deployed and works at runtime, verified not assumed. Evidence: boot-time validation + a runtime read.
- Dependencies / supply chain: new packages audited, lockfile clean, no known critical CVEs. Evidence: audit output.

## Observability  (critical for anything long-running)

- Logs, metrics, traces, and alerts wired so the thing can be debugged at 3am without shelling into a box. Evidence: a sample of the structured logs from a real run.
- Health checks reflect real health (a dependency being down makes readiness fail), not just "process is up." Evidence: health endpoint with a dependency forced down.

## User-facing failure UX  (critical for user-facing apps)

- On failure the user sees a clear, recoverable message. No stack trace, no leaked internals, no raw 500. Evidence: a screenshot or response body of a forced failure.

## Data safety  (critical where data is written)

- Backups or recovery path exist for the data this touches. Evidence: the mechanism.
- Idempotent on retry, no data loss on partial failure. Evidence: partial-failure run.
- PII handled correctly: not logged in the clear, access-controlled. Evidence: a log sample + the access control.

## Cost and resources

- Memory and CPU caps set. No runaway cost path. Evidence: the limits + a cost-sensitive path check.
- Anything that could be cheaper without losing correctness, noted.

## Cleanliness  (critical for the change itself)

- No half-shipped state, no dead code, no debug prints, no commented-out blocks left behind. Feature flags gated cleanly. Old code paths removed. Evidence: the diff.

## Rollback

- Can this be reverted safely? DB migrations reversible or expand-contract? Feature-flagged where appropriate? Evidence: the rollback path described and, where possible, exercised.

---

## The final question

State the one-line answer plainly: can this serve 100% of real production traffic right now?

- If yes: READY, with the evidence behind it.
- If only minor accepted gaps remain: READY WITH CAVEATS, gaps listed.
- If not: NOT READY, with the exact list of what is missing or broken, ranked worst-first, each with a repro and an artifact.

Do not soften a NOT READY. The user ships to real users daily and needs the truth, not comfort.
