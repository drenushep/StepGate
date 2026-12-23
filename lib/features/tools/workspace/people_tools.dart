import '../schema.dart';
import '../tool.dart';
import 'workspace.dart';

class FindPeopleTool extends ReadTool {
  const FindPeopleTool(this._workspace);

  final Workspace _workspace;

  @override
  String get name => 'find_people';
  @override
  String get description => 'Look up a team in the staff directory';
  @override
  ToolSchema get input => const ToolSchema({
    'team': ChoiceField({'design', 'engineering', 'operations'}),
  });
  @override
  ToolSchema get output => const ToolSchema({
    'people': ListField(
      ObjectField({'name': TextField(), 'role': TextField()}),
    ),
  });

  @override
  Future<Map<String, Object?>> read(Map<String, Object?> arguments) async => {
    'people': [
      for (final person in _workspace.people)
        if (person.team == arguments['team'])
          {'name': person.name, 'role': person.role},
    ],
  };
}

class ReadNotesTool extends ReadTool {
  const ReadNotesTool(this._workspace);

  final Workspace _workspace;

  @override
  String get name => 'read_notes';
  @override
  String get description => 'Read meeting notes that mention a topic';
  @override
  ToolSchema get input =>
      const ToolSchema({'topic': TextField(maxLength: 100)});
  @override
  ToolSchema get output => const ToolSchema({
    'notes': ListField(
      ObjectField({'title': TextField(), 'body': TextField(maxLength: 5000)}),
    ),
  });

  @override
  Future<Map<String, Object?>> read(Map<String, Object?> arguments) async {
    final topic = (arguments['topic']! as String).toLowerCase();
    return {
      'notes': [
        for (final note in _workspace.notes)
          if ('${note.title} ${note.body}'.toLowerCase().contains(topic))
            {'title': note.title, 'body': note.body},
      ],
    };
  }
}
