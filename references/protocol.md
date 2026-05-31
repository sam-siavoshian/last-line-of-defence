# Anti-gaming protocol

The machinery that makes a green tick mean something. All four mechanisms are required for any READY verdict. This file is the detail behind Phase 5 of SKILL.md.

## Contents

1. Evidence ledger
2. Adversarial refutation
3. Coverage and mutation testing
4. The honesty gate (gap ledger)
5. Self-audit: the rationalizations to catch

---

## 1. Evidence ledger

The ledger is the spine of the whole run. One row per claim. A claim with no artifact on disk does not count and is struck.

### What counts as an artifact

Per claim type, the artifact that proves it:

| Claim | Artifact that proves it |
|-------|-------------------------|
| "Endpoint returns 200 for valid input" | Saved `curl -i` output: the actual request and the full response with status line and headers |
| "Endpoint rejects bad input with 400" | Saved request and response showing the 400 and the error body |
| "Unit/integration test passes" | Test runner output with the test name and pass count, saved to a file |
| "Coverage is 92%" | The coverage report file (lcov, json, or the tool's summary) |
| "Tests actually test" | The mutation report showing the kill rate |
| "No race under load" | The load tool output plus logs from the run, showing N concurrent requests and zero corruption |
| "Job resumes after crash" | The log of the kill, the restart, and the final state showing exactly-once effect |
| "UI shows a clean error" | A screenshot of the error state |
| "Code uses the library correctly" | The doc excerpt (with source URL) next to the code, with the agreement noted |

### Rules

- Save artifacts to the run workspace with names that map to ledger rows, for example `art/004-login-400-badpassword.txt`.
- Write the command you ran, not a paraphrase. A reader must be able to re-run it.
- Truncating huge output is fine; note that it was truncated and keep the head and tail.
- A screenshot is an artifact. A description of a screenshot is not.
- "I reasoned that it would work" is not an artifact. Static reasoning belongs in the gap ledger as unverified, not in the pass column.

### Ledger row format

```
| # | claim | how tested | artifact | verdict | refuted? |
|---|-------|-----------|----------|---------|----------|
| 004 | POST /login rejects wrong password with 401 | curl against local | art/004-login-401.txt | PASS | survived 3/3 |
```

---

## 2. Adversarial refutation

For every PASS, independent agents try to prove it wrong. This catches the plausible-but-false claims one agent talks itself into.

### How to run it

- Spawn skeptic agents (via the Workflow tool, or the Agent tool for a few). Each is told: "Your job is to REFUTE this claim. Find the input, the timing, the state, or the environment where it breaks. Default to refuted=true if you are not certain it holds."
- For ordinary claims, 1 skeptic. For high-risk claims (auth, money, data integrity, concurrency), 3 to 5 skeptics, and prefer giving each a distinct lens (correctness, security, does-it-reproduce, edge values, concurrency) rather than five identical ones.
- A claim survives only if the majority of skeptics cannot break it. If the majority refute it, the claim flips to FAIL and becomes a finding.

### The refute prompt shape

```
Claim: <the exact pass claim>
Evidence offered: <path to artifact>
Try to break it. Consider: empty input, max-length input, unicode, negatives,
concurrent callers, the dependency being down, a slow network, a replayed request,
a different timezone, a cold cache, a second run. Produce the input/steps that
break it, or state honestly that you could not.
```

### Why default-to-disbelief

If skeptics default to "looks fine," they rubber-stamp. The bar is: the claim is guilty until the evidence makes refutation fail. This is the same instinct as the prod-readiness rule "if anything is unverified, say so."

---

## 3. Coverage and mutation testing

Coverage tells you what code ran. Mutation testing tells you whether the tests would notice if the code were wrong. Both are needed. High coverage with empty assertions is the most common way a suite lies.

### Coverage tools by language

- JS/TS: `vitest --coverage` or `c8`, or `jest --coverage`. With Bun: `bun test --coverage`.
- Python: `coverage run -m pytest && coverage report` (or `pytest --cov`).
- Go: `go test -cover ./...` and `go test -coverprofile`.
- Rust: `cargo llvm-cov` or `cargo tarpaulin`.

Record the real number and the report file. Do not invent a number. Low coverage on the changed lines is itself a finding.

### Mutation tools by language

- JS/TS: StrykerJS (`stryker run`).
- Python: `mutmut run` or `cosmic-ray`.
- Go: `go-mutesting`.
- Rust: `cargo-mutants`.

Mutation testing changes the code (flips a `<` to `<=`, removes a line, negates a condition) and re-runs the tests. If the tests still pass, that mutant "survived," which means the tests would not catch that bug. Aim to kill mutants on the changed code. Surviving mutants on critical paths are findings: the test is asserting nothing useful.

If a full mutation run is too slow for the whole repo, scope it to the changed files. Note the scope in the ledger. Do not silently skip it.

### When a tool is missing

If the project has no test framework or no mutation tool, that is a gap, not a pass. Install what is reasonable for the stack, or write the tests with a framework, and record what you did. Never report "tests pass" when there are no tests.

### Coverage and mutation are not enough

Coverage says the code ran. Mutation says the tests would notice a change. Neither tells you whether the tests look like production or assert real outcomes, and neither is a test count. Audit test quality directly: production-shaped inputs, assertion strength, flakiness, and mock honesty. See `test-quality.md`. A test count is never evidence of quality.

---

## 4. The honesty gate (gap ledger)

The gap ledger is the list of everything that could not be verified, with the reason. It is the most important section of the report, because it is where theater hides.

### Format

```
| gap | why unverified | criticality | what would close it |
|-----|----------------|-------------|---------------------|
| Stripe webhook signature path | no test Stripe account wired | CRITICAL | a Stripe test-mode key + a replayed webhook |
| Behavior at 10k concurrent | load tool capped at 500 locally | NON-CRITICAL | a staging load test at target scale |
```

### Criticality

- CRITICAL: touches money, auth, data integrity, security, or a documented core flow. A critical open gap forces NOT READY.
- NON-CRITICAL: a nice-to-have path, a rare edge, or something the user has explicitly accepted. May allow READY WITH CAVEATS.

### The gate

The verdict logic is mechanical, not a vibe:

- Any critical checklist item failing -> NOT READY.
- Any critical gap open -> NOT READY.
- Only non-critical gaps, each listed and accepted -> READY WITH CAVEATS.
- Everything critical passes with evidence and no critical gap -> READY.

Never round a NOT READY up to READY because it is "probably fine" or because time is short. Time is not a factor here.

---

## 5. Self-audit: the rationalizations to catch

Before writing the verdict, re-read the run and check for these. Each one is a tell that the run drifted toward theater:

- A pass row with an empty or vague artifact path.
- "Tested" used where "read the code and it looks right" actually happened.
- A test that was written and then never run.
- Coverage reported without the report file saved.
- A mutation step skipped "to save time."
- A skeptic pass that was assumed rather than spawned.
- A flaky test marked PASS on the run where it happened to go green.
- A whole category (concurrency, failure modes, security) skipped because the happy path worked.

If any of these are present, fix them before the verdict. The verdict is only as honest as the weakest row in the ledger.
