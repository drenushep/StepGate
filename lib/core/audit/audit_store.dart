import 'audit_entry.dart';

/// Where audit entries are kept. There is deliberately no update or delete.
abstract interface class AuditStore {
  /// Completes only once [entry] is stored.
  Future<void> append(AuditEntry entry);

  /// Returns all entries, oldest first.
  Future<List<AuditEntry>> readAll();
}

class InMemoryAuditStore implements AuditStore {
  final _entries = <AuditEntry>[];

  @override
  Future<void> append(AuditEntry entry) async => _entries.add(entry);

  @override
  Future<List<AuditEntry>> readAll() async => List.unmodifiable(_entries);
}
