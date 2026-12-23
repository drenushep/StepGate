/// Where a run is. See the diagram in ADR-001.
enum RunState {
  idle,
  planning,
  executingTool,
  awaitingApproval,
  completed,
  failed,
  aborted;

  bool get isFinal => _next[this]!.isEmpty;

  bool canMoveTo(RunState next) => _next[this]!.contains(next);

  static const _next = <RunState, Set<RunState>>{
    idle: {planning},
    planning: {
      planning,
      executingTool,
      awaitingApproval,
      completed,
      failed,
      aborted,
    },
    awaitingApproval: {executingTool, planning, failed, aborted},
    executingTool: {planning, failed, aborted},
    completed: {},
    failed: {},
    aborted: {},
  };
}
