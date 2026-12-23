import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/core/audit/audit.dart';

import '../../support/fakes.dart';

void main() {
  const trace = TraceId('trace-1');
  final now = DateTime.utc(2026, 1, 5, 9);

  late InMemoryAuditStore store;
  late AuditLog log;

  setUp(() async {
    store = InMemoryAuditStore();
    log = await AuditLog.open(store, clock: () => now);
  });

  test('numbers and links entries', () async {
    final first = await log.append(trace, AuditEvent.callProposed, {'a': 1});
    final second = await log.append(trace, AuditEvent.callStarted);

    expect(first.sequence, 0);
    expect(first.previousHash, AuditEntry.genesisHash);
    expect(first.at, now);
    expect(second.sequence, 1);
    expect(second.previousHash, first.hash);
  });

  test('keeps the order of appends made at the same time', () async {
    await Future.wait([
      for (var i = 0; i < 20; i++)
        log.append(trace, AuditEvent.callProposed, {'i': i}),
    ]);

    final entries = await log.entries();
    expect([
      for (final entry in entries) entry.data['i'],
    ], List.generate(20, (i) => i));
    expect(() => AuditLog.verifyChain(entries), returnsNormally);
  });

  test('filters by trace ID', () async {
    await log.append(trace, AuditEvent.callProposed);
    await log.append(const TraceId('trace-2'), AuditEvent.callProposed);

    expect(await log.entries(), hasLength(2));
    expect(await log.entries(traceId: trace), hasLength(1));
  });

  test('continues the chain after being opened again', () async {
    final first = await log.append(trace, AuditEvent.callProposed);
    final reopened = await AuditLog.open(store);
    final second = await reopened.append(trace, AuditEvent.callStarted);

    expect(second.previousHash, first.hash);
  });

  test('refuses to open when an entry is missing or moved', () async {
    for (var i = 0; i < 3; i++) {
      await log.append(trace, AuditEvent.callProposed, {'i': i});
    }
    final [a, b, c] = await store.readAll();

    expect(() => AuditLog.verifyChain([a, c]), throwsFormatException);
    expect(() => AuditLog.verifyChain([b, a, c]), throwsFormatException);
    expect(() => AuditLog.verifyChain([b, c]), throwsFormatException);
  });

  test('refuses an entry that was rewritten with a valid hash', () async {
    await log.append(trace, AuditEvent.approvalRejected);
    final last = await log.append(trace, AuditEvent.callProposed);
    final forged = AuditEntry.next(
      previous: null,
      at: now,
      traceId: trace,
      event: AuditEvent.approvalGranted,
      data: const {},
    );

    expect(() => AuditLog.verifyChain([forged, last]), throwsFormatException);
  });

  test('stays closed after a failed write', () async {
    final failing = FailingAuditStore();
    final log = await AuditLog.open(failing);
    failing.failOn = {AuditEvent.callStarted};

    await expectLater(
      log.append(trace, AuditEvent.callStarted),
      throwsA(isA<AuditWriteException>()),
    );
    await expectLater(
      log.append(trace, AuditEvent.callProposed),
      throwsA(
        isA<AuditWriteException>().having(
          (e) => e.toString(),
          'text',
          contains('disk full'),
        ),
      ),
    );
    expect(await log.entries(), isEmpty);
  });

  test('data that is not JSON is refused without closing the log', () async {
    await expectLater(
      log.append(trace, AuditEvent.callProposed, {'at': now}),
      throwsArgumentError,
    );
    await log.append(trace, AuditEvent.callProposed);

    expect(await log.entries(), hasLength(1));
  });

  test('random trace IDs are 128-bit and differ', () {
    final a = TraceId.random();

    expect(a.value, matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(a, isNot(TraceId.random()));
  });
}
