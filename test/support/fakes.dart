import 'package:stepgate/core/audit/audit.dart';

/// Fails when asked to store one of the events in [failOn].
class FailingAuditStore extends InMemoryAuditStore {
  Set<AuditEvent> failOn = {};

  @override
  Future<void> append(AuditEntry entry) async {
    if (failOn.contains(entry.event)) throw StateError('disk full');
    await super.append(entry);
  }
}
