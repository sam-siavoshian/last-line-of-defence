# Playbook: background jobs, data, and ML

For crons, queues, workers, data pipelines, and training/inference jobs. This is the resilience-critical playbook. A job that fails silently at 3am and loses data is the exact thing this skill exists to catch. Run the shared machinery (`protocol.md`, `chaos-and-safety.md`, `prod-readiness.md`) too.

## Map first

Identify the trigger (schedule, queue message, manual), the work it does, the state it reads and writes, the downstream effects (emails, charges, writes), and how a failure is currently surfaced (or not).

## The resilience drills (all required for jobs/workers/crons)

Run each against a safe target and save the logs of the injection and the final state.

- **Resume after a long gap.** Stop the worker, wait (or move the clock forward hours), restart. Confirm it resumes correctly, does not stall, does not re-do completed work, and does not skip pending work. This is the "server failed and came back 2 hours later" case from the prod-readiness rules.
- **Idempotency on retry.** Process the same unit twice. Confirm no double-charge, no double-send, no double-write. If there is no dedup key or no idempotent write, that is a critical finding.
- **Overlap.** Start a new run while the previous run is still going. Confirm no corruption and no double-processing. Check for a lock or a single-flight guard.
- **Crash mid-write.** Kill the process partway through a multi-step write. Restart. Confirm no half-written state.
- **Poison message.** Feed a message that always fails. Confirm it does not block the queue forever, that it goes to a dead-letter path or is retried with a cap, and that it alerts.
- **Failure is loud.** Force a failure. Confirm an alert or an error log fires. A job that fails silently is a critical finding.
- **Backpressure.** Flood the queue. Confirm bounded concurrency, no unbounded memory growth, no OOM.

## Cron specifics

- The schedule is correct (verify the cron expression against the intended time and timezone).
- A missed run (downtime over a scheduled tick) is handled per intent: caught up or safely skipped, not silently lost.
- The job does not assume it runs exactly on time or exactly once without a guard.

## Data pipeline specifics

- Input validation and schema-drift handling: a new or missing column does not silently corrupt output.
- Partial batch failure: one bad record does not fail or silently drop the whole batch. Confirm the policy (quarantine, skip-and-log, fail-fast) matches intent.
- Checkpointing and resume: a pipeline killed mid-run resumes from the last checkpoint, not from zero and not with duplicates.
- Exactly-once vs at-least-once: know which the pipeline claims and test that the writes match it.
- Data-quality assertions: row counts, null rates, ranges, and key uniqueness checked, not assumed.

## ML/training specifics

- Reproducibility: a fixed seed gives the same result. Record the seed.
- Data leakage: the eval set is not contaminated by training data. Check the split.
- Metric sanity: the reported metric is computed on held-out data and is not suspiciously perfect (a sign of leakage or a bug).
- NaN/inf guards: loss and gradients are checked; a NaN does not silently poison a checkpoint.
- Resource ceilings: confirm the job fits the target memory. On the Mac mini (16 GB unified), a model that swap-thrashes drops to a fraction of throughput and a job that should take hours takes days. Test at the real batch size on the real box, or record the ceiling as a gap. For models above the box's ceiling, the playbook is to test on the right hardware (a rented GPU or the Spark box), not to assume it fits.
- Checkpoint resume: a training run killed and restarted continues from the last checkpoint with correct optimizer state.

## Patterns to verify exist

Saam's long-running jobs use a heartbeat file (touched every interval so staleness is detectable) and a sentinel pattern (`.done` / `.failed` files for completion detection). If the job under test is one of these, verify the heartbeat actually updates and the sentinels actually fire on success and failure. If a long-running job has neither, that is an observability finding.

## Delegate

- Root cause of any failure: the `investigate` skill.
- Security of the job (secrets at runtime, especially for a Cloud Run job where the secret must be deployed and actually readable at runtime): the `cso` skill, then verify the runtime read yourself.

## Durable tests to leave behind

Unit tests for the work function, an idempotency test (process twice, assert single effect), a resume test (interrupt and restart, assert correct continuation), and a failure-alerting test. These are the tests that catch the 3am regression.
