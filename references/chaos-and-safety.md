# Chaos and safety

Active fault injection proves resilience instead of assuming it. But it is dangerous against the wrong target. Read this before any chaos or destructive test. This is the detail behind the SAFE TARGET step and the chaos parts of Phase 4.

## Contents

1. The production-safety boundary (read first)
2. The fault-injection catalog
3. What correct behavior looks like

---

## 1. The production-safety boundary

Never run destructive or chaos tests against production. Never. This is an iron law.

### Detect production before touching anything

Treat a target as production (and refuse) if any of these are true:

- The URL or host is a known prod domain, or anything you are not certain is non-prod.
- The database host, name, or connection string points at prod, or contains real customer data.
- `NODE_ENV=production`, `ENV=prod`, or equivalent.
- The credentials are live keys (Stripe `sk_live_`, real cloud creds, real OAuth secrets) rather than test keys.
- You cannot positively confirm the target is local, staging, or ephemeral.

If you cannot prove a target is safe, it is not safe. STOP and ask the user for a local or staging target, or for explicit confirmation with a named non-prod target.

### Safe targets, in order of preference

1. A local instance (localhost, a dev container, a fresh checkout).
2. An ephemeral instance you spin up and tear down (test database, throwaway container).
3. A staging environment the user names and confirms is safe to break.

### Before destructive moves

- Snapshot or use a disposable copy of any data you might corrupt. Never run a destructive test against the only copy of data.
- Dry-run first where the tool supports it.
- For anything irreversible, confirm the target once more in the log before acting.

### Reads vs writes

Read-only probes (a GET, a health check, reading logs) are low risk even against staging. Writes, deletes, schema changes, and resource exhaustion are destructive and get the full safe-target treatment.

---

## 2. The fault-injection catalog

Inject these against the safe target and observe. Each one writes an artifact (the injection command, the logs, the final state).

### Process and lifecycle

- **Kill mid-write.** Kill the process while it is partway through a multi-step write or a job. Restart. Confirm no half-written state, no corruption, correct resume.
- **Restart after a long gap.** Stop a worker, wait, restart (or simulate the clock moving hours forward). Confirm it resumes correctly and does not stall or re-do completed work. This is the "server failed and came back 2 hours later" case.
- **Overlap.** Start a second run while the first is still going. Confirm no double-processing and no corruption.
- **Graceful shutdown.** Send SIGTERM mid-request. Confirm in-flight work drains or fails cleanly, nothing is left half-done.

### Dependencies

- **Dependency down.** Point the code at a dead port or block the dependency (firewall rule, mock that refuses). Confirm a clean error, a retry with backoff, or graceful degradation, not a crash or a hang.
- **Slow dependency.** Inject latency (a proxy that delays, `tc` netem, a sleep in a mock). Confirm timeouts fire and the system stays responsive.
- **Rate limited.** Make the dependency return 429s. Confirm backoff and no tight retry loop.
- **Malformed response.** Return garbage, truncated JSON, an unexpected shape. Confirm it is handled, not assumed-valid.

### Resource and environment

- **Disk full / quota hit.** Simulate a write failure. Confirm a clean error, not silent data loss.
- **Memory pressure.** Push toward the cap. Confirm bounds hold and there is no OOM on a realistic input.
- **Clock skew / timezone.** Run with a shifted clock and a non-UTC timezone. Confirm no off-by-one-day, no expired-token false positives.
- **Network partition / blip.** Drop the connection mid-request. Confirm reconnect or clean failure.

### Input

- **Fuzz.** Throw malformed, oversized, and adversarial input at every entry point. Confirm no crash, no injection, clean rejection.
- **Duplicate delivery.** Replay the same message, request, or webhook twice. Confirm idempotency.

---

## 3. What correct behavior looks like

A resilience test passes only if the behavior is one of:

- The operation succeeds despite the fault (retry, failover, degradation worked).
- The operation fails cleanly: a clear error, no corruption, no data loss, no silent drop, and the failure is observable in logs or alerts.

It fails if any of:

- A crash, hang, or unhandled exception that takes down more than the failing request.
- Corrupted, half-written, or doubled data.
- A silent drop (the work just disappears with no error and no alert).
- A retry storm or tight loop.
- A leaked stack trace or internal detail to the user.

Record the injection, the observed behavior, and the verdict in the ledger. A resilience claim with no injection artifact behind it is a GAP, not a PASS.
