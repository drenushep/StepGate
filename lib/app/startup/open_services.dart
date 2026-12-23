import '../../core/audit/audit.dart';
import '../../features/agent_runtime/agent_runtime.dart';
import '../../features/tools/tools.dart';
import '../app_services.dart';
import 'audit_storage.dart';

/// Opens the log, checks it, and closes any run the last session left open.
Future<AppServices> openServices({bool setAsideOldLog = false}) async {
  final log = await AuditLog.open(
    await openAuditStore(setAsideOldLog: setAsideOldLog),
  );
  await abortInterruptedRuns(log);
  return AppServices(
    auditLog: log,
    workspace: Workspace.sample(DateTime.now()),
  );
}
