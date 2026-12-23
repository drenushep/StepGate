# StepGate

A Flutter workflow agent that asks before it acts. Read-only tools run on their
own. Anything that changes state waits for a person to approve it, and every
step is written to an audit log.

![The approval panel, a finished run and the log](docs/images/screens.png)

**Status:** early development. The app runs three sample tasks from start to
finish. There is no CI and there are no benchmarks yet.

- **No AI model is used.** The planners follow fixed scripts, so the demo works
  offline and gives the same result every time. A model can be added behind the
  same `Planner` interface.
- **Sending is simulated.** Nothing leaves the device.
- **The workspace is sample data.** It is kept in memory and resets when the app
  restarts. The audit log is kept on Android and iOS, but not on web.

## Sample tasks

| Task | What it shows |
| --- | --- |
| Book a design review | Reads run at once, each change waits, and changes can be undone |
| Read a poisoned note | The planner obeys an order hidden in a note, and the gate stops it |
| Get stuck in a loop | The step cap ends a planner that never finishes |

## Structure

```text
lib/
  app/                  App shell, startup, theme
  core/
    audit/              Append-only action log and trace IDs
    security/           Run limits, frozen JSON, untrusted text
    telemetry/          Planned: latency, failure and retry metrics
  features/
    agent_runtime/      State machine, registry, permission gate, executor
    approvals/          Approval panel with the exact arguments
    log/                Audit log viewer
    runs/               Run timeline and its Bloc
    scenarios/          Sample tasks and their scripted planners
    tools/              Tool types, schemas and sample tools
    workspace/          View of the sample data
```

## Design

- [ADR-001: Tool permissions, run states and caps](docs/adr/ADR-001-tool-safety-policy.md)
- [ADR-002: State management with Bloc](docs/adr/ADR-002-state-management-with-bloc.md)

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
