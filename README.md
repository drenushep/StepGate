# StepGate

A Flutter workflow agent that asks before it acts. Read-only tools run on their
own. Anything that changes state waits for a person to approve it, and every
step is written to an audit log.

**Status:** early development. The tool registry, permission gate, guarded
executor and audit log are built and tested. There is no planner, no real tool
and no approval screen yet.

## Structure

```text
lib/
  app/                  App shell, routing, permission settings
  core/
    audit/              Append-only action log, trace IDs, rollback records
    security/           Boundary filters for untrusted text, step and loop caps
    telemetry/          Tool-call latency, failure and retry metrics
  features/
    agent_runtime/      Tool registry, permission gate and executor
    tools/              Typed tool connectors
    approvals/          Approval and parameter preview UI
```

## Design

- [ADR-001: Tool permissions, run states and caps](docs/adr/ADR-001-tool-safety-policy.md)

How the rules are enforced in code:

- Only the registry can create a call, and only with validated arguments.
- Only the permission gate can create a permit, and each permit works once.
- The executor accepts a permit, never a bare call, and records the start in
  the audit log before the tool runs.
- Audit entries are linked by hash. This reveals edits to stored entries, but
  not entries cut from the end or a log that was rewritten completely.

## Run it

Built with Flutter 3.50.4 (stable).

```sh
flutter pub get
flutter run
flutter test
```
