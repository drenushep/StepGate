import 'package:stepgate/core/audit/audit.dart';
import 'package:stepgate/features/agent_runtime/agent_runtime.dart';
import 'package:stepgate/features/tools/tools.dart';

/// Fails when asked to store one of the events in [failOn].
class FailingAuditStore extends InMemoryAuditStore {
  Set<AuditEvent> failOn = {};

  @override
  Future<void> append(AuditEntry entry) async {
    if (failOn.contains(entry.event)) throw StateError('disk full');
    await super.append(entry);
  }
}

typedef Json = Map<String, Object?>;

class FakeReadTool extends ReadTool {
  FakeReadTool(this.onRead);

  final Future<Json> Function(Json arguments) onRead;
  int calls = 0;

  @override
  String get name => 'find_slots';
  @override
  String get description => 'Finds free slots';
  @override
  ToolSchema get input => const ToolSchema({'day': TextField()});
  @override
  ToolSchema get output => const ToolSchema({'slots': ListField(TextField())});

  @override
  Future<Json> read(Json arguments) {
    calls++;
    return onRead(arguments);
  }
}

class FakeWriteTool extends WriteTool {
  FakeWriteTool({this.onWrite, this.onUndo});

  final Future<WriteResult> Function(Json arguments)? onWrite;
  final Future<void> Function(Json undoData)? onUndo;
  final titles = <String>[];
  int calls = 0;

  @override
  String get name => 'create_event';
  @override
  String get description => 'Adds an event';
  @override
  ToolSchema get input => const ToolSchema({'title': TextField()});
  @override
  ToolSchema get output =>
      const ToolSchema({'count': IntegerField(min: 0, max: 100)});

  @override
  Future<WriteResult> write(Json arguments) async {
    calls++;
    if (onWrite case final onWrite?) return onWrite(arguments);
    final title = arguments['title']! as String;
    titles.add(title);
    return WriteResult(
      output: {'count': titles.length},
      undoData: {'title': title},
    );
  }

  @override
  Future<void> undo(Json undoData) async {
    if (onUndo case final onUndo?) return onUndo(undoData);
    titles.remove(undoData['title']);
  }
}

class FakeExternalTool extends ExternalTool {
  int calls = 0;

  @override
  String get name => 'send_message';
  @override
  String get description => 'Sends a message';
  @override
  ToolSchema get input => const ToolSchema({'text': TextField()});
  @override
  ToolSchema get output => const ToolSchema({'sent': BooleanField()});

  @override
  Future<Json> send(Json arguments) async {
    calls++;
    return {'sent': true};
  }
}

/// Makes its moves in order. A move can depend on what happened before it.
class FakePlanner implements Planner {
  FakePlanner(this.moves);

  final List<Future<PlannerMove> Function(PlannerContext context)> moves;
  final contexts = <PlannerContext>[];

  @override
  Future<PlannerMove> next(PlannerContext context) {
    contexts.add(context);
    return moves[contexts.length - 1](context);
  }
}

Future<PlannerMove> Function(PlannerContext) propose(
  String tool,
  Object? arguments,
) =>
    (_) async =>
        ProposeCall(ToolProposal(toolName: tool, arguments: arguments));

Future<PlannerMove> Function(PlannerContext) answer(String text) =>
    (_) async => FinalAnswer(text);
