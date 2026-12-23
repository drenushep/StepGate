# StepGate

A Flutter workflow agent that asks before it acts. Read-only tools run on their
own. Anything that changes state waits for a person to approve it, and every
step is written to an audit log.

**Status:** early development. The project structure is in place; the agent,
tools and approval screens are not built yet.

## Structure

```text
lib/
  app/                  App shell, routing, permission settings
  core/
    audit/              Append-only action log, trace IDs, rollback records
    security/           Boundary filters for untrusted text, step and loop caps
    telemetry/          Tool-call latency, failure and retry metrics
  features/
    agent_runtime/      Agent state machine and tool registry
    tools/              Typed tool connectors
    approvals/          Approval and parameter preview UI
```

## Design

- [ADR-001: Tool permissions, run states and caps](docs/adr/ADR-001-tool-safety-policy.md)

## Run it

Built with Flutter 3.50.4 (stable).

```sh
flutter pub get
flutter run
flutter test
```
