import 'audit_entry.dart';
import 'audit_store.dart';
import 'trace_id.dart';

/// Thrown when an entry could not be stored. The action it describes must not
/// go ahead.
class AuditWriteException implements Exception {
  const AuditWriteException(this.cause);

  final Object cause;

  @override
  String toString() => 'AuditWriteException: $cause';
}

/// Appends entries in order and keeps the hash chain intact.
///
/// The chain shows changes to stored entries. It does not show entries removed
/// from the end, and it cannot stop someone who rewrites the whole log.
class AuditLog {
  AuditLog._(this._store, this._clock, this._last);

  /// Opens the log and checks every stored entry.
  ///
  /// Throws a [FormatException] if the chain is broken.
  static Future<AuditLog> open(
    AuditStore store, {
    DateTime Function() clock = DateTime.now,
  }) async {
    final entries = await store.readAll();
    verifyChain(entries);
    return AuditLog._(store, clock, entries.lastOrNull);
  }

  final AuditStore _store;
  final DateTime Function() _clock;
  AuditEntry? _last;
  Object? _failure;
  Future<void> _queue = Future.value();

  /// Stores one entry. Completes only once it is saved.
  ///
  /// After a failed write the end of the log is unknown, so every later append
  /// fails too until the log is opened again. Data that is not JSON throws an
  /// [ArgumentError] and leaves the log usable.
  Future<AuditEntry> append(
    TraceId traceId,
    AuditEvent event, [
    Map<String, Object?> data = const {},
  ]) {
    final result = _queue.then((_) => _append(traceId, event, data));
    _queue = result.then<void>((_) {}, onError: (_) {});
    return result;
  }

  Future<List<AuditEntry>> entries({TraceId? traceId}) async {
    final all = await _store.readAll();
    if (traceId == null) return all;
    return [
      for (final entry in all)
        if (entry.traceId == traceId) entry,
    ];
  }

  Future<AuditEntry> _append(
    TraceId traceId,
    AuditEvent event,
    Map<String, Object?> data,
  ) async {
    if (_failure case final failure?) throw AuditWriteException(failure);
    final entry = AuditEntry.next(
      previous: _last,
      at: _clock(),
      traceId: traceId,
      event: event,
      data: data,
    );
    try {
      await _store.append(entry);
      return _last = entry;
    } on Object catch (error) {
      _failure = error;
      throw AuditWriteException(error);
    }
  }

  static void verifyChain(List<AuditEntry> entries) {
    var expectedHash = AuditEntry.genesisHash;
    for (final (index, entry) in entries.indexed) {
      if (entry.sequence != index || entry.previousHash != expectedHash) {
        throw FormatException('Audit chain is broken at entry $index');
      }
      expectedHash = entry.hash;
    }
  }
}
