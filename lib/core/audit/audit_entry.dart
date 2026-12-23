import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../security/canonical_json.dart';
import 'trace_id.dart';

enum AuditEvent {
  runStarted,
  stateChanged,
  callProposed,
  callRefused,
  approvalRequested,
  approvalGranted,
  approvalRejected,
  approvalExpired,
  callStarted,
  callRetried,
  callSucceeded,
  callFailed,
  callOutcomeUnknown,

  /// A result that arrived after the call had already timed out.
  callFinishedLate,

  undoStarted,
  undoSucceeded,
  undoFailed,
  undoOutcomeUnknown,
}

/// One line of the audit log.
///
/// Each entry includes the hash of the one before it, so changing, removing or
/// reordering earlier entries breaks the chain.
class AuditEntry {
  AuditEntry._({
    required this.sequence,
    required this.at,
    required this.traceId,
    required this.event,
    required this.data,
    required this.previousHash,
  });

  factory AuditEntry.next({
    required AuditEntry? previous,
    required DateTime at,
    required TraceId traceId,
    required AuditEvent event,
    required Map<String, Object?> data,
  }) {
    return AuditEntry._(
      sequence: previous == null ? 0 : previous.sequence + 1,
      at: at.toUtc(),
      traceId: traceId,
      event: event,
      data: frozenJsonMap(data),
      previousHash: previous?.hash ?? genesisHash,
    );
  }

  /// Reads an entry back and checks it against its stored hash.
  factory AuditEntry.fromJson(Map<String, Object?> json) {
    final AuditEntry entry;
    try {
      entry = AuditEntry._(
        sequence: json['sequence']! as int,
        at: DateTime.parse(json['at']! as String),
        traceId: TraceId(json['traceId']! as String),
        event: AuditEvent.values.byName(json['event']! as String),
        data: frozenJsonMap(json['data']! as Map<String, Object?>),
        previousHash: json['previousHash']! as String,
      );
    } on Object catch (error) {
      throw FormatException('Unreadable audit entry: $error');
    }
    if (entry.hash != json['hash']) {
      throw FormatException('Audit entry ${entry.sequence} was changed');
    }
    return entry;
  }

  static final genesisHash = '0' * 64;

  final int sequence;
  final DateTime at;
  final TraceId traceId;
  final AuditEvent event;
  final Map<String, Object?> data;
  final String previousHash;

  late final String hash = sha256
      .convert(utf8.encode(canonicalJson(_content)))
      .toString();

  Map<String, Object?> toJson() => {..._content, 'hash': hash};

  Map<String, Object?> get _content => {
    'sequence': sequence,
    'at': at.toIso8601String(),
    'traceId': traceId.value,
    'event': event.name,
    'data': data,
    'previousHash': previousHash,
  };
}
