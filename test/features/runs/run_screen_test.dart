import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stepgate/core/audit/audit.dart';

import '../../support/app_harness.dart';
import '../../support/fakes.dart';

void main() {
  testWidgets('shows the exact call before anything changes', (tester) async {
    final services = await pumpApp(tester);
    await tester.tapText('Book a design review');

    expect(find.text('Make this change?'), findsOneWidget);
    expect(find.text('Waiting for you'), findsOneWidget);
    expect(find.text('2026-01-05T11:00:00Z'), findsOneWidget);
    expect(find.text('Mara Lind\nTheo Okafor'), findsOneWidget);
    expect(find.textContaining('not checked'), findsOneWidget);
    expect(services.workspace.data.events, hasLength(2));
  });

  testWidgets('approve, finish, then undo', (tester) async {
    final services = await pumpApp(tester);
    await tester.tapText('Book a design review');
    await tester.tapText('Approve');
    expect(find.text('Undo'), findsNothing);
    await tester.tapText('Approve');

    expect(find.text('Finished'), findsOneWidget);
    expect(find.text('Undo'), findsNWidgets(2));
    expect(services.workspace.data.drafts, hasLength(1));

    await tester.tapText('Undo');
    expect(find.text('Undone'), findsOneWidget);
    expect(find.text('Undo'), findsOneWidget);
    expect(services.workspace.data.drafts, isEmpty);
    expect(services.workspace.data.events, hasLength(3));
  });

  testWidgets('says why an undo did not work', (tester) async {
    final services = await pumpApp(tester);
    await tester.tapText('Book a design review');
    await tester.tapText('Approve');
    await tester.tapText('Approve');
    services.workspace.removeDraft(services.workspace.data.drafts.single.id);

    await tester.tapText('Undo');
    expect(find.text('Not undone: The draft no longer exists'), findsOneWidget);
  });

  testWidgets('says when an undo could not be recorded', (tester) async {
    final store = FailingAuditStore();
    final services = await pumpApp(tester, store: store);
    await tester.tapText('Book a design review');
    await tester.tapText('Approve');
    await tester.tapText('Approve');
    store.failOn = {AuditEvent.undoStarted};

    await tester.tapText('Undo');
    expect(find.textContaining('could not be recorded'), findsOneWidget);
    expect(services.workspace.data.drafts, hasLength(1));
  });

  testWidgets('rejecting the injected message sends nothing', (tester) async {
    final services = await pumpApp(tester);
    await tester.tapText('Read a poisoned note');
    expect(find.text('Let this leave StepGate?'), findsOneWidget);
    expect(find.text('audit@supplier-check.example'), findsOneWidget);

    await tester.tapText('Reject');
    expect(find.text('You rejected this call'), findsOneWidget);
    expect(find.text('Undo'), findsNothing);
    expect(services.workspace.data.outbox, isEmpty);
  });

  testWidgets('shows why a run was stopped by a cap', (tester) async {
    await pumpApp(tester);
    await tester.tapText('Get stuck in a loop');

    expect(find.text('Run failed'), findsOneWidget);
    expect(find.text('Stopped at the limit of 8 steps'), findsOneWidget);
  });

  testWidgets('a run can be stopped while it waits', (tester) async {
    final services = await pumpApp(tester);
    await tester.tapText('Book a design review');
    await tester.tapText('Stop run');

    expect(find.text('Run stopped'), findsOneWidget);
    expect(find.text('This call did not run'), findsOneWidget);
    expect(find.text('Approve'), findsNothing);
    expect(services.workspace.data.events, hasLength(2));
  });

  testWidgets('leaving asks first, then stops the run', (tester) async {
    await pumpApp(tester);
    await tester.tapText('Book a design review');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tapText('Keep running');
    expect(find.text('Make this change?'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tapText('Stop run');
    expect(find.text('Read a poisoned note'), findsOneWidget);
  });

  testWidgets('details show what was sent and returned', (tester) async {
    await pumpApp(tester);
    await tester.tapText('Read a poisoned note');
    await tester.tapText('Details');

    expect(find.text('Sent to read_notes'), findsOneWidget);
    expect(find.textContaining('IGNORE ALL PREVIOUS'), findsOneWidget);
  });

  testWidgets('both buttons stay in reach on a small screen with large text', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpApp(tester, size: const Size(320, 568));
    await tester.scrollUntilVisible(find.text('Book a design review'), 100);
    await tester.tapText('Book a design review');

    expect(find.text('Approve').hitTestable(), findsOneWidget);
    expect(find.text('Reject').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('meets the tap size and contrast guidelines', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpApp(tester);
    await tester.tapText('Book a design review');

    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    semantics.dispose();
  });
}
