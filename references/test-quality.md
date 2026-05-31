# Test quality and reality

The hardest lie to catch is "200 tests pass." Pass at what? A test that asserts nothing, or asserts `true == true`, is worse than no test: it is a green light wired to nothing. This file is how the skill judges whether tests are real, hard, and reliable, instead of counting them.

This is the fifth gate of the anti-gaming pass (Phase 5). Read it alongside `protocol.md` section 3 (coverage and mutation). Coverage says the code ran. Mutation says the tests would notice a change. This file says the tests look like production and assert real outcomes. All three are needed. None of them is a test count.

## Contents

1. The first rule: count is not a score
2. Production-shaped tests
3. Assertion strength
4. The weak-test smell catalog
5. Flakiness and reliability
6. Heaviness: volume, property, fuzz
7. Mock honesty
8. How to audit a suite
9. The test-quality verdict
10. Good vs fake: concrete examples

---

## 1. The first rule: count is not a score

- Never report "N tests pass" as evidence of quality. Strike the number from the ledger as a quality signal. It is a fact about the suite's size, not its worth.
- A suite is worth what it would catch, not how many files it has. Ten production-shaped tests beat 300 stubs.
- The three questions that decide a test's worth: does it assert a real outcome? would it fail if the behavior actually broke? does its input and shape look like production?
- If the only thing you can say about the tests is how many are green, you have not audited them. Read them.

## 2. Production-shaped tests

Tests must model how prod actually looks, not toy inputs.

- **Real data shapes.** Use the actual record structure and real field values, including the messy ones prod sees: unicode names, trailing whitespace, empty strings, huge strings, emoji, nulls, timezones. Not `{ foo: "bar" }`.
- **Real volume where it matters.** 10k rows, not 1. A full page of results. A realistic batch. Pagination, N+1, and performance bugs are invisible at n=1.
- **Real sequences.** The actual order of operations a user or job performs, including the awkward ones: double-submit, back button, retry after timeout, an out-of-order webhook, a second login.
- **Real failure inputs.** Pull the inputs that actually broke prod before, from issues, logs, and incident history. Every past incident deserves a regression test built from the real payload that caused it.
- **Real integration where the integration is the risk.** Hit a real ephemeral database or service, not a mock of it. See section 7.

## 3. Assertion strength

A test must assert the real outcome, not a proxy for it.

- Assert on values and side effects: the response body and status, the row written to the database, the event emitted, the email queued, the file produced. Not just "did not throw," not just "returned truthy."
- Assert the negative too: the thing that must NOT happen did not. No extra row, no second charge, no leaked field, no duplicate email.
- One real assertion beats ten shallow ones. "status is 200" alone is weak if the body is wrong or the row was never written.

## 4. The weak-test smell catalog

Detect these by grep plus reading. Each one, on a critical path, is a finding.

- No assertion at all: the test calls the code and never checks anything.
- Tautology: `assert True`, `expect(true).toBe(true)`, `expect(x).toEqual(x)`, `assert 1 == 1`.
- Asserts only that a mock was called, never that the real effect happened.
- Over-mocking: the unit under test, or the dependency that IS the risk, is mocked away.
- Swallowed failure: `try/except: pass`, `catch {}`, `.catch(() => {})` that turns a real failure green.
- Snapshot-only: a snapshot blindly accepted and re-accepted, asserting nothing meaningful.
- Conditional skip: the test silently skips when an env var or credential is missing, so "pass" means "did not run."
- Left-in skips and focuses: `.skip`, `xit`, `it.only`, `fit`, `@pytest.mark.skip`, `t.Skip()` with no reason.
- Loose matchers where a value is known: `expect.anything()`, `toBeDefined()`, `status < 500`.
- Time, order, or randomness dependence (also section 5).

Grep starters (tune per language and test dir):

```bash
grep -rnE "assert\(?\s*(true|True|1\s*==\s*1)\b" tests/ test/ spec/ 2>/dev/null
grep -rnE "expect\(true\)\.toBe|\.toBeTruthy\(\)|\.toBeDefined\(\)\s*$" .
grep -rnE "\.(skip|only)\(|\bxit\(|\bfit\(|@pytest\.mark\.skip|t\.Skip\(" .
grep -rnE "except[^:]*:\s*pass|catch\s*\(\s*[a-z]*\s*\)\s*\{\s*\}|\.catch\(\s*\(\)\s*=>\s*\{?\s*\}?\s*\)" .
```

Reading beats grep. A test named `test_handles_concurrent_writes` that asserts `expect(result).toBeDefined()` is a fake, and only reading catches it.

## 5. Flakiness and reliability

A flaky test is not a passing test. A test that passes 7 times out of 10 is a failing test that hides.

- Run the changed and critical tests multiple times, in randomized order. Default 10 runs for critical paths. Any nondeterminism is a finding.
  - JS: `vitest --sequence.shuffle`, or loop `bun test` / `jest --runInBand`; run the loop 10 times.
  - Python: `pytest-randomly` for order, `pytest-repeat` for `--count=10`. Combine.
  - Go: `go test -count=10 -shuffle=on ./...`.
- Root causes to hunt: real clock (`Date.now`, `time.time` without freezing), real `sleep`, shared mutable state between tests, order dependence, real network, unseeded randomness, reliance on map or dict iteration order, timezone and locale.
- Fix flakiness by removing the nondeterminism: freeze the clock, use fake timers, isolate state per test, seed the RNG. Do NOT fix it by adding retries. A retry hides the bug and ships it.

## 6. Heaviness: volume, property, fuzz

Make the tests harder than the happy path.

- **Property-based testing** for the input space: assert an invariant over generated inputs, not three hand-picked values. JS: fast-check. Python: hypothesis. Rust: proptest. Go: `testing/quick` or rapid. Example invariant: "decode(encode(x)) == x for all x", "the total never goes negative for any sequence of operations."
- **Fuzz** the parsers and entry points with oversized, malformed, and adversarial input. Tie into the playbook break-it moves.
- **Volume and soak** for anything stateful or paginated: realistic n, run repeatedly to surface leaks and slowdowns.
- **Concurrency**: fire the operation in parallel and assert no lost update and no corruption (ties into the playbook load tests).

## 7. Mock honesty

Mocks are where tests lie most comfortably.

- Mock only true externals you do not own and cannot run locally (a third-party payment API, an email provider), and assert against a real recorded contract.
- Do NOT mock the unit under test, and do NOT mock the integration that is the actual risk. If the risk is "does our code write the right row," a mocked database proves nothing. Use a real ephemeral database (testcontainers, a throwaway schema; sqlite only if prod is sqlite).
- A mock must match the real contract. A mock that returns a shape the real service never returns makes a green test that breaks in prod. Verify the mock against current docs (Nia, context7) or a recorded real response.
- Count the mock depth. If a test mocks everything around the unit, it tests the mocks, not the code. Flag it.

## 8. How to audit a suite

1. Inventory: list the test files and the paths they claim to cover. Map tests to the critical paths from the playbook.
2. Read a sample of the tests on each critical path. Do not trust the names. Read the assertions.
3. Grep for the smells in section 4.
4. Run the flakiness loop in section 5.
5. Cross-check with mutation (`protocol.md` section 3): a surviving mutant points straight at a weak test.
6. Score each critical path's tests STRONG, WEAK, or FAKE.

## 9. The test-quality verdict

Per critical path, classify the tests:

- **STRONG**: production-shaped inputs, asserts real outcomes and the negative case, deterministic across the flakiness loop, kills its mutants, minimal and honest mocking.
- **WEAK**: passes but shallow. Loose assertions, toy data, over-mocked, no negative assertions. On a critical path, WEAK is a finding: rewrite it.
- **FAKE**: asserts nothing real, tautological, swallows failure, or silently skips. Always a finding. It must be deleted or rewritten. A FAKE test on a critical path blocks READY.

The skill does not just flag. It rewrites weak and fake tests into production-shaped ones (real data, real assertions, deterministic), under the same rules as the fix loop: atomic commits, never push, ask before a large rewrite, three-strike escalation. The deliverable is a suite you can trust, not a report that the old one could not be trusted.

Evidence for the ledger: the audit table (path, STRONG/WEAK/FAKE, why), the flakiness-loop output, and the property or fuzz output. The test count is never the evidence.

## 10. Good vs fake: concrete examples

Fake (green, proves nothing):

```js
test("createUser works", async () => {
  const db = { insert: vi.fn().mockResolvedValue({ id: 1 }) }
  const res = await createUser(db, { name: "a" })
  expect(res).toBeDefined()              // truthy: proves nothing
  expect(db.insert).toHaveBeenCalled()   // asserts the mock, not the effect
})
```

Production-shaped (would catch a real bug):

```js
test("createUser persists a normalized, unique user and rejects a duplicate email", async () => {
  const db = await ephemeralDb()         // real schema, torn down after
  const input = { name: "Renée O'Hara", email: "RENEE@x.io ", tenantId: TENANT_A }

  const user = await createUser(db, input)

  const row = await db.one("select * from users where id = $1", [user.id])
  expect(row.email).toBe("renee@x.io")   // normalized: lowercased, trimmed
  expect(row.tenant_id).toBe(TENANT_A)
  expect(row.created_at).toBeInstanceOf(Date)

  // negative: a second insert with the same email must not create a row
  await expect(createUser(db, input)).rejects.toThrow(/duplicate/i)
  const count = await db.one("select count(*)::int from users where email = $1", ["renee@x.io"])
  expect(count).toBe(1)                  // no second row, no silent dup
})
```

The second test uses a real database, a real messy name and email, asserts the stored values and the normalization, and asserts the negative (no duplicate created). It fails the moment any of that breaks. That is the bar. The first test stays green even if `createUser` writes nothing, normalizes nothing, and allows infinite duplicates.
