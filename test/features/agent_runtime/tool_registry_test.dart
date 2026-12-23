import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/features/agent_runtime/agent_runtime.dart';
import 'package:stepgate/features/tools/tools.dart';

import '../../support/fakes.dart';

void main() {
  final read = FakeReadTool((_) async => {'slots': <Object?>[]});
  final write = FakeWriteTool();
  final external = FakeExternalTool();
  final registry = ToolRegistry([read, write, external]);

  test('each kind of tool has a fixed tier', () {
    expect(read.tier, ToolTier.read);
    expect(write.tier, ToolTier.write);
    expect(external.tier, ToolTier.external);
  });

  test('finds tools by name', () {
    expect(registry.tools, [read, write, external]);
    expect(registry.find('create_event'), write);
    expect(registry.find('missing'), isNull);
  });

  test('rejects duplicate and invalid names', () {
    expect(() => ToolRegistry([write, FakeWriteTool()]), throwsArgumentError);
    expect(() => ToolRegistry([_BadlyNamedTool()]), throwsArgumentError);
  });

  test('resolves a valid proposal', () {
    final call = registry.resolve(
      const ToolProposal(
        toolName: 'create_event',
        arguments: {'title': 'Standup'},
        plannerNote: 'Daily meeting',
      ),
    );

    expect(call.tool, write);
    expect(call.arguments, {'title': 'Standup'});
    expect(call.plannerNote, 'Daily meeting');
  });

  test('refuses unknown tools and malformed arguments', () {
    void refuses(String tool, Object? arguments, String reason) => expect(
      () =>
          registry.resolve(ToolProposal(toolName: tool, arguments: arguments)),
      throwsA(
        isA<InvalidProposalException>().having(
          (e) => e.toString(),
          'reason',
          contains(reason),
        ),
      ),
    );

    refuses('drop_tables', <String, Object?>{}, 'no tool with that name');
    refuses('create_event', null, 'must be an object');
    refuses('create_event', '{"title":"a"}', 'must be an object');
    refuses('create_event', <String, Object?>{}, 'title is required');
    refuses('create_event', {'title': 7}, 'title must be text');
    refuses('create_event', {'title': 'a', 'tier': 'read'}, 'unknown field');
  });

  test('changing the proposal later does not change the call', () {
    final arguments = <String, Object?>{'title': 'Standup'};
    final call = registry.resolve(
      ToolProposal(toolName: 'create_event', arguments: arguments),
    );
    arguments['title'] = 'Delete everything';

    expect(call.arguments, {'title': 'Standup'});
    expect(() => call.arguments['title'] = 'x', throwsUnsupportedError);
  });

  test('the fingerprint depends on the tool and its arguments only', () {
    String fingerprint(String title, {String? note}) => registry
        .resolve(
          ToolProposal(
            toolName: 'create_event',
            arguments: {'title': title},
            plannerNote: note,
          ),
        )
        .fingerprint;

    expect(fingerprint('a', note: 'one'), fingerprint('a', note: 'two'));
    expect(fingerprint('a'), isNot(fingerprint('b')));
  });
}

class _BadlyNamedTool extends FakeExternalTool {
  @override
  String get name => 'Send message';
}
