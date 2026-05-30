# Last Line Of Defence report

- **Target:** <what was certified: repo, branch, commit, the change>
- **Safe target used:** <local / staging / ephemeral, named>
- **Detected project types:** <from detect_project.sh>
- **Fleet size:** <N agents, and why>
- **Run workspace:** <path to artifacts>
- **Date:** <fill at run time>

## Verdict

> **READY** / **READY WITH CAVEATS** / **NOT READY**

One line: can this serve 100% of real production traffic right now? <yes / no, and the single most important reason>

## Summary

<2-4 sentences. What was tested, the headline result, and the one thing the user must know.>

## Prod-readiness checklist

Mark each applicable item PASS (with artifact), FAIL (a finding), GAP (unverified), or N/A. Skip non-applicable items for this project type.

| Section | Item | Result | Evidence / note |
|---------|------|--------|-----------------|
| Correctness | Happy path end to end | | |
| Correctness | Edge cases | | |
| Correctness | Failure modes | | |
| Correctness | Tests exist and test (coverage + mutation) | | |
| Correctness | Concurrency / races under load | | |
| Resilience | Resume after long gap | | |
| Resilience | Idempotent on retry | | |
| Resilience | Overlap handled | | |
| Resilience | Failure alerts fire | | |
| Resilience | Graceful degradation | | |
| Scale | Handles target load | | |
| Scale | DB: N+1, indexes, pool | | |
| Scale | RLS / tenant isolation | | |
| Scale | No unbounded growth | | |
| Security | Authn / authz | | |
| Security | Injection / SSRF / IDOR / XSS / CSRF | | |
| Security | Secrets handled, runtime-verified | | |
| Security | Dependencies audited | | |
| Observability | Logs / metrics / traces / alerts | | |
| Observability | Health checks reflect real health | | |
| Failure UX | Clean user-facing errors | | |
| Data safety | Backups / recovery | | |
| Data safety | No data loss on partial failure | | |
| Data safety | PII handled | | |
| Cost | Caps and limits set | | |
| Cleanliness | No half-shipped state / dead code | | |
| Rollback | Reversible / flagged | | |

## Evidence highlights

The strongest proof points, each with a path into the run workspace.

- <claim> -> <artifact path>
- <claim> -> <artifact path>

## Open gaps (the honesty ledger)

Everything that could not be verified. A critical open gap means NOT READY.

| Gap | Why unverified | Criticality | What would close it |
|-----|----------------|-------------|---------------------|
| | | | |

## Findings (ranked, worst first)

For each: what is broken, how to reproduce, the artifact, and the suggested fix.

1. **<title>**, severity <critical/high/medium/low>
   - Repro: <steps>
   - Evidence: <artifact path>
   - Fix: <what to do>

## Fix log (if the fix loop ran)

| Finding | Root cause | Fix | Re-verified | Commit |
|---------|-----------|-----|-------------|--------|
| | | | | |

## Next action

<The single most important thing to do next. If NOT READY, the exact list of what is missing.>
