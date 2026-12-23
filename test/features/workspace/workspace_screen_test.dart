import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/features/tools/tools.dart';

import '../../support/app_harness.dart';

void main() {
  testWidgets('shows changes as they happen', (tester) async {
    final services = await pumpApp(tester);
    await tester.tapText('Workspace');
    expect(find.text('Supplier call'), findsOneWidget);
    expect(find.textContaining('No drafts'), findsOneWidget);
    expect(find.text('Nothing was sent.'), findsOneWidget);

    services.workspace
      ..addDraft(to: ['Mara Lind'], subject: 'Hello', body: 'Hi')
      ..addSentMessage(const SentMessage(to: 'Theo', body: 'Hey'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Hello'), findsOneWidget);
    expect(find.text('To Theo'), findsOneWidget);

    await tester.tapText('Tasks');
    services.workspace.addDraft(to: ['Theo'], subject: 'Later', body: 'Hi');
    await tester.tapText('Workspace');
    expect(find.text('Later'), findsOneWidget);
  });
}
