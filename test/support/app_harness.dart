import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:stepgate/app/app_services.dart';
import 'package:stepgate/app/stepgate_app.dart';
import 'package:stepgate/core/audit/audit.dart';
import 'package:stepgate/features/tools/tools.dart';

/// The app with sample data for the week of 5 January 2026.
Future<AppServices> pumpApp(
  WidgetTester tester, {
  Size size = const Size(400, 860),
  AuditStore? store,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  var runs = 0;
  final services = AppServices(
    auditLog: await AuditLog.open(
      store ?? InMemoryAuditStore(),
      clock: () => clock.now(),
    ),
    workspace: Workspace.sample(DateTime(2026, 1, 1)),
    thinkingTime: Duration.zero,
    newTraceId: () => TraceId('${++runs}'.padLeft(32, '0')),
  );
  await tester.pumpWidget(
    StepGateApp(
      openServices: ({bool setAsideOldLog = false}) async => services,
    ),
  );
  await tester.pumpAndSettle();
  return services;
}

extension AppActions on WidgetTester {
  Future<void> tapText(String text) async {
    await ensureVisible(find.text(text).last);
    await tap(find.text(text).last);
    await pumpAndSettle();
  }
}
