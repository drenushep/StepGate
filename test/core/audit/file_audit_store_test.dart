import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/core/audit/audit.dart';
import 'package:stepgate/core/audit/file_audit_store.dart';

void main() {
  const trace = TraceId('trace-1');

  late Directory directory;
  late File file;

  setUp(() async {
    directory = await Directory.systemTemp.createTemp('audit');
    file = File('${directory.path}/audit.jsonl');
    final log = await AuditLog.open(FileAuditStore(file));
    await log.append(trace, AuditEvent.callProposed, {'title': 'Café'});
    await log.append(trace, AuditEvent.callStarted);
  });

  tearDown(() => directory.delete(recursive: true));

  test('entries survive being opened again', () async {
    final log = await AuditLog.open(FileAuditStore(file));
    final entries = await log.entries();

    expect(
      [for (final entry in entries) entry.event],
      [AuditEvent.callProposed, AuditEvent.callStarted],
    );
    expect(entries.first.data, {'title': 'Café'});
  });

  test('an edited entry is detected', () async {
    final text = await file.readAsString();
    await file.writeAsString(text.replaceFirst('Café', 'Cafe'));

    await expectLater(
      AuditLog.open(FileAuditStore(file)),
      throwsFormatException,
    );
  });

  test('an unreadable entry is detected', () async {
    await file.writeAsString('{"sequence":2}\n', mode: FileMode.append);

    await expectLater(
      AuditLog.open(FileAuditStore(file)),
      throwsFormatException,
    );
  });

  test('a line cut short by a crash is dropped', () async {
    await file.writeAsString('{"sequence":2,"ev', mode: FileMode.append);

    final log = await AuditLog.open(FileAuditStore(file));
    await log.append(trace, AuditEvent.callSucceeded);

    final reopened = await AuditLog.open(FileAuditStore(file));
    expect(await reopened.entries(), hasLength(3));
  });

  test('a log that is set aside is kept as another file', () async {
    final old = await file.readAsString();
    await FileAuditStore(file).setAside(DateTime.utc(2026));

    expect(await FileAuditStore(file).readAll(), isEmpty);
    expect(await File(directory.listSync().single.path).readAsString(), old);
    await FileAuditStore(file).setAside(DateTime.utc(2026));
  });
}
