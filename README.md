# last-line-of-defence

The final check before your code meets real users. It runs the tests, tries to break the thing, and refuses to report a pass it cannot prove.

Most "tests pass" claims are theater: a green tick with nothing behind it. This skill is built to make that impossible. Every PASS has to point at a real artifact on disk, independent agents try to refute it, and anything that could not be verified is listed out loud. The verdict is mechanical, not a vibe.

It is a skill for [Claude Code](https://claude.com/claude-code).

## The problem

"I ran 300 tests, all green" is worth nothing if the tests assert nothing, never ran the failure paths, or were never actually executed. Coverage numbers lie. Happy-path checks pass while the money path corrupts data under load. The usual failure is not too few tests, it is tests that look like work and prove nothing.

last-line-of-defence treats every change like it controls a missile or an aircraft. Time and token cost are not the constraint. Shipping something broken with a checkmark on it is the only outcome it is built to prevent.

## Install

Clone it into your Claude Code skills directory:

```bash
git clone https://github.com/sam-siavoshian/last-line-of-defence \
  ~/.claude/skills/last-line-of-defence
```

Then, in Claude Code:

```
/last-line-of-defence
```

It also triggers on "battle test this", "torture test", and "prove it ships", and offers itself when you ask "is this prod ready".

## What a run produces

- A durable test suite committed into your repo, so the tests keep running in CI.
- A `REPORT.md` with a one-line verdict: READY, READY WITH CAVEATS, or NOT READY.
- An evidence ledger: every claim, the exact command behind it, and the artifact that proves it.
- A gap ledger: everything that could not be verified, and why.
- Optionally, a fix-then-reverify loop that repairs findings with atomic commits.

Throwaway probes (one-off curls, scratch scripts) are deleted. Real tests stay.

## The five gates

A pass has to clear all five before the verdict can be READY:

1. **Evidence ledger.** Every PASS links to a saved artifact: the curl request and response, the test output, the coverage report, a screenshot. No file on disk, no pass.
2. **Adversarial verifiers.** Independent agents, told to disbelieve, try to break each pass. It survives only if the majority cannot.
3. **Coverage plus mutation.** Mutation testing flips the code and checks that the tests notice. It proves the tests actually test, instead of trusting a coverage percentage.
4. **Test reality.** It reads the tests, not the count. A test that asserts nothing, only checks a mock, or silently skips is a finding. Weak and fake tests get rewritten to look like production: real data, real assertions, deterministic across repeated runs. 200 green tests prove nothing if they test nothing.
5. **Honest gap ledger.** Anything unverified is written down. A critical gap left open forces NOT READY. The skill cannot round "probably fine" up to "ready".

## Adaptive playbooks

It detects what the project actually is and runs only the playbook that fits. A web app gets no library-contract tests. A library gets no browser QA.

| Type | Covers |
|------|--------|
| web + API | routes, status codes, auth, validation, RLS, N+1, concurrency, error UX |
| background jobs + data/ML | resume-after-crash, idempotency, overlap, poison messages, pipeline checkpoints, training reproducibility |
| CLI / lib / MCP | exit codes, stream behavior, semver, packaged artifact, MCP tool injection surface |
| mobile + desktop | release-build behavior, offline, permissions, Electron IPC security |
| hardware | Raspberry Pi, boards, IoT, AR, sensors: device-in-the-loop, power-loss, reconnect, physical-safety rules |

Detection is a single script, so it is fast and a monorepo can match several types at once.

## How it runs

Eight phases, tracked so nothing is silently dropped:

1. Frame and make it safe (scope the change, pick a safe target, never production).
2. Detect the project type and map the surface.
3. Size the agent fleet to the change's risk.
4. Build and smoke-test from clean.
5. Run the playbook: real execution, concurrency, load, fault injection.
6. Anti-gaming pass: coverage, mutation, adversarial refutation.
7. Verdict against a full production-readiness checklist.
8. Fix loop, if you want it, then an honest summary.

The fan-out scales with risk. A pure utility gets a few agents. An auth or payments change gets many, plus chaos.

## Safety

- **Never tests against production.** Destructive and chaos tests run only against local, staging, or ephemeral targets. It refuses anything that looks like prod and asks for a safe target first.
- **Never pushes.** Fixes land as small atomic commits on a working branch. Pushing is your call.
- **Stops at three strikes.** If a fix will not hold after three honest tries, it stops and explains why, instead of spinning.

## Companion skills (optional)

It hands the deep specialist passes to those skills when they are installed, and covers the basics inline when they are not:

- security depth to a security-audit skill,
- root-causing to a debugging skill,
- browser QA to a QA skill,
- current dependency docs to Nia and context7, to catch code that uses a library the wrong way.

## What it does not do

- It does not promise a clean bill of health it cannot back with evidence. A NOT READY with a clear gap list is a normal, correct outcome.
- It is not a substitute for a human reading the diff. It is the layer that catches what reading misses.
- It does not push, deploy, or touch production.

## License

MIT. See [LICENSE](LICENSE).
