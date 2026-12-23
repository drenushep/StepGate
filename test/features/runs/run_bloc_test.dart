import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/core/audit/audit.dart';
import 'package:stepgate/features/agent_runtime/agent_runtime.dart';
import 'package:stepgate/features/runs/run_bloc.dart';

import '../../support/fakes.dart';

void main() {
  late FailingAuditStore store;
  late AuditLog log;
  late FakeWriteTool write;

  setUp(() async {
    store = FailingAuditStore();
    log = await AuditLog.open(store);
    write = FakeWriteTool();
  });

  RunBloc build() => RunBloc(
    AgentRun(
      prompt: 'Plan a standup',
      planner: FakePlanner([
        propose('create_event', {'title': 'Standup'}),
        answer('Done'),
      ]),
      registry: ToolRegistry([write]),
      auditLog: log,
    ),
  );

  Future<ApprovalRequest> startAndWait(RunBloc bloc) async {
    bloc.add(const RunStarted());
    final waiting = await bloc.stream.firstWhere(
      (state) => state.run.pendingApproval != null,
    );
    return waiting.run.pendingApproval!;
  }

  Future<void> finish(RunBloc bloc) async {
    bloc.add(CallApproved(await startAndWait(bloc)));
    await bloc.stream.firstWhere((state) => state.run.state.isFinal);
  }

  /// The states in order, without repeats.
  List<RunState> path(List<RunViewState> states) {
    final result = <RunState>[];
    for (final RunViewState(run: RunSnapshot(:state)) in states) {
      if (result.lastOrNull != state) result.add(state);
    }
    return result;
  }

  test('starts idle', () async {
    final bloc = build();
    expect(bloc.state.run.state, RunState.idle);
    expect(bloc.state.run.prompt, 'Plan a standup');
    await bloc.close();
  });

  final seen = <RunViewState>[];

  blocTest<RunBloc, RunViewState>(
    'shows each state of an approved run',
    build: build,
    setUp: seen.clear,
    act: (bloc) async {
      final subscription = bloc.stream.listen(seen.add);
      await finish(bloc);
      await subscription.cancel();
    },
    verify: (_) {
      expect(path(seen), [
        RunState.planning,
        RunState.awaitingApproval,
        RunState.executingTool,
        RunState.planning,
        RunState.completed,
      ]);
      expect(write.titles, ['Standup']);
    },
  );

  blocTest<RunBloc, RunViewState>(
    'a rejected call does not run',
    build: build,
    act: (bloc) async {
      bloc.add(CallRejected(await startAndWait(bloc)));
      await bloc.stream.firstWhere((state) => state.run.state.isFinal);
    },
    verify: (bloc) {
      expect(bloc.state.run.steps.single.status, StepStatus.rejected);
      expect(write.calls, 0);
    },
  );

  blocTest<RunBloc, RunViewState>(
    'stopping ends the run',
    build: build,
    act: (bloc) async {
      await startAndWait(bloc);
      bloc.add(const RunStopped());
      await bloc.stream.firstWhere((state) => state.run.state.isFinal);
    },
    verify: (bloc) {
      expect(bloc.state.run.state, RunState.aborted);
      expect(write.calls, 0);
    },
  );

  test('closing the bloc ends the run', () async {
    final bloc = build();
    await startAndWait(bloc);
    await bloc.close();

    final last = (await log.entries()).last;
    expect(last.event, AuditEvent.stateChanged);
    expect(last.data['to'], 'aborted');
  });

  group('undo', () {
    test('works once for two quick taps', () async {
      final bloc = build();
      await finish(bloc);
      bloc
        ..add(const StepUndone(1))
        ..add(const StepUndone(1));
      expect((await bloc.stream.first).undoing, {1});
      final done = await bloc.stream.firstWhere(
        (state) => state.undoing.isEmpty,
      );

      expect(done.run.steps.single.status, StepStatus.undone);
      expect(done.undoProblem, isNull);
      expect(write.titles, isEmpty);
      await bloc.close();
    });

    test('is ignored during the run', () async {
      final bloc = build();
      await startAndWait(bloc);
      bloc.add(const StepUndone(1));
      await pumpEventQueue();

      expect(bloc.state.undoing, isEmpty);
      await bloc.close();
    });

    test('reports a problem', () async {
      final bloc = build();
      await finish(bloc);
      store.failOn = {AuditEvent.undoStarted};
      bloc.add(const StepUndone(1));
      final failed = await bloc.stream.firstWhere(
        (state) => state.undoProblem != null,
      );

      expect(failed.undoProblem, contains('could not be recorded'));
      expect(write.titles, ['Standup']);
      await bloc.close();
    });
  });
}
