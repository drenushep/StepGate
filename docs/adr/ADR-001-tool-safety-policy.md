# ADR-001: Tool permissions, run states and caps

- **Status:** Accepted
- **Date:** 2026-12-23

## Context

StepGate lets a planner choose tool calls and run several of them in a row. The
planner can be wrong, it can loop, and text returned by a tool can try to steer
it. The rules that keep a run safe therefore have to be enforced by the runtime,
in code that the planner cannot influence.

## Decision

### 1. Permission tiers

Each tool declares one tier when it is registered. The planner never supplies or
changes a tier.

| Tier | Meaning | Runs without approval | Undo |
| --- | --- | --- | --- |
| `read` | Changes nothing and sends nothing to a third party | Yes | Not needed |
| `write` | Changes data that StepGate controls | No | Required |
| `external` | Has an effect, or sends data, outside StepGate | No | Not promised |

- A lookup that sends its arguments to a third party is `external`, even though
  it changes nothing. Otherwise a read could be used to leak data.
- A tool with no tier cannot be registered. There is no default.
- A `write` tool must return an undo record. If it cannot, it is `external`.

### 2. Approval

- An approval covers one call: the tool name plus its exact, validated
  arguments. It is used once. Changed arguments need a new approval.
- There is no "always allow" option.
- The approval sheet is built from the validated arguments. Any description
  written by the planner is labelled as such and shown separately.
- A rejected call goes back to the planner as a result. If the planner proposes
  the identical call again in the same run, it is refused without asking.
- An approval request expires after 10 minutes, which aborts the run.

### 3. Run states

```mermaid
stateDiagram-v2
    [*] --> idle
    idle --> planning: start
    planning --> executing_tool: valid read call
    planning --> awaiting_approval: valid write or external call
    planning --> planning: call refused
    planning --> completed: final answer
    planning --> failed: cap, timeout or planner error
    awaiting_approval --> executing_tool: approved
    awaiting_approval --> planning: rejected
    awaiting_approval --> aborted: cancelled or expired
    awaiting_approval --> failed: audit failure
    executing_tool --> planning: result or known error
    executing_tool --> failed: outcome unknown, run time cap or audit failure
    planning --> aborted: cancelled
    executing_tool --> aborted: cancelled
    completed --> [*]
    failed --> [*]
    aborted --> [*]
```

- Any transition not shown is a programming error and throws.
- `completed`, `failed` and `aborted` are final. Trying again starts a new run
  with a new trace ID.
- A call is refused if the tool is unknown, the arguments fail validation, or
  the user already rejected it. The planner receives the reason.
- Cancelling cannot recall a call that has already started. The run becomes
  `aborted` at once. A late result is added to the audit log but never reaches
  the planner.
- A run interrupted by the app closing is marked `aborted` on the next launch.
  It is never resumed, and a pending approval is never carried over.

### 4. Caps

| Limit | Value | When it is reached |
| --- | --- | --- |
| Steps per run | 8 | `failed` |
| Identical calls in a row | 2 | `failed` on the third |
| Planner response | 30 s | `failed` |
| Single tool attempt | 10 s | `read`: retry. Others: `failed` |
| Retries of a `read` call | 2 | Error returned to the planner |
| Run time, excluding approval waits | 120 s | `failed` |

- One step is one tool call proposed by the planner, including refused and
  rejected calls, so a stream of invalid calls still ends. The ninth proposal is
  not run. Retries do not count as steps.
- `write` and `external` calls are never retried automatically. After a timeout
  the change may or may not have happened, so the run fails with "outcome
  unknown" and the user decides what to do.
- The values are starting points chosen by judgement, not measurement. They live
  in one policy object so tests can lower them.

### 5. Untrusted text

Everything a tool returns is data. It is wrapped in delimiters before it reaches
the planner, and any delimiter inside the text is escaped.

Delimiters lower the chance that injected text is obeyed, but they do not
prevent it. The protection we rely on is the approval gate: whatever the planner
is persuaded to propose, a `write` or `external` call cannot run without the
user. Injected text can still waste steps, trigger extra reads, or distort an
answer or a proposal, which is why the user sees the exact arguments.

### 6. Audit and undo

- Every prompt, proposal, decision, attempt, result and state change is appended
  to the audit log under the run's trace ID.
- The entry for a `write` or `external` call is stored before the call starts.
  If it cannot be stored, the call does not run and the run becomes `failed`.
- Undo is started by the user, never by the planner. It is logged as a new entry
  and does not alter the original one.

## Alternatives considered

- **Let the model judge which calls are risky.** Rejected. The component being
  constrained would be setting its own limits.
- **Approve a whole plan at once.** Fewer interruptions, but later arguments
  often depend on earlier results, so the user would approve calls they have not
  seen.
- **End the run when a call is rejected.** Simpler, but the user could not steer
  the agent by declining one step. Cancel remains available for ending a run.

## Consequences

- Tasks with several changes need several approvals. This is slower on purpose.
- Eight steps will be too few for some legitimate tasks. They fail visibly.
- The gate cannot help if a tool is registered in the wrong tier, so each tool's
  tier needs review and a test.
