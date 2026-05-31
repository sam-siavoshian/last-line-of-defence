# Evidence ledger

The spine of the run. Open this at the start and add a row for every claim, from the first test to the last. A claim with no artifact on disk does not count: strike it or move it to the gap ledger.

## Fleet sizing log

- Risk factors present: <list>
- Tier: <trivial / standard / high / critical infra>
- Scaled to <N> agents because <reason>.
- Anything bounded (top-N, sampled, capped): <state it here so it is not silently skimped>

## Claims

| # | claim | how tested (exact command) | artifact path | verdict | refuted? |
|---|-------|----------------------------|---------------|---------|----------|
| 001 | | | | PASS / FAIL / GAP | survived N/N or refuted |
| 002 | | | | | |
| 003 | | | | | |

## Coverage and mutation

- Coverage on changed lines: <%>, report: <path>
- Mutation kill rate on changed lines: <%>, report: <path>
- Surviving mutants (each is a finding): <list or none>

## Test quality (count is not a score)

Classify the tests on each critical path. The number of passing tests is not evidence.

| critical path | tests reviewed | STRONG / WEAK / FAKE | why | flaky over N runs? |
|---------------|----------------|----------------------|-----|--------------------|
| | | | | |

- Flakiness loop: ran <which tests> <N>x, randomized order, result: <deterministic / flaked X of N>.
- Property / fuzz: <what was generated, which invariant held or broke>.
- Weak or fake tests found: <list>. Rewritten to production shape: <commits>.

## Gap ledger

Everything that could not be verified, with the reason and criticality. This feeds the report.

| gap | why unverified | criticality | what would close it |
|-----|----------------|-------------|---------------------|
| | | | |

## Self-audit (run before the verdict)

Check each. Any "yes" must be fixed before the verdict.

- [ ] Any PASS row with an empty or vague artifact path?
- [ ] Any "tested" that was actually "read the code"?
- [ ] Any test written but never run?
- [ ] Coverage claimed without the report saved?
- [ ] Mutation step skipped to save time?
- [ ] Any skeptic pass assumed rather than actually spawned?
- [ ] Any flaky test marked PASS on a lucky green?
- [ ] Any whole category (concurrency, failure modes, security) skipped because the happy path worked?
- [ ] Did I report a test COUNT as if it were a quality signal? (count is not a score)
- [ ] Any test on a critical path that asserts nothing real, only checks a mock, or silently skips when creds are missing?
- [ ] Did I actually run the flakiness loop, or assume determinism?
