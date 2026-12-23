import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/audit/audit.dart';

sealed class LogState {
  const LogState();
}

class LogLoading extends LogState {
  const LogLoading();
}

class LogLoaded extends LogState {
  LogLoaded(List<AuditEntry> entries)
    : entryCount = entries.length,
      runs = _groupByRun(entries);

  final int entryCount;

  /// The entries of each run, newest run first.
  final List<List<AuditEntry>> runs;

  static List<List<AuditEntry>> _groupByRun(List<AuditEntry> entries) {
    final runs = <TraceId, List<AuditEntry>>{};
    for (final entry in entries) {
      runs.putIfAbsent(entry.traceId, () => []).add(entry);
    }
    return List.unmodifiable(runs.values.toList().reversed);
  }
}

/// The stored entries do not match their hashes.
class LogChanged extends LogState {
  const LogChanged();
}

class LogUnreadable extends LogState {
  const LogUnreadable();
}

class LogCubit extends Cubit<LogState> {
  LogCubit(this._auditLog) : super(const LogLoading());

  final AuditLog _auditLog;

  /// Reads all entries and checks the chain again.
  Future<void> load() async {
    LogState next;
    try {
      final entries = await _auditLog.entries();
      AuditLog.verifyChain(entries);
      next = LogLoaded(entries);
    } on FormatException {
      next = const LogChanged();
    } on Object {
      next = const LogUnreadable();
    }
    if (!isClosed) emit(next);
  }
}
