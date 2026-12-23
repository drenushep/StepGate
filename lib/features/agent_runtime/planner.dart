import '../../core/security/security.dart';
import 'tool_registry.dart';

/// Chooses the next move in a run. It has no access to the tools themselves.
abstract interface class Planner {
  Future<PlannerMove> next(PlannerContext context);
}

sealed class PlannerMove {
  const PlannerMove();
}

class ProposeCall extends PlannerMove {
  const ProposeCall(this.proposal);

  final ToolProposal proposal;
}

class FinalAnswer extends PlannerMove {
  const FinalAnswer(this.text);

  final String text;
}

/// Everything a planner knows about the run so far.
class PlannerContext {
  PlannerContext({
    required this.prompt,
    required List<Observation> observations,
  }) : observations = List.unmodifiable(observations);

  final String prompt;

  /// One for each earlier proposal, oldest first.
  final List<Observation> observations;
}

enum ObservationKind { succeeded, failed, refused, rejected }

/// What came of one proposal.
class Observation {
  const Observation({
    required this.toolName,
    required this.kind,
    required this.content,
  });

  final String toolName;
  final ObservationKind kind;
  final UntrustedText content;
}
