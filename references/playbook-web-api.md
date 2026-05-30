# Playbook: web and API

For web frontends (Next.js, React, Vue, Svelte) and HTTP backends (Hono, Express, Fastify, FastAPI, Django). This is the type-specific matrix on top of the shared machinery in `protocol.md`, `chaos-and-safety.md`, and `prod-readiness.md`. Run those too.

## Map first

Enumerate every route, method, and page touched by the change. For an API, list each endpoint with its method, auth requirement, and input shape. For a frontend, list each page and the user flows through it.

## API test matrix

Run real requests against the safe target. Save each `curl -i` (request + full response) as an artifact.

- **Status codes.** Valid input returns the right 2xx. Missing/invalid input returns 400 with a useful error body, not a 500. Unknown route returns 404. Wrong method returns 405.
- **Auth.** Unauthenticated request to a protected route is denied (401). A valid user acting on another user's resource is denied (403). Token expired, malformed, and absent all handled.
- **Validation.** Every field: empty, null, wrong type, too long, too short, unicode, negative, zero, boundary. Extra unexpected fields rejected or ignored safely. Content-Type enforced.
- **Mutations are idempotent where they should be.** Replaying a POST/PUT does not double-create or double-charge. Check for an idempotency key on money paths.
- **Pagination and limits.** Large result sets paginate. No unbounded query. Limit and offset validated.
- **CORS and rate limits.** CORS origins correct. Rate limiting present on expensive or auth endpoints. Confirm a 429 path.
- **Error shape.** Errors return a consistent shape, no stack traces, no leaked internals, no SQL in the message.

## Frontend test matrix

Delegate the browser work to the `qa` or `browse` skill and attach its screenshots as artifacts.

- Every flow works end to end against the safe target.
- States: loading, empty, error, success. Empty states and error states are features, test them explicitly.
- No console errors or unhandled promise rejections during a flow.
- Forms: invalid input shows a clear inline error; submit is disabled or guarded against double-submit.
- Responsive: the layout holds at narrow and wide widths.
- A failed request shows a clean, recoverable message to the user, never a raw error.

## Database

- N+1 queries: check the query log for a request that touches a list. One request should not fan out into one query per row.
- Indexes exist for the query patterns the change introduces. Check with EXPLAIN where the path is hot.
- Connection pool sized; the app does not exhaust it under the load test.
- Row Level Security (critical for multi-tenant): a user cannot read or write another tenant's rows. Test with two tenants and a cross-access attempt that must be denied. Save the denied response as the artifact.

## Break it

- Malformed bodies: truncated JSON, wrong content type, deeply nested JSON (a depth bomb), huge payloads.
- Concurrency: fire N concurrent writes to the same resource. Confirm no lost update, no corruption, no deadlock. Use the load tool (k6, autocannon, oha, hey, or `ab`) and save the output.
- Failure injection: make the database or a downstream API unreachable mid-request (see `chaos-and-safety.md`). Confirm a clean 5xx with a logged error, not a hang.
- Replay: re-send the same request twice quickly. Confirm idempotency.

## Delegate

- Security depth (injection, SSRF, IDOR, XSS, CSRF, auth bypass): the `cso` skill.
- Browser flows and screenshots: the `qa` or `browse` skill.
- Any failure's root cause: the `investigate` skill.
- For Next.js/React performance and caching correctness: the `vercel:react-best-practices` and `vercel:nextjs` skills as a reference while reviewing.

## Durable tests to leave behind

Integration tests against the route handlers (using the framework's test client or the real server on a test port), unit tests for the validation and business logic, and a couple of end-to-end flow tests. Aim for coverage plus mutation kill on the changed lines.
