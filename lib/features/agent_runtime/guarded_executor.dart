import 'dart:async';

import '../../core/audit/audit.dart';
import '../../core/security/security.dart';
import '../tools/tools.dart';
import 'permission_gate.dart';
import 'tool_registry.dart';

sealed class ToolOutcome {
  const ToolOutcome();
}

class ToolSucceeded extends ToolOutcome {
  const ToolSucceeded(this.output, {required this.entryId});

  final Map<String, Object?> output;

  /// Sequence number of the audit entry, for use with [GuardedExecutor.undo].
  final int entryId;
}

/// The call failed and changed nothing.
class ToolFailed extends ToolOutcome {
  const ToolFailed(this.message);

  final String message;
}

/// The call may or may not have made its change. The run must stop.
class ToolOutcomeUnknown extends ToolOutcome {
  const ToolOutcomeUnknown(this.message);

  final String message;
}

/// Runs tools. It accepts only an [ExecutionPermit], never a bare call.
///
/// Every start is recorded first. If that fails, the [AuditWriteException] is
/// passed on and the tool does not run. If only the result cannot be recorded,
/// the exception is also passed on, and the log shows a start with no result.
class GuardedExecutor {
  GuardedExecutor({
    required this._registry,
    required this._auditLog,
    this._policy = const RunPolicy(),
  });

  final ToolRegistry _registry;
  final AuditLog _auditLog;
  final RunPolicy _policy;
  final _undoing = <int>{};

  Future<ToolOutcome> execute(ExecutionPermit permit) async {
    final call = permit.redeem();
    final record = _Recorder(_auditLog, permit.traceId, {
      'callId': permit.callId,
      'tool': call.tool.name,
    });
    await record(AuditEvent.callStarted);

    return switch (call.tool) {
      final ReadTool tool => _read(tool, call.arguments, record),
      final WriteTool tool => _change(tool, record, () async {
        final result = await tool.write(call.arguments);
        return (
          output: result.output,
          undoData: frozenJsonMap(result.undoData),
        );
      }),
      final ExternalTool tool => _change(tool, record, () async {
        return (output: await tool.send(call.arguments), undoData: null);
      }),
    };
  }

  /// Reverses the write recorded in audit entry [entryId].
  ///
  /// Only the user may start this. A write can be undone once. If an undo is
  /// known to have changed nothing, it can be tried again.
  Future<ToolOutcome> undo(int entryId) async {
    if (!_undoing.add(entryId)) {
      throw StateError('This undo is already running');
    }
    try {
      return await _undo(entryId);
    } finally {
      _undoing.remove(entryId);
    }
  }

  Future<ToolOutcome> _read(
    ReadTool tool,
    Map<String, Object?> arguments,
    _Recorder record,
  ) async {
    for (var retries = 0; ; retries++) {
      try {
        final output = await Future.sync(() => tool.read(arguments))
            .timeout(_policy.toolTimeout);
        final valid = tool.output.validate('output', output);
        final entry = await record(AuditEvent.callSucceeded, {'output': valid});
        return ToolSucceeded(valid, entryId: entry.sequence);
      } on AuditWriteException {
        rethrow;
      } on ToolException catch (error) {
        return _failed(record, error.message, error);
      } on SchemaException catch (error) {
        return _failed(record, 'The tool returned invalid data', error);
      } on Object catch (error) {
        if (retries == _policy.maxReadRetries) {
          return _failed(record, 'The tool did not respond correctly', error);
        }
        await record(AuditEvent.callRetried, {'error': '$error'});
      }
    }
  }

  Future<ToolOutcome> _change(
    Tool tool,
    _Recorder record,
    Future<_Change> Function() run,
  ) async {
    final running = run();
    final _Change change;
    try {
      change = await running.timeout(
        _policy.toolTimeout,
        onTimeout: () => throw const _StillRunning(),
      );
    } on _StillRunning catch (error) {
      _recordLate(running, record);
      return _unknown(record, 'The tool did not answer in time', error);
    } on ToolException catch (error) {
      return _failed(record, error.message, error);
    } on Object catch (error) {
      return _unknown(record, 'The tool stopped unexpectedly', error);
    }

    final undoData = {'undoData': ?change.undoData};
    try {
      final valid = tool.output.validate('output', change.output);
      final entry = await record(AuditEvent.callSucceeded, {
        'output': valid,
        ...undoData,
      });
      return ToolSucceeded(valid, entryId: entry.sequence);
    } on SchemaException catch (error) {
      return _unknown(
        record,
        'The tool returned invalid data',
        error,
        undoData,
      );
    }
  }

  /// Adds the result of a timed-out change to the log. It goes nowhere else.
  void _recordLate(Future<_Change> running, _Recorder record) {
    running
        .then(
          (change) => record(AuditEvent.callFinishedLate, {
            'undoData': ?change.undoData,
          }),
          onError: (Object error) =>
              record(AuditEvent.callFinishedLate, {'error': '$error'}),
        )
        // The run is over, so a failed write has nobody left to stop.
        .ignore();
  }

  Future<ToolOutcome> _undo(int entryId) async {
    final entries = await _auditLog.entries();
    final target = entries
        .where((entry) => entry.sequence == entryId)
        .firstOrNull;
    final undoData = target?.data['undoData'];
    if (target == null || undoData is! Map<String, Object?>) {
      throw ArgumentError.value(entryId, 'entryId', 'cannot be undone');
    }
    final tool = _registry.find('${target.data['tool']}');
    if (tool is! WriteTool) {
      throw StateError('The tool that made this change is not available');
    }
    final lastUndo = entries
        .where((entry) => entry.data['undoOf'] == entryId)
        .lastOrNull;
    if (lastUndo != null && lastUndo.event != AuditEvent.undoFailed) {
      throw StateError('This change was already undone, or may have been');
    }

    final record = _Recorder(_auditLog, target.traceId, {
      'undoOf': entryId,
      'tool': tool.name,
    });
    await record(AuditEvent.undoStarted);
    try {
      await Future.sync(() => tool.undo(undoData)).timeout(_policy.toolTimeout);
    } on ToolException catch (error) {
      await record(AuditEvent.undoFailed, {'error': '$error'});
      return ToolFailed(error.message);
    } on Object catch (error) {
      await record(AuditEvent.undoOutcomeUnknown, {'error': '$error'});
      return const ToolOutcomeUnknown('The undo may not have finished');
    }
    final entry = await record(AuditEvent.undoSucceeded);
    return ToolSucceeded(const {}, entryId: entry.sequence);
  }

  Future<ToolFailed> _failed(
    _Recorder record,
    String message,
    Object error,
  ) async {
    await record(AuditEvent.callFailed, {'error': '$error'});
    return ToolFailed(message);
  }

  Future<ToolOutcomeUnknown> _unknown(
    _Recorder record,
    String message,
    Object error, [
    Map<String, Object?> data = const {},
  ]) async {
    await record(AuditEvent.callOutcomeUnknown, {'error': '$error', ...data});
    return ToolOutcomeUnknown(message);
  }
}

typedef _Change = ({
  Map<String, Object?> output,
  Map<String, Object?>? undoData,
});

class _StillRunning implements Exception {
  const _StillRunning();

  @override
  String toString() => 'timed out';
}

/// Adds the same details and the time since the start to each entry.
class _Recorder {
  _Recorder(this._log, this._traceId, this._details);

  final AuditLog _log;
  final TraceId _traceId;
  final Map<String, Object?> _details;
  final _elapsed = Stopwatch()..start();

  Future<AuditEntry> call(
    AuditEvent event, [
    Map<String, Object?> data = const {},
  ]) => _log.append(_traceId, event, {
    ..._details,
    'elapsedMs': _elapsed.elapsedMilliseconds,
    ...data,
  });
}
