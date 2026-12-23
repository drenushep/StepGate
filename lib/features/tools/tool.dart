import 'schema.dart';

enum ToolTier {
  read,
  write,
  external;

  bool get needsApproval => this != read;
}

/// Thrown by a tool that failed and is certain it changed nothing.
///
/// Any other error from a [WriteTool] or [ExternalTool] is treated as an
/// unknown outcome, because the change may have been made.
class ToolException implements Exception {
  const ToolException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Something the agent can do.
///
/// The tier follows from the subclass, so a tool without one cannot exist. See
/// ADR-001 for what each tier means.
sealed class Tool {
  const Tool();

  String get name;
  String get description;
  ToolSchema get input;
  ToolSchema get output;
  ToolTier get tier;
}

/// Changes nothing and sends nothing to a third party.
abstract class ReadTool extends Tool {
  const ReadTool();

  @override
  ToolTier get tier => ToolTier.read;

  Future<Map<String, Object?>> read(Map<String, Object?> arguments);
}

/// Changes data that StepGate controls, and can reverse it.
abstract class WriteTool extends Tool {
  const WriteTool();

  @override
  ToolTier get tier => ToolTier.write;

  Future<WriteResult> write(Map<String, Object?> arguments);

  /// Reverses one earlier [write], using the undo data it returned.
  Future<void> undo(Map<String, Object?> undoData);
}

/// Has an effect, or sends data, outside StepGate. It cannot be undone.
abstract class ExternalTool extends Tool {
  const ExternalTool();

  @override
  ToolTier get tier => ToolTier.external;

  Future<Map<String, Object?>> send(Map<String, Object?> arguments);
}

class WriteResult {
  const WriteResult({required this.output, required this.undoData});

  final Map<String, Object?> output;

  /// JSON data, so that it can be kept in the audit log.
  final Map<String, Object?> undoData;
}
