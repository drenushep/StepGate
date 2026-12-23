import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../../core/audit/audit.dart';
import '../../core/audit/file_audit_store.dart';

Future<AuditStore> openAuditStore({bool setAsideOldLog = false}) async {
  final directory = await getApplicationSupportDirectory();
  final store = FileAuditStore(File('${directory.path}/audit_log.jsonl'));
  if (setAsideOldLog) await store.setAside(DateTime.now());
  return store;
}
