import '../tools/tools.dart';

enum StepStatus {
  checking,
  awaitingApproval,
  running,
  succeeded,
  failed,

  /// Refused by the gate, without asking the user.
  refused,

  /// Rejected by the user.
  rejected,

  /// The run ended before the call was approved, or during a read.
  stopped,

  /// The change may or may not have been made.
  unknown,

  undone,
}

/// One proposed call, as shown to the user.
class RunStep {
  const RunStep({
    required this.number,
    required this.toolName,
    required this.arguments,
    this.tier,
    this.status = StepStatus.checking,
    this.message,
    this.output,
    this.entryId,
  });

  final int number;
  final String toolName;

  /// As proposed. They are validated only once [tier] is set.
  final Object? arguments;

  final ToolTier? tier;
  final StepStatus status;

  /// Explains a status other than success.
  final String? message;

  final Map<String, Object?>? output;

  /// The audit entry with the result, which is needed to undo it.
  final int? entryId;

  bool get canUndo => status == StepStatus.succeeded && tier == ToolTier.write;

  RunStep copyWith({
    ToolTier? tier,
    StepStatus? status,
    String? message,
    Map<String, Object?>? output,
    int? entryId,
  }) => RunStep(
    number: number,
    toolName: toolName,
    arguments: arguments,
    tier: tier ?? this.tier,
    status: status ?? this.status,
    message: message ?? this.message,
    output: output ?? this.output,
    entryId: entryId ?? this.entryId,
  );
}
