import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/core/audit/audit.dart';
import 'package:stepgate/features/log/log_cubit.dart';

class _BrokenStore extends InMemoryAuditStore {
  Object? error;

  @override
  Future<List<AuditEntry>> readAll() async {
    if (error case final error?) throw error;
    return super.readAll();
  }
}

void main() {
  late _BrokenStore store;
  late AuditLog log;

  setUp(() async {
    store = _BrokenStore();
    log = await AuditLog.open(store);
  });

  blocTest<LogCubit, LogState>(
    'groups entries by run, newest run first',
    build: () => LogCubit(log),
    act: (cubit) async {
      await log.append(const TraceId('old'), AuditEvent.runStarted);
      await log.append(const TraceId('new'), AuditEvent.runStarted);
      await log.append(const TraceId('old'), AuditEvent.callProposed);
      await cubit.load();
    },
    verify: (cubit) {
      final LogLoaded(:entryCount, :runs) = cubit.state as LogLoaded;
      expect(entryCount, 3);
      expect([for (final run in runs) run.first.traceId.value], ['new', 'old']);
      expect(runs.last, hasLength(2));
    },
  );

  blocTest<LogCubit, LogState>(
    'tells a changed log from an unreadable one',
    build: () => LogCubit(log),
    act: (cubit) async {
      store.error = const FormatException('changed');
      await cubit.load();
      store.error = StateError('no access');
      await cubit.load();
    },
    expect: () => [isA<LogChanged>(), isA<LogUnreadable>()],
  );
}
