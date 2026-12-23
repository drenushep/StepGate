import '../../core/audit/audit.dart';
import 'run_state.dart';

/// Marks runs that never reached a final state as aborted.
///
/// Call this once at launch, before any new run starts. Returns how many runs
/// were marked.
Future<int> abortInterruptedRuns(AuditLog log) async {
  final open = <TraceId, String>{};
  for (final entry in await log.entries()) {
    if (entry.event == AuditEvent.runStarted) {
      open[entry.traceId] = RunState.planning.name;
    } else if (entry.event == AuditEvent.stateChanged) {
      final state = RunState.values.byName(entry.data['to']! as String);
      if (state.isFinal) {
        open.remove(entry.traceId);
      } else {
        open[entry.traceId] = state.name;
      }
    }
  }
  for (final MapEntry(key: traceId, value: from) in open.entries) {
    await log.append(traceId, AuditEvent.stateChanged, {
      'from': from,
      'to': RunState.aborted.name,
      'reason': 'The app was closed during the run',
    });
  }
  return open.length;
}
