# ADR-002: State management with Bloc

- **Status:** Accepted
- **Date:** 2026-12-23

## Context

A run moves through a fixed set of states while the user approves, rejects,
stops and undoes. The first version used `ChangeNotifier`, which let the widgets
call the run directly. That made it hard to see which user actions exist, and to
test how they interact without building a screen.

## Decision

- Use `flutter_bloc` for state that comes from outside a widget.
- `AgentRun` stays the only place where the rules of ADR-001 are enforced. It is
  a plain Dart class that streams an immutable `RunSnapshot` after every change.
- `RunBloc` turns user actions into events and passes them to `AgentRun`. It
  makes no safety decisions.
- `CallApproved` and `CallRejected` carry the request they answer. `AgentRun`
  ignores an answer to a request that is no longer waiting, so a late tap cannot
  approve the next call.
- Startup, the workspace and the log use a `Cubit`, because they have one or no
  user actions.
- State that belongs to one widget, such as the selected tab and the scroll
  position, stays in that widget.

## Alternatives considered

- **Keep `ChangeNotifier`.** It needs no package and is enough for an app of
  this size, but the user's actions stay implicit.
- **Make `AgentRun` itself a Bloc.** One class less, but timeouts and caps change
  the state without an event, and the safety rules would depend on a UI package.

## Consequences

- There is one more layer between the run and the screen.
- User actions can be tested without widgets, and the safety rules can be tested
  without Bloc.
