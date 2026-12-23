import 'dart:convert';
import 'dart:io';

import 'audit_entry.dart';
import 'audit_store.dart';

/// Keeps the log as one JSON object per line.
///
/// Not exported from `audit.dart`, because `dart:io` files do not work on web.
class FileAuditStore implements AuditStore {
  FileAuditStore(this._file);

  final File _file;

  @override
  Future<void> append(AuditEntry entry) async {
    await _file.writeAsString(
      '${jsonEncode(entry.toJson())}\n',
      mode: FileMode.append,
      flush: true,
    );
  }

  @override
  Future<List<AuditEntry>> readAll() async {
    if (!await _file.exists()) return const [];
    final bytes = await _file.readAsBytes();
    final end = bytes.lastIndexOf(0x0A) + 1;
    if (end < bytes.length) await _dropUnfinishedLine(end);

    return [
      for (final line in const LineSplitter().convert(
        utf8.decode(bytes.sublist(0, end)),
      ))
        AuditEntry.fromJson(jsonDecode(line) as Map<String, Object?>),
    ];
  }

  /// Removes a line cut short by a crash. Its [append] never completed, so no
  /// call was run on the strength of it.
  Future<void> _dropUnfinishedLine(int end) async {
    final file = await _file.open(mode: FileMode.append);
    try {
      await file.truncate(end);
      await file.flush();
    } finally {
      await file.close();
    }
  }

  /// Renames the file, so that a damaged log is kept but no longer used.
  Future<void> setAside(DateTime now) async {
    if (!await _file.exists()) return;
    await _file.rename('${_file.path}.${now.millisecondsSinceEpoch}.old');
  }
}
