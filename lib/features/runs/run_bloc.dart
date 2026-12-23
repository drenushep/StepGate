import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/audit/audit.dart';
import '../agent_runtime/agent_runtime.dart';

sealed class RunEvent {
  const RunEvent();
}

class RunStarted extends RunEvent {
  const RunStarted();
}

/// Names the request it answers, so a late tap cannot approve the next one.
class CallApproved extends RunEvent {
  const CallApproved(this.request);

  final ApprovalRequest request;
}

class CallRejected extends RunEvent {
  const CallRejected(this.request);

  final ApprovalRequest request;
}

class RunStopped extends RunEvent {
  const RunStopped();
}

class StepUndone extends RunEvent {
  const StepUndone(this.number);

  final int number;
}

class RunViewState {
  const RunViewState(this.run, {this.undoing = const {}, this.undoProblem});

  final RunSnapshot run;

  /// Numbers of the steps that are being undone now.
  final Set<int> undoing;

  /// Why the last undo did not work. Cleared by the next change.
  final String? undoProblem;
}

/// Connects one [AgentRun] to the screen. The rules stay in [AgentRun].
class RunBloc extends Bloc<RunEvent, RunViewState> {
  RunBloc(this._run) : super(RunViewState(_run.snapshot)) {
    on<RunStarted>(_onStarted);
    on<CallApproved>((event, _) => _run.approve(event.request));
    on<CallRejected>((event, _) => _run.reject(event.request));
    on<RunStopped>((_, _) => _run.cancel());
    on<StepUndone>(_onStepUndone);
  }

  final AgentRun _run;

  Future<void> _onStarted(RunStarted event, Emitter<RunViewState> emit) =>
      Future.wait([
        emit.forEach(
          _run.changes,
          onData: (run) => RunViewState(run, undoing: state.undoing),
        ),
        _run.start(),
      ]);

  Future<void> _onStepUndone(
    StepUndone event,
    Emitter<RunViewState> emit,
  ) async {
    final number = event.number;
    if (state.undoing.contains(number) || !_run.canUndo(number)) return;
    emit(RunViewState(state.run, undoing: {...state.undoing, number}));

    String? problem;
    try {
      problem = switch (await _run.undo(number)) {
        ToolSucceeded() => null,
        ToolFailed(:final message) => message,
        ToolOutcomeUnknown(:final message) => message,
      };
    } on AuditWriteException {
      problem = 'The undo could not be recorded in the log';
    }
    emit(
      RunViewState(
        _run.snapshot,
        undoing: {...state.undoing}..remove(number),
        undoProblem: problem,
      ),
    );
  }

  /// Leaving the screen ends the run.
  @override
  Future<void> close() {
    _run.close();
    return super.close();
  }
}
