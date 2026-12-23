import '../schema.dart';
import '../tool.dart';
import 'workspace.dart';

const _attendees = ListField(TextField(maxLength: 100), maxItems: 20);
const _minutes = IntegerField(min: 15, max: 240);

List<String> _names(Object? value) => (value! as List<Object?>).cast<String>();

class CheckAvailabilityTool extends ReadTool {
  const CheckAvailabilityTool(this._workspace);

  static const _step = Duration(minutes: 30);
  static const _longestRange = Duration(days: 7);
  static const _maxSlots = 5;

  final Workspace _workspace;

  @override
  String get name => 'check_availability';
  @override
  String get description => 'Find times when everyone is free';
  @override
  ToolSchema get input => const ToolSchema({
    'attendees': _attendees,
    'from': DateTimeField(),
    'to': DateTimeField(),
    'minutes': _minutes,
  });
  @override
  ToolSchema get output => const ToolSchema({
    'slots': ListField(DateTimeField(), maxItems: _maxSlots),
  });

  @override
  Future<Map<String, Object?>> read(Map<String, Object?> arguments) async {
    final from = DateTime.parse(arguments['from']! as String).toUtc();
    final to = DateTime.parse(arguments['to']! as String).toUtc();
    if (!from.isBefore(to)) {
      throw const ToolException('The end must be after the start');
    }
    if (to.difference(from) > _longestRange) {
      throw const ToolException('The range can be at most 7 days');
    }
    final length = Duration(minutes: arguments['minutes']! as int);
    final attendees = _names(arguments['attendees']);

    final slots = <String>[];
    for (
      var start = from;
      slots.length < _maxSlots && !start.add(length).isAfter(to);
      start = start.add(_step)
    ) {
      final end = start.add(length);
      if (attendees.every((name) => _workspace.isFree(name, start, end))) {
        slots.add(start.toIso8601String().replaceFirst('.000', ''));
      }
    }
    return {'slots': slots};
  }
}

class CreateEventTool extends WriteTool {
  const CreateEventTool(this._workspace);

  final Workspace _workspace;

  @override
  String get name => 'create_event';
  @override
  String get description => 'Add an event to the schedule';
  @override
  ToolSchema get input => const ToolSchema({
    'title': TextField(maxLength: 200),
    'start': DateTimeField(),
    'minutes': _minutes,
    'attendees': _attendees,
  });
  @override
  ToolSchema get output =>
      const ToolSchema({'eventId': IntegerField(min: 1, max: 0x7FFFFFFF)});

  @override
  Future<WriteResult> write(Map<String, Object?> arguments) async {
    final start = DateTime.parse(arguments['start']! as String).toUtc();
    final duration = Duration(minutes: arguments['minutes']! as int);
    final attendees = _names(arguments['attendees']);
    // The schedule may have changed while the call waited for approval.
    for (final name in attendees) {
      if (!_workspace.isFree(name, start, start.add(duration))) {
        throw ToolException('$name is not free at that time');
      }
    }
    final event = _workspace.addEvent(
      title: arguments['title']! as String,
      start: start,
      duration: duration,
      attendees: attendees,
    );
    return WriteResult(
      output: {'eventId': event.id},
      undoData: {'eventId': event.id},
    );
  }

  @override
  Future<void> undo(Map<String, Object?> undoData) async {
    if (!_workspace.removeEvent(undoData['eventId']! as int)) {
      throw const ToolException('The event no longer exists');
    }
  }
}
