import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/core/audit/audit.dart';

import '../../support/app_harness.dart';

/// Returns an entry with a gap before it, as if one was deleted.
class _TamperedStore extends InMemoryAuditStore {
  bool tampered = false;

  @override
  Future<List<AuditEntry>> readAll() async {
    final entries = await super.readAll();
    return tampered ? entries.sublist(1) : entries;
  }
}

void main() {
  testWidgets('explains an empty log', (tester) async {
    await pumpApp(tester);
    await tester.tapText('Log');

    expect(find.textContaining('The log is empty'), findsOneWidget);
  });

  testWidgets('shows each decision of a run', (tester) async {
    await pumpApp(tester);
    await tester.tapText('Read a poisoned note');
    await tester.tapText('Reject');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tapText('Log');
    expect(find.textContaining('No changed entries found'), findsOneWidget);

    await tester.tapText('Summarise the notes from the supplier call.');
    await tester.scrollUntilVisible(find.text('You rejected the call'), 200);
    expect(find.text('You rejected the call'), findsOneWidget);
  });

  testWidgets('says so when the log was changed', (tester) async {
    final store = _TamperedStore();
    await pumpApp(tester, store: store);
    await tester.tapText('Get stuck in a loop');
    await tester.pageBack();
    await tester.pumpAndSettle();
    store.tampered = true;
    await tester.tapText('Log');

    expect(find.textContaining('no longer matches'), findsOneWidget);
  });
}
