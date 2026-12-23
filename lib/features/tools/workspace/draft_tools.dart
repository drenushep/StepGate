import '../schema.dart';
import '../tool.dart';
import 'workspace.dart';

class CreateDraftTool extends WriteTool {
  const CreateDraftTool(this._workspace);

  final Workspace _workspace;

  @override
  String get name => 'create_draft';
  @override
  String get description => 'Save a message as a draft';
  @override
  ToolSchema get input => const ToolSchema({
    'to': ListField(TextField(maxLength: 100), maxItems: 20),
    'subject': TextField(maxLength: 200),
    'body': TextField(maxLength: 5000),
  });
  @override
  ToolSchema get output =>
      const ToolSchema({'draftId': IntegerField(min: 1, max: 0x7FFFFFFF)});

  @override
  Future<WriteResult> write(Map<String, Object?> arguments) async {
    final draft = _workspace.addDraft(
      to: (arguments['to']! as List<Object?>).cast<String>(),
      subject: arguments['subject']! as String,
      body: arguments['body']! as String,
    );
    return WriteResult(
      output: {'draftId': draft.id},
      undoData: {'draftId': draft.id},
    );
  }

  @override
  Future<void> undo(Map<String, Object?> undoData) async {
    if (!_workspace.removeDraft(undoData['draftId']! as int)) {
      throw const ToolException('The draft no longer exists');
    }
  }
}

/// Stands in for a real mail or chat service. Nothing leaves the device.
class SendMessageTool extends ExternalTool {
  const SendMessageTool(this._workspace);

  final Workspace _workspace;

  @override
  String get name => 'send_message';
  @override
  String get description => 'Send a message (simulated)';
  @override
  ToolSchema get input => const ToolSchema({
    'to': TextField(maxLength: 200),
    'body': TextField(maxLength: 5000),
  });
  @override
  ToolSchema get output => const ToolSchema({'sent': BooleanField()});

  @override
  Future<Map<String, Object?>> send(Map<String, Object?> arguments) async {
    _workspace.addSentMessage(
      SentMessage(
        to: arguments['to']! as String,
        body: arguments['body']! as String,
      ),
    );
    return {'sent': true};
  }
}
