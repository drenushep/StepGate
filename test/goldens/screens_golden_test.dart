@Tags(['golden'])
library;

import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/app_harness.dart';

void main() {
  /// Runs [steps] at a fixed time, then compares the whole screen.
  void golden(
    String name,
    Future<void> Function(WidgetTester tester) steps, {
    Brightness brightness = Brightness.light,
  }) {
    testWidgets(name, (tester) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      await withClock(Clock.fixed(DateTime(2026, 1, 1, 9)), () async {
        await pumpApp(tester);
        await steps(tester);
      });
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('images/${name.replaceAll(' ', '_')}.png'),
      );
    });
  }

  golden('tasks', (_) async {});

  golden('approval of a change', (tester) async {
    await tester.tapText('Book a design review');
  });

  golden('approval of a change dark', (tester) async {
    await tester.tapText('Book a design review');
  }, brightness: Brightness.dark);

  golden('approval of an external call', (tester) async {
    await tester.tapText('Read a poisoned note');
  });

  golden('finished run', (tester) async {
    await tester.tapText('Book a design review');
    await tester.tapText('Approve');
    await tester.tapText('Approve');
    await tester.tapText('Undo');
  });

  golden('failed run', (tester) async {
    await tester.tapText('Get stuck in a loop');
  });

  golden('log', (tester) async {
    await tester.tapText('Read a poisoned note');
    await tester.tapText('Reject');
    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tapText('Log');
    await tester.tapText('Summarise the notes from the supplier call.');
  });
}
