# Playbook: CLI, TUI, library, and MCP server

For command-line tools, terminal UIs, published libraries and SDKs, and MCP servers. Run the shared machinery (`protocol.md`, `chaos-and-safety.md`, `prod-readiness.md`) too.

## CLI / TUI

- **Exit codes.** Success exits 0. Every failure exits nonzero. A script depending on this must be able to trust it. Save the exit code per run.
- **Argument parsing.** `--help` and `--version` work. Bad args produce a clear error and a nonzero exit, not a stack trace. Required args enforced. Mutually exclusive flags rejected.
- **Streams.** Output goes to stdout, errors and logs to stderr, so the tool composes in a pipe. Test `tool | head`, test with stdin piped in, test with output redirected to a file.
- **TTY vs non-TTY.** The tool behaves when stdout is not a terminal (no color codes dumped into a pipe, no hang waiting for a TTY). For a TUI, test that it degrades or errors cleanly when not attached to a terminal.
- **Signals.** Ctrl-C (SIGINT) exits cleanly, restores the terminal, and does not leave a corrupted state or orphaned processes.
- **Install from clean.** Pack and install the tool as a user would (`npm pack` then install the tarball, or `pipx install`, or the Bun equivalent) in a clean directory. Confirm the binary runs. Many bugs only appear outside the dev tree.

## Library / SDK

- **Public API contract.** Every exported function behaves as documented. The types match the runtime behavior.
- **Semver.** The change does not break the public API without a major version bump. Diff the exported surface against the last release. A removed or changed export on a minor/patch is a critical finding.
- **Packaged artifact.** Run `npm pack` and inspect the tarball: it contains the built files and types, and it does not contain secrets, tests, or `.env`. Nothing private ships.
- **Module formats.** If the package claims ESM and CJS, test importing it both ways. If it claims browser support, confirm no accidental Node built-in import.
- **No surprise side effects on import.** Importing the library does not run code, open handles, or print.

## MCP server

- **Tool schemas valid.** Every tool has a well-formed input schema. The server lists tools without error.
- **Input validation.** Every tool validates its input. A missing or wrong-typed argument returns a proper MCP error, not a crash.
- **Injection surface (critical).** Any tool argument that reaches a shell, SQL query, file path, or URL is a risk. Test path traversal (`../../etc/passwd`), command injection (`; rm -rf`), and SSRF (an internal URL). The server must reject or safely handle these. Delegate the depth to the `cso` skill.
- **Error handling.** A tool that throws returns a structured MCP error to the client, not a broken transport.
- **Transport.** The server starts and responds over its transport (stdio or HTTP/SSE). If remote, auth is enforced.
- Consult the `mcp-apps-builder` skill for the framework patterns and known pitfalls while reviewing.

## Break it

- Fuzz every entry point (CLI args, library inputs, MCP tool args) with malformed, oversized, and adversarial values.
- For a library, call functions out of order, with null, with the wrong type, concurrently.
- For an MCP server, replay tool calls and send malformed JSON-RPC.

## Docs vs code

Libraries and SDKs are where wrong dependency usage hides. Cross-check every nontrivial dependency call against its current docs (see `orchestration.md`, section 4).

## Delegate

- MCP and CLI security (injection, traversal): the `cso` skill.
- Root cause of any failure: the `investigate` skill.

## Durable tests to leave behind

Unit tests for the public API surface, an exit-code test matrix for a CLI, a pack-and-install smoke test, and for an MCP server a per-tool input-validation and injection test set. Coverage plus mutation on the changed lines.
