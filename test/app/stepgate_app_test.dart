import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stepgate/app/app_services.dart';
import 'package:stepgate/app/stepgate_app.dart';
import 'package:stepgate/core/audit/audit.dart';
import 'package:stepgate/features/tools/tools.dart';

import '../support/app_harness.dart';

void main() {
  testWidgets('opens on the list of tasks', (tester) async {
    await pumpApp(tester);

    expect(find.text('Book a design review'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
  });

  testWidgets('uses a side rail on wide screens', (tester) async {
    await pumpApp(tester, size: const Size(1200, 800));

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  group('at startup', () {
    Future<AppServices> services() async => AppServices(
      auditLog: await AuditLog.open(InMemoryAuditStore()),
      workspace: Workspace.sample(DateTime(2026)),
    );

    testWidgets('a changed log blocks the app until it is set aside', (
      tester,
    ) async {
      await tester.pumpWidget(
        StepGateApp(
          openServices: ({bool setAsideOldLog = false}) async => setAsideOldLog
              ? await services()
              : throw const FormatException('changed'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Book a design review'), findsNothing);

      await tester.tapText('Start a new log');
      expect(find.text('Book a design review'), findsOneWidget);
    });

    testWidgets('a log that cannot be opened can be tried again', (
      tester,
    ) async {
      var attempts = 0;
      await tester.pumpWidget(
        StepGateApp(
          openServices: ({bool setAsideOldLog = false}) async {
            expect(setAsideOldLog, isFalse);
            if (++attempts == 1) throw StateError('disk full');
            return services();
          },
        ),
      );
      await tester.pumpAndSettle();

      await tester.tapText('Try again');
      expect(find.text('Book a design review'), findsOneWidget);
    });
  });
}
