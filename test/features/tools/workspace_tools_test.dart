import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/features/tools/tools.dart';

void main() {
  late Workspace workspace;

  setUp(() => workspace = Workspace.sample(DateTime(2026, 1, 1)));

  Matcher failsWith(String message) => throwsA(
    isA<ToolException>().having((e) => e.toString(), 'message', message),
  );

  test('the sample week starts on the next Monday', () {
    expect(workspace.workday, DateTime.utc(2026, 1, 5));
    expect(
      Workspace.sample(DateTime(2026, 1, 5)).workday,
      DateTime.utc(2026, 1, 12),
    );
  });

  test('find_people returns one team', () async {
    final output = await FindPeopleTool(workspace).read({'team': 'operations'});

    expect(output, {
      'people': [
        {'name': 'Jonas Weber', 'role': 'Office manager'},
      ],
    });
  });

  test('read_notes ignores case and matches the topic', () async {
    final tool = ReadNotesTool(workspace);

    expect((await tool.read({'topic': 'SUPPLIER'}))['notes'], hasLength(1));
    expect((await tool.read({'topic': 'budget'}))['notes'], isEmpty);
  });

  group('check_availability', () {
    Future<Object?> slots(String from, String to, {int minutes = 45}) async {
      final output = await CheckAvailabilityTool(workspace).read({
        'attendees': ['Mara Lind', 'Theo Okafor'],
        'from': from,
        'to': to,
        'minutes': minutes,
      });
      return output['slots'];
    }

    test('skips times when someone is busy', () async {
      expect(await slots('2026-01-05T09:00Z', '2026-01-05T12:30Z'), [
        '2026-01-05T11:00:00Z',
        '2026-01-05T11:30:00Z',
      ]);
    });

    test('understands offsets and allows back-to-back events', () async {
      expect(
        await slots(
          '2026-01-05T11:00+01:00',
          '2026-01-05T11:30+01:00',
          minutes: 30,
        ),
        ['2026-01-05T10:00:00Z'],
      );
    });

    test('returns at most five times', () async {
      expect(
        await slots('2026-01-06T09:00Z', '2026-01-06T17:00Z'),
        hasLength(5),
      );
    });

    test('rejects impossible ranges', () async {
      await expectLater(
        slots('2026-01-05T12:00Z', '2026-01-05T09:00Z'),
        failsWith('The end must be after the start'),
      );
      await expectLater(
        slots('2026-01-05T09:00Z', '2026-02-05T09:00Z'),
        failsWith('The range can be at most 7 days'),
      );
    });
  });

  test('create_event adds an event and can undo it once', () async {
    final tool = CreateEventTool(workspace);
    final result = await tool.write({
      'title': 'Review',
      'start': '2026-01-05T11:00Z',
      'minutes': 45,
      'attendees': ['Mara Lind'],
    });
    expect(workspace.data.events.last.title, 'Review');

    await tool.undo(result.undoData);
    expect(workspace.data.events, hasLength(2));
    await expectLater(
      tool.undo(result.undoData),
      failsWith('The event no longer exists'),
    );
  });

  test('create_event checks again that everyone is free', () async {
    await expectLater(
      CreateEventTool(workspace).write({
        'title': 'Review',
        'start': '2026-01-05T09:30Z',
        'minutes': 45,
        'attendees': ['Mara Lind'],
      }),
      failsWith('Mara Lind is not free at that time'),
    );
    expect(workspace.data.events, hasLength(2));
  });

  test('create_draft saves a draft and can undo it once', () async {
    final tool = CreateDraftTool(workspace);
    final result = await tool.write({
      'to': ['Mara Lind'],
      'subject': 'Hello',
      'body': 'Hi',
    });
    expect(workspace.data.drafts.single.subject, 'Hello');

    await tool.undo(result.undoData);
    expect(workspace.data.drafts, isEmpty);
    await expectLater(
      tool.undo(result.undoData),
      failsWith('The draft no longer exists'),
    );
  });
}
