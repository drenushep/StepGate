import 'permission_gate.dart';
import 'run_state.dart';
import 'run_step.dart';

/// Everything there is to show about a run at one moment.
class RunSnapshot {
  RunSnapshot({
    required this.prompt,
    this.state = RunState.idle,
    List<RunStep> steps = const [],
    this.pendingApproval,
    this.finalAnswer,
    this.stopReason,
  }) : steps = List.unmodifiable(steps);

  final String prompt;
  final RunState state;
  final List<RunStep> steps;
  final ApprovalRequest? pendingApproval;

  /// The planner's answer, once the run is completed.
  final String? finalAnswer;

  /// Why the run failed or was aborted.
  final String? stopReason;
}
