import '../../core/audit/audit.dart';

/// The web version keeps its log in memory, so it is lost on reload.
Future<AuditStore> openAuditStore({bool setAsideOldLog = false}) async =>
    InMemoryAuditStore();
