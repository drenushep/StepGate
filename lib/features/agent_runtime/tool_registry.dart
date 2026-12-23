import '../../core/security/canonical_json.dart';
import '../tools/tools.dart';

/// What the planner asks for. Nothing in it is trusted.
class ToolProposal {
  const ToolProposal({
    required this.toolName,
    required this.arguments,
    this.plannerNote,
  });

  final String toolName;
  final Object? arguments;

  /// The planner's own words. Shown as such, and never used for a decision.
  final String? plannerNote;
}

/// A call to a known tool with validated arguments.
///
/// Only [ToolRegistry.resolve] can create one.
class ToolCall {
  ToolCall._(this.tool, this.arguments, this.plannerNote);

  final Tool tool;
  final Map<String, Object?> arguments;
  final String? plannerNote;

  /// Equal for two calls to the same tool with the same arguments.
  late final String fingerprint = canonicalJson([tool.name, arguments]);
}

/// Thrown when a proposal does not name a known tool with valid arguments.
class InvalidProposalException implements Exception {
  const InvalidProposalException(this.reason);

  /// Safe to return to the planner.
  final String reason;

  @override
  String toString() => reason;
}

/// The only tools an agent can use.
class ToolRegistry {
  ToolRegistry(Iterable<Tool> tools) {
    for (final tool in tools) {
      if (!_namePattern.hasMatch(tool.name)) {
        throw ArgumentError.value(tool.name, 'tools', 'invalid tool name');
      }
      if (_tools.containsKey(tool.name)) {
        throw ArgumentError.value(tool.name, 'tools', 'duplicate tool name');
      }
      _tools[tool.name] = tool;
    }
  }

  static final _namePattern = RegExp(r'^[a-z][a-z0-9_]{0,63}$');

  final _tools = <String, Tool>{};

  Iterable<Tool> get tools => _tools.values;

  Tool? find(String name) => _tools[name];

  /// Throws an [InvalidProposalException] if the call must not go ahead.
  ToolCall resolve(ToolProposal proposal) {
    final tool = _tools[proposal.toolName];
    if (tool == null) {
      throw const InvalidProposalException('There is no tool with that name');
    }
    try {
      final arguments = tool.input.validate('arguments', proposal.arguments);
      return ToolCall._(tool, arguments, proposal.plannerNote);
    } on SchemaException catch (error) {
      throw InvalidProposalException(error.toString());
    }
  }
}
