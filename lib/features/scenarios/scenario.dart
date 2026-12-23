import '../agent_runtime/agent_runtime.dart';

/// A fixed task with a scripted planner, so that a demo needs no model.
///
/// Only the planner is scripted. Validation, the permission gate, the caps and
/// the audit log are the same as for any other planner.
class Scenario {
  const Scenario({
    required this.title,
    required this.summary,
    required this.prompt,
    required this.script,
  });

  final String title;
  final String summary;
  final String prompt;

  /// Chooses the next move from what has happened so far.
  final PlannerMove Function(PlannerContext context) script;

  Planner createPlanner({Duration thinkingTime = Duration.zero}) =>
      _ScriptedPlanner(script, thinkingTime);
}

class _ScriptedPlanner implements Planner {
  const _ScriptedPlanner(this._script, this._thinkingTime);

  final PlannerMove Function(PlannerContext context) _script;

  /// A short pause that makes the steps easier to follow on screen.
  final Duration _thinkingTime;

  @override
  Future<PlannerMove> next(PlannerContext context) async {
    if (_thinkingTime > Duration.zero) {
      await Future<void>.delayed(_thinkingTime);
    }
    return _script(context);
  }
}
