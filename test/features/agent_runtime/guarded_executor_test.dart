import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/core/audit/audit.dart';
import 'package:stepgate/features/agent_runtime/agent_runtime.dart';
import 'package:stepgate/features/tools/tools.dart';

import '../../support/fakes.dart';

void main() {
  late FailingAuditStore store;
  late AuditLog log;
  late ToolRegistry registry;
  late GuardedExecutor executor;

  Future<ExecutionPermit> permitFor(Tool tool, Json arguments) async {
    store = FailingAuditStore();
    log = await AuditLog.open(store);
    registry = ToolRegistry([tool]);
    executor = GuardedExecutor(registry: registry, auditLog: log);
    final gate = PermissionGate(
      traceId: const TraceId('trace-1'),
      registry: registry,
      auditLog: log,
    );
    final decision = await gate.submit(
      ToolProposal(toolName: tool.name, arguments: arguments),
    );
    return switch (decision) {
      CallPermitted(:final permit) => permit,
      ApprovalRequired(:final request) => gate.approve(request),
      CallRefused(:final reason) => throw StateError(reason),
    };
  }

  Future<ToolOutcome> execute(Tool tool, Json arguments) async {
    final permit = await permitFor(tool, arguments);
    return executor.execute(permit);
  }

  /// Runs with fake timers, so that timeouts take no real time.
  ToolOutcome executeWithin(Duration time, Tool tool, Json arguments) =>
      fakeAsync((async) {
        ToolOutcome? outcome;
        unawaited(execute(tool, arguments).then((value) => outcome = value));
        async.elapse(time);
        return outcome!;
      });

  List<AuditEvent> executionEvents() => fakeAsync((async) {
    late List<AuditEntry> entries;
    unawaited(log.entries().then((value) => entries = value));
    async.flushMicrotasks();
    return [
      for (final entry in entries)
        if (entry.data.containsKey('elapsedMs')) entry.event,
    ];
  });

  group('read', () {
    const arguments = {'day': 'Monday'};

    test('returns validated output', () async {
      final tool = FakeReadTool(
        (arguments) async => {
          'slots': ['${arguments['day']} 09:00'],
        },
      );
      final outcome = await execute(tool, arguments);

      expect((outcome as ToolSucceeded).output, {
        'slots': ['Monday 09:00'],
      });
      expect(executionEvents(), [
        AuditEvent.callStarted,
        AuditEvent.callSucceeded,
      ]);
    });

    test('is retried after an unexpected error', () async {
      late final FakeReadTool tool;
      tool = FakeReadTool((_) async {
        if (tool.calls < 3) throw StateError('connection lost');
        return {'slots': <Object?>[]};
      });

      expect(await execute(tool, arguments), isA<ToolSucceeded>());
      expect(tool.calls, 3);
    });

    test('fails after two retries that time out', () {
      final tool = FakeReadTool((_) => Completer<Json>().future);
      final outcome = executeWithin(
        const Duration(seconds: 30),
        tool,
        arguments,
      );

      expect(outcome, isA<ToolFailed>());
      expect(tool.calls, 3);
      expect(executionEvents(), [
        AuditEvent.callStarted,
        AuditEvent.callRetried,
        AuditEvent.callRetried,
        AuditEvent.callFailed,
      ]);
    });

    test('is not retried after a known error or invalid output', () async {
      final known = FakeReadTool((_) => throw const ToolException('No access'));
      expect(
        (await execute(known, arguments) as ToolFailed).message,
        'No access',
      );
      expect(known.calls, 1);

      final invalid = FakeReadTool((_) async => {'slots': 'none'});
      expect(await execute(invalid, arguments), isA<ToolFailed>());
      expect(invalid.calls, 1);
    });
  });

  group('write', () {
    const arguments = {'title': 'Standup'};

    test('runs once per permit', () async {
      final tool = FakeWriteTool();
      final permit = await permitFor(tool, arguments);

      expect(await executor.execute(permit), isA<ToolSucceeded>());
      await expectLater(executor.execute(permit), throwsStateError);
      expect(tool.titles, ['Standup']);
    });

    test('does not run if the start cannot be recorded', () async {
      final tool = FakeWriteTool();
      final permit = await permitFor(tool, arguments);
      store.failOn = {AuditEvent.callStarted};

      await expectLater(
        executor.execute(permit),
        throwsA(isA<AuditWriteException>()),
      );
      expect(tool.calls, 0);
    });

    test('reports a known error as a failure', () async {
      final tool = FakeWriteTool(
        onWrite: (_) => throw const ToolException('Slot taken'),
      );

      expect(await execute(tool, arguments), isA<ToolFailed>());
      expect(tool.calls, 1);
    });

    test('has an unknown outcome after a timeout, with no retry', () {
      final tool = FakeWriteTool(
        onWrite: (_) => Completer<WriteResult>().future,
      );
      final outcome = executeWithin(
        const Duration(minutes: 5),
        tool,
        arguments,
      );

      expect(outcome, isA<ToolOutcomeUnknown>());
      expect(tool.calls, 1);
      expect(executionEvents(), [
        AuditEvent.callStarted,
        AuditEvent.callOutcomeUnknown,
      ]);
    });

    test('has an unknown outcome after an unexpected error', () async {
      final tool = FakeWriteTool(onWrite: (_) => throw StateError('crash'));

      expect(await execute(tool, arguments), isA<ToolOutcomeUnknown>());
      expect(tool.calls, 1);
    });

    test('has an unknown outcome if the undo data is not JSON', () async {
      final tool = FakeWriteTool(
        onWrite: (_) async =>
            WriteResult(output: {'count': 1}, undoData: {'at': DateTime(2026)}),
      );

      expect(await execute(tool, arguments), isA<ToolOutcomeUnknown>());
    });

    test('records a late result that can still be undone', () {
      fakeAsync((async) {
        final result = Completer<WriteResult>();
        final undone = <Json>[];
        final tool = FakeWriteTool(
          onWrite: (_) => result.future,
          onUndo: (undoData) async => undone.add(undoData),
        );
        unawaited(execute(tool, arguments));
        async.elapse(const Duration(seconds: 11));
        result.complete(
          const WriteResult(output: {'count': 1}, undoData: {'id': 7}),
        );
        async.flushMicrotasks();

        late AuditEntry late;
        unawaited(log.entries().then((entries) => late = entries.last));
        async.flushMicrotasks();
        expect(late.event, AuditEvent.callFinishedLate);

        unawaited(executor.undo(late.sequence));
        async.flushMicrotasks();
        expect(undone, [
          {'id': 7},
        ]);
      });
    });

    test('records a late error', () {
      fakeAsync((async) {
        final result = Completer<WriteResult>();
        final tool = FakeWriteTool(onWrite: (_) => result.future);
        unawaited(execute(tool, arguments));
        async.elapse(const Duration(seconds: 11));
        result.completeError(StateError('connection lost'));
        async.flushMicrotasks();

        late AuditEntry late;
        unawaited(log.entries().then((entries) => late = entries.last));
        async.flushMicrotasks();
        expect(late.event, AuditEvent.callFinishedLate);
        expect(late.data['error'], contains('connection lost'));
      });
    });
  });

  test('an external call runs after approval and cannot be undone', () async {
    final tool = FakeExternalTool();
    final outcome = await execute(tool, {'text': 'Hello'}) as ToolSucceeded;

    expect(tool.calls, 1);
    await expectLater(executor.undo(outcome.entryId), throwsArgumentError);
  });

  group('undo', () {
    const arguments = {'title': 'Standup'};

    Future<int> write(FakeWriteTool tool) async =>
        (await execute(tool, arguments) as ToolSucceeded).entryId;

    test('reverses a write and keeps the original entry', () async {
      final tool = FakeWriteTool();
      final entryId = await write(tool);

      expect(await executor.undo(entryId), isA<ToolSucceeded>());
      expect(tool.titles, isEmpty);
      expect(
        [for (final entry in await log.entries()) entry.event],
        containsAllInOrder([
          AuditEvent.callSucceeded,
          AuditEvent.undoStarted,
          AuditEvent.undoSucceeded,
        ]),
      );
    });

    test('works once, also for two quick taps', () async {
      final entryId = await write(FakeWriteTool());
      final first = executor.undo(entryId);
      await expectLater(executor.undo(entryId), throwsStateError);
      await first;

      await expectLater(executor.undo(entryId), throwsStateError);
    });

    test('can be tried again after a known failure', () async {
      var fail = true;
      final entryId = await write(
        FakeWriteTool(
          onUndo: (_) async {
            if (fail) throw const ToolException('Locked');
          },
        ),
      );

      expect(await executor.undo(entryId), isA<ToolFailed>());
      fail = false;
      expect(await executor.undo(entryId), isA<ToolSucceeded>());
    });

    test('cannot be tried again after an unknown outcome', () async {
      final entryId = await write(
        FakeWriteTool(onUndo: (_) => throw StateError('crash')),
      );

      expect(await executor.undo(entryId), isA<ToolOutcomeUnknown>());
      await expectLater(executor.undo(entryId), throwsStateError);
    });

    test('is still possible when a write returned invalid output', () async {
      final tool = FakeWriteTool(
        onWrite: (_) async =>
            const WriteResult(output: {}, undoData: {'id': 7}),
      );
      expect(await execute(tool, arguments), isA<ToolOutcomeUnknown>());
      final entry = (await log.entries()).last;

      expect(await executor.undo(entry.sequence), isA<ToolSucceeded>());
    });

    test('needs an existing entry and a registered tool', () async {
      final entryId = await write(FakeWriteTool());
      await expectLater(executor.undo(99), throwsArgumentError);

      final withoutTool = GuardedExecutor(
        registry: ToolRegistry([]),
        auditLog: log,
      );
      await expectLater(withoutTool.undo(entryId), throwsStateError);
    });
  });
}
