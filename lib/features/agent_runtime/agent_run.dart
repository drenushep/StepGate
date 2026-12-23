import 'dart:async';

import 'package:clock/clock.dart';

import '../../core/audit/audit.dart';
import '../../core/security/security.dart';
import 'guarded_executor.dart';
import 'permission_gate.dart';
import 'planner.dart';
import 'run_snapshot.dart';
import 'run_state.dart';
import 'run_step.dart';
import 'tool_registry.dart';

/// One run of the agent, from prompt to final state.
///
/// This class knows nothing about Flutter. The rules are in ADR-001.
class AgentRun {
  AgentRun({
    required this.prompt,
    required this._planner,
    required ToolRegistry registry,
    required this._auditLog,
    this.policy = const RunPolicy(),
    TraceId? traceId,
  }) : traceId = traceId ?? TraceId.random(),
       _executor = GuardedExecutor(
         registry: registry,
         auditLog: _auditLog,
         policy: policy,
       ) {
    _gate = PermissionGate(
      traceId: this.traceId,
      registry: registry,
      auditLog: _auditLog,
      policy: policy,
      clock: clock.now,
    );
  }

  final String prompt;
  final RunPolicy policy;
  final TraceId traceId;
  final Planner _planner;
  final AuditLog _auditLog;
  final GuardedExecutor _executor;
  late final PermissionGate _gate;

  final _changes = StreamController<RunSnapshot>.broadcast();
  final _steps = <RunStep>[];
  final _observations = <Observation>[];
  final _activeTime = clock.stopwatch();
  Timer? _runTimer;
  Completer<_Answer>? _answer;
  Future<void> _lastStateSaved = Future.value();
  String? _lastFingerprint;
  int _identicalCalls = 0;

  RunState _state = RunState.idle;
  ApprovalRequest? _pendingApproval;
  String? _finalAnswer;
  String? _stopReason;

  /// Sends a snapshot after every change, until [close] is called.
  Stream<RunSnapshot> get changes => _changes.stream;

  RunSnapshot get snapshot => RunSnapshot(
    prompt: prompt,
    state: _state,
    steps: _steps,
    pendingApproval: _pendingApproval,
    finalAnswer: _finalAnswer,
    stopReason: _stopReason,
  );

  /// Runs until a final state is reached. Can be called once.
  Future<void> start() async {
    if (_state != RunState.idle) throw StateError('This run already started');
    final started = _enter(RunState.planning);
    _resumeTime();
    try {
      await started;
      await _loop();
    } on AuditWriteException {
      _end(RunState.failed, 'The audit log could not be written');
    } on Object {
      _end(RunState.failed, 'Something went wrong inside StepGate');
      rethrow;
    } finally {
      await _lastStateSaved;
    }
  }

  /// Does nothing unless [request] is the one that is waiting now.
  void approve(ApprovalRequest request) {
    if (identical(request, _pendingApproval)) _decide(_Answer.approved);
  }

  /// Does nothing unless [request] is the one that is waiting now.
  void reject(ApprovalRequest request) {
    if (identical(request, _pendingApproval)) _decide(_Answer.rejected);
  }

  /// Ends the run at once. A call that has already started cannot be recalled.
  void cancel() {
    if (_state != RunState.idle) _end(RunState.aborted, 'You stopped this run');
  }

  /// Whether step [number] can be undone now.
  bool canUndo(int number) => _state.isFinal && _steps[number - 1].canUndo;

  /// Reverses the change made in step [number], after the run has ended.
  ///
  /// Throws an [AuditWriteException] if the undo cannot be recorded.
  Future<ToolOutcome> undo(int number) async {
    final index = number - 1;
    if (!canUndo(number)) {
      throw StateError('Step $number cannot be undone now');
    }
    final outcome = await _executor.undo(_steps[index].entryId!);
    _updateStep(index, switch (outcome) {
      ToolSucceeded() => _steps[index].copyWith(status: StepStatus.undone),
      ToolFailed(:final message) => _steps[index].copyWith(message: message),
      ToolOutcomeUnknown(:final message) => _steps[index].copyWith(
        status: StepStatus.unknown,
        message: message,
      ),
    });
    return outcome;
  }

  /// Ends the run and the stream of changes.
  void close() {
    cancel();
    unawaited(_changes.close());
  }

  Future<void> _loop() async {
    while (!_state.isFinal) {
      final PlannerMove move;
      try {
        move = await _planner
            .next(PlannerContext(prompt: prompt, observations: _observations))
            .timeout(policy.plannerTimeout);
      } on TimeoutException {
        return _end(RunState.failed, 'The planner did not answer in time');
      } on Object {
        return _end(RunState.failed, 'The planner stopped unexpectedly');
      }
      if (_state.isFinal) return;

      switch (move) {
        case FinalAnswer(:final text):
          _finalAnswer = text;
          return _end(RunState.completed);
        case ProposeCall(:final proposal):
          if (_capReached(proposal) case final reason?) {
            return _end(RunState.failed, reason);
          }
          await _handle(proposal);
      }
    }
  }

  String? _capReached(ToolProposal proposal) {
    if (_steps.length == policy.maxSteps) {
      return 'Stopped at the limit of ${policy.maxSteps} steps';
    }
    final fingerprint = _fingerprint(proposal);
    _identicalCalls = fingerprint == _lastFingerprint ? _identicalCalls + 1 : 1;
    _lastFingerprint = fingerprint;
    return _identicalCalls > policy.maxIdenticalCalls
        ? 'Stopped because the planner kept repeating the same call'
        : null;
  }

  Future<void> _handle(ToolProposal proposal) async {
    final index = _steps.length;
    _steps.add(
      RunStep(
        number: index + 1,
        toolName: proposal.toolName,
        arguments: loggableJson(proposal.arguments),
      ),
    );
    _notify();

    final decision = await _gate.submit(proposal);
    if (_state.isFinal) return;
    switch (decision) {
      case CallRefused(:final reason):
        _finishStep(index, StepStatus.refused, reason);
        await _backToPlanning();
      case CallPermitted(:final permit):
        await _execute(index, permit);
      case ApprovalRequired(:final request):
        await _askUser(index, request);
    }
  }

  Future<void> _askUser(int index, ApprovalRequest request) async {
    final answer = _answer = Completer<_Answer>();
    final expiry = Timer(policy.approvalLifetime, () {
      _decide(_Answer.expired);
    });
    _pauseTime();
    _pendingApproval = request;
    _steps[index] = _steps[index].copyWith(
      tier: request.call.tool.tier,
      status: StepStatus.awaitingApproval,
    );
    await _enter(RunState.awaitingApproval);

    final given = await answer.future;
    expiry.cancel();
    if (_state.isFinal) return;
    try {
      switch (given) {
        case _Answer.approved:
          final permit = await _gate.approve(request);
          if (_state.isFinal) return;
          _pendingApproval = null;
          _resumeTime();
          await _execute(index, permit);
        case _Answer.rejected:
          await _gate.reject(request);
          if (_state.isFinal) return;
          _pendingApproval = null;
          _resumeTime();
          _finishStep(index, StepStatus.rejected, 'You rejected this call');
          await _backToPlanning();
        case _Answer.expired:
          await _gate.expire(request);
          throw const ApprovalExpiredException();
        case _Answer.runEnded:
          return;
      }
    } on ApprovalExpiredException {
      _end(RunState.aborted, 'The approval request expired');
    }
  }

  Future<void> _execute(int index, ExecutionPermit permit) async {
    _steps[index] = _steps[index].copyWith(
      tier: permit.tier,
      status: StepStatus.running,
    );
    await _enter(RunState.executingTool);
    if (_state.isFinal) return;

    // The step is updated even if the run has ended meanwhile, so that the user
    // sees what became of the call. The planner is not told.
    switch (await _executor.execute(permit)) {
      case ToolSucceeded(:final output, :final entryId):
        _updateStep(
          index,
          _steps[index].copyWith(
            status: StepStatus.succeeded,
            output: output,
            entryId: entryId,
          ),
        );
        _observe(index, ObservationKind.succeeded, output);
      case ToolFailed(:final message):
        _finishStep(index, StepStatus.failed, message);
      case ToolOutcomeUnknown(:final message):
        _updateStep(
          index,
          _steps[index].copyWith(status: StepStatus.unknown, message: message),
        );
        return _end(
          RunState.failed,
          'It is not known whether the last change was made',
        );
    }
    if (!_state.isFinal) await _backToPlanning();
  }

  /// Records a step that did nothing, and tells the planner why.
  void _finishStep(int index, StepStatus status, String message) {
    _updateStep(
      index,
      _steps[index].copyWith(status: status, message: message),
    );
    _observe(index, switch (status) {
      StepStatus.refused => ObservationKind.refused,
      StepStatus.rejected => ObservationKind.rejected,
      _ => ObservationKind.failed,
    }, message);
  }

  void _observe(int index, ObservationKind kind, Object? content) {
    final toolName = _steps[index].toolName;
    _observations.add(
      Observation(
        toolName: toolName,
        kind: kind,
        content: UntrustedText(toolName, content),
      ),
    );
  }

  void _updateStep(int index, RunStep step) {
    _steps[index] = step;
    _notify();
  }

  void _decide(_Answer answer) {
    final waiting = _answer;
    if (waiting != null && !waiting.isCompleted) waiting.complete(answer);
  }

  Future<void> _backToPlanning() => _enter(RunState.planning);

  /// Shows the new state at once. Completes when it is recorded.
  Future<void> _enter(RunState next, {String? reason}) async {
    final from = _state;
    if (!from.canMoveTo(next)) {
      throw StateError('A run cannot move from ${from.name} to ${next.name}');
    }
    _state = next;
    _notify();
    // Both are queued at once, so a later state cannot get in between.
    await Future.wait([
      if (from == RunState.idle)
        _auditLog.append(traceId, AuditEvent.runStarted, {'prompt': prompt}),
      _auditLog.append(traceId, AuditEvent.stateChanged, {
        'from': from.name,
        'to': next.name,
        'reason': ?reason,
      }),
    ]);
  }

  void _end(RunState finalState, [String? reason]) {
    if (_state.isFinal) return;
    _pauseTime();
    _pendingApproval = null;
    _stopReason = reason;
    if (_steps.lastOrNull case final step?) {
      _steps.last = switch (step.status) {
        StepStatus.checking || StepStatus.awaitingApproval => step.copyWith(
          status: StepStatus.stopped,
          message: 'This call did not run',
        ),
        StepStatus.running when step.tier!.needsApproval => step.copyWith(
          status: StepStatus.unknown,
          message: 'The run ended before this call finished',
        ),
        StepStatus.running => step.copyWith(
          status: StepStatus.stopped,
          message: 'The run ended before this call finished',
        ),
        _ => step,
      };
    }
    // The run is over either way. If this entry is lost, the next launch finds
    // the run unfinished and marks it as aborted.
    _lastStateSaved = _enter(
      finalState,
      reason: reason,
    ).then((_) {}, onError: (_) {});
    _decide(_Answer.runEnded);
  }

  void _resumeTime() {
    _activeTime.start();
    _runTimer = Timer(policy.maxRunTime - _activeTime.elapsed, () {
      _end(
        RunState.failed,
        'Stopped at the limit of ${policy.maxRunTime.inSeconds} seconds',
      );
    });
  }

  void _pauseTime() {
    _activeTime.stop();
    _runTimer?.cancel();
  }

  static String _fingerprint(ToolProposal proposal) =>
      canonicalJson([proposal.toolName, loggableJson(proposal.arguments)]);

  /// A call can finish after the run is closed. The audit log still has it.
  void _notify() {
    if (!_changes.isClosed) _changes.add(snapshot);
  }
}

enum _Answer { approved, rejected, expired, runEnded }
