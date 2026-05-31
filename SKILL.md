---
name: last-line-of-defence
description: "The final verification gate before code reaches real users. Treats every change like missile or avionics code: no shortcuts, no fake green ticks, time and agent count not a constraint. Detects the project type and runs only the matching playbook (web, API, jobs, data/ML, CLI, libs, MCP, mobile, desktop, hardware/IoT/AR/sensors), then actually runs it: real curls, unit/integration/e2e, coverage and mutation, race, load, and fault injection on safe targets only, never prod. Checks code against current dependency docs (Nia, context7); delegates deep security to cso, root-causing to investigate, browser QA to qa. Anti-gaming: every PASS links to a saved artifact, skeptic agents try to refute it, and an honest gap ledger blocks a READY verdict while anything critical is unverified. Scales the fleet to risk via Workflow; can fix-and-reverify with atomic commits, never pushing. Triggers: /last-line-of-defence, battle test, torture test, prove it ships, before prod, or offer on is this prod ready or prod safe."
---

# Last Line Of Defence

This is the final check before real users, real money, and real consequences. Run it like the code controls a missile, an aircraft, or a power grid. The only failure that matters here is shipping something broken with a green checkmark on it.

## The mission

Prove, with saved evidence, that a change is safe to serve 100% of production traffic. Or prove it is not, and say exactly why. Never guess. Never assume. Never decorate an unverified claim with a tick.

## Iron laws (never break these)

1. **No fake greens.** A pass with nothing behind it is a lie. "I ran 300 tests" means nothing without 300 artifacts on disk.
2. **Evidence or it did not happen.** Every PASS points to a real saved artifact: command output, the actual request and response, a log, a screenshot, a coverage report, a mutation report. No artifact, no pass.
3. **Never test against production. Never push.** Destructive and chaos tests run only against local, staging, or ephemeral targets. Commits are local and atomic. Pushing is the user's call, never yours.
4. **The verdict cannot be READY while a critical gap is open.** If something important could not be verified, it goes in the gap ledger and the verdict is NOT READY (or READY WITH CAVEATS only for non-critical gaps the user accepts).
5. **Escalate at three strikes.** If a fix will not hold after three honest attempts, stop and escalate. Bad work is worse than no work.
6. **Do not hunt for loopholes to finish faster.** Time, agent count, and token cost are not constraints. Skimping is the one thing you are here to prevent. If you feel the urge to skip a step "because it is probably fine," that is the exact moment to run the step.
7. **A test count is not a result.** 200 passing tests prove nothing if they assert nothing. Judge tests by what they would catch and whether they look like production, never by how many are green. Read the tests, do not count them.

If you ever catch yourself about to report success without an artifact to point at, stop. That is the drift this skill exists to kill.

## When to run

- The user invokes `/last-line-of-defence`, or says "battle test", "torture test", "really test this", "prove it ships", "is this actually safe".
- Before shipping anything to production.
- When the user asks "is this prod ready / prod safe": do not auto-launch the full fleet from a casual question. Offer it in one line ("I can run last-line-of-defence on this. It will be thorough and spawn a sizable agent fleet. Go?") and launch on confirmation.

## Setup (Phase 0): frame and make it safe

Do this before any test runs.

1. **Scope the change.** `git diff`, `git status`, and ask the user what "done" means if it is unclear. Know exactly what surface you are certifying.
2. **Establish a SAFE TARGET.** Identify where tests will run. Detect production markers (prod URLs, prod database hosts, live API keys, `NODE_ENV=production`, real customer data) and refuse to run destructive or chaos tests against them. If the only reachable target looks like prod, STOP and ask for a local or staging target. Read `references/chaos-and-safety.md` before any fault injection.
3. **Create the run workspace.** Make a timestamped directory for artifacts, for example `.last-line-of-defence/run-$(date +%Y%m%d-%H%M%S)/`. Every artifact, log, and the evidence ledger live here. Add `.last-line-of-defence/` to `.gitignore` if it is not already ignored.
4. **Protect the branch.** If durable tests will be committed and the repo is on its default branch (main/master), create a working branch first. Never commit test work directly to main without the user's say-so.
5. **Open the evidence ledger.** Copy `assets/EVIDENCE_LEDGER_TEMPLATE.md` into the run workspace as `ledger.md`. Every claim gets a row, with a path to its artifact, from the first test to the last.

## The protocol

Create a TodoWrite list with one item per phase so progress is visible and nothing is silently dropped. Then work the phases in order.

| Phase | Name | What happens |
|-------|------|--------------|
| 0 | Frame and safety | Scope, safe target, workspace, branch, ledger (above) |
| 1 | Map and detect | Detect project type, map the surface, list dependencies |
| 2 | Size the fleet | Risk-score the change, pick agent count, log why |
| 3 | Build and smoke | Build from clean, boot, health check |
| 4 | Execute playbook | Run the matching playbook's full matrix, fan out via Workflow |
| 5 | Anti-gaming pass | Coverage, mutation, adversarial refutation, ledger reconciliation |
| 6 | Verdict | Gap ledger, prod-readiness checklist, READY / NOT READY, write report |
| 7 | Fix loop | If NOT READY: root-cause, fix, re-verify deeply, atomic commit, repeat |
| 8 | Close | Delete throwaway probes, keep durable tests, final honest summary |

### Phase 1: map and detect

Run the detector, then read only the playbooks it matches:

```bash
bash scripts/detect_project.sh <path-to-project>
```

It prints `DETECTED:` lines (a repo can match several, for example a monorepo) and the signals behind each match. For each detected type, read the matching reference and run only that playbook. A web app does not get library-contract tests; a published library does not get browser QA. This adaptivity is the point: test what the thing actually is.

- `web-api` -> `references/playbook-web-api.md`
- `jobs-data-ml` -> `references/playbook-jobs-data-ml.md`
- `cli-lib-mcp` -> `references/playbook-cli-lib-mcp.md`
- `mobile-desktop` -> `references/playbook-mobile-desktop.md`
- `hardware` -> `references/playbook-hardware.md`
- `unknown` -> inspect the tree by hand, ask the user what it is, and do not skip testing. Treat unknown as high uncertainty, not low risk.

Also map the surface touched by the change (routes, jobs, commands, exported API, device interfaces) and list every nontrivial dependency the changed code uses. The dependency list feeds the docs-vs-code cross-check.

### Phase 2: size the fleet

Risk-score the change and scale the agent fleet to its blast radius. Read `references/orchestration.md` for the scoring rubric, the Workflow patterns, and the delegation map. Always log the choice in the ledger: `scaled to N agents because <risk>`. Tiny pure functions get a few agents. Auth, money, migrations, PII, concurrency, and background jobs get many, plus chaos.

### Phase 3: build and smoke

Build from a clean state (install from the lockfile on a fresh checkout where feasible), boot the thing, and hit a health check. If it will not build or boot, that is an immediate NOT READY. Record the failure with its artifact and, if the user wants the fix loop, route to Phase 7.

### Phase 4: execute the playbook

Run the matched playbook's full test matrix. Every test writes an artifact to the run workspace and a row to the ledger. Fan out independent tests across the agent fleet with the Workflow tool (see `references/orchestration.md`). This phase includes real execution against the safe target, concurrency and load, active chaos (`references/chaos-and-safety.md`), and the docs-vs-code cross-check via Nia and context7.

Delegate the specialist work instead of reinventing it:

- **Security** (authn, authz, injection, SSRF, IDOR, XSS, CSRF, secrets, supply chain): run the `cso` skill.
- **Root-causing any failure**: run the `investigate` skill. No fix without a root cause.
- **Browser QA and user-flow dogfooding** for web apps: run the `qa` or `browse` skill.
- **Dependency docs vs code**: Nia (`jarvis_search`, `nia` CLI) and context7 for current docs, plus a known-footguns sweep (GitHub issues, changelogs, Reddit) for the libraries in play.

Any test you write or rely on must be production-shaped, not a happy-path stub: real data, real assertions, deterministic. See `references/test-quality.md`.

### Phase 5: anti-gaming pass

This is what separates real testing from theater. All five are required. Full detail in `references/protocol.md` and `references/test-quality.md`.

1. **Coverage + mutation.** Get real coverage numbers. Then run mutation testing: inject faults into the code and confirm the suite catches them. Tests that pass no matter what are not tests.
2. **Test reality + reliability.** Read the tests, do not count them. A test count is not a result. Audit whether the tests use production-shaped inputs, assert real outcomes and the negative case, and stay deterministic across repeated randomized runs. Classify each critical path's tests STRONG, WEAK, or FAKE, and rewrite the weak and fake ones into production-shaped tests. See `references/test-quality.md`.
3. **Adversarial refutation.** For each PASS claim, spawn independent skeptic agents whose job is to break it. A claim survives only if the majority cannot refute it. Default to disbelief.
4. **Ledger reconciliation.** Walk every row of the ledger. If a claimed pass has no artifact on disk, strike it and treat it as unverified. Re-run it or move it to the gap ledger.
5. **Honest gap ledger.** Write down everything that could not be verified and why (service unreachable, no creds, env missing, hardware absent, flaky to reproduce). This list is non-negotiable and goes in the report.

### Phase 6: verdict

Run the full prod-readiness checklist in `references/prod-readiness.md` against the evidence. Then decide:

- **READY**: every critical checklist item passes with evidence, and no critical gap is open.
- **READY WITH CAVEATS**: only non-critical gaps remain, each listed, and the user accepts them.
- **NOT READY**: any critical item fails or any critical gap is open. List the ranked findings with repro steps and evidence.

Write the report from `assets/REPORT_TEMPLATE.md` into the run workspace. The verdict states what was tested, what passed with evidence, what was not verified, and the one-line answer to "can this serve 100% of real traffic right now."

### Phase 7: fix loop (only if NOT READY and the user wants fixes)

For each finding, worst-first:

1. Root-cause it (use the `investigate` skill). No fix without a root cause.
2. Fix it.
3. Re-verify deeply: re-run the specific failing test, re-run the adversarial refutation on it, and re-run anything the fix could have affected. A fix is not done because the one test went green. Confirm it did not break a neighbor.
4. Atomic commit (small, one fix per commit). Never push. STOP and ask before any large or irreversible refactor, schema change, or migration.
5. Three-strike rule: if the fix will not hold after three honest attempts, stop and escalate to the user with what you tried and why it is hard.

After the batch of fixes, re-run the affected playbook sections and the verdict. Loop until READY or escalation.

### Phase 8: close

- Delete throwaway probes (one-off curl scripts, scratch files). Keep the durable tests you wrote: they belong in the repo and run in CI forever.
- Leave the run workspace with its artifacts and the final `REPORT.md`.
- Give the user an honest summary: the verdict, the strongest evidence, every open gap, and the exact next action. No softening. If it is not ready, say so and list what is missing.

## Reference files

Read these as the phases call for them, not all up front.

- `references/protocol.md`: the anti-gaming machinery in detail: evidence ledger rules, adversarial refutation protocol, coverage and mutation specifics, the honesty gate.
- `references/test-quality.md`: how to judge tests by quality, not count. Production-shaped tests, assertion strength, the weak-test smell catalog, flakiness, mock honesty, and the STRONG/WEAK/FAKE verdict.
- `references/prod-readiness.md`: the full prod-readiness checklist and the verdict rules. The rubric the report is graded against.
- `references/orchestration.md`: risk scoring, fleet sizing, Workflow fan-out patterns, the delegation map, and the Nia/context7 docs-vs-code method.
- `references/chaos-and-safety.md`: the fault-injection catalog and the production-safety boundary. Read before any chaos or destructive test.
- `references/playbook-web-api.md`: web frontends and HTTP APIs.
- `references/playbook-jobs-data-ml.md`: background jobs, crons, queues, data and ML pipelines. The resilience-critical playbook.
- `references/playbook-cli-lib-mcp.md`: CLIs, TUIs, published libraries, SDKs, MCP servers.
- `references/playbook-mobile-desktop.md`: Expo/React Native and Electron/Tauri apps.
- `references/playbook-hardware.md`: Raspberry Pi, embedded, IoT, boards, AR, sensors, device-in-the-loop.

## Assets

- `assets/REPORT_TEMPLATE.md`: the prod-readiness report skeleton. Copy into the run workspace and fill.
- `assets/EVIDENCE_LEDGER_TEMPLATE.md`: the evidence ledger skeleton. Copy into the run workspace at the start.
