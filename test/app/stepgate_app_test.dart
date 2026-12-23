import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/app/stepgate_app.dart';

void main() {
  testWidgets('opens on an empty home screen', (tester) async {
    await tester.pumpWidget(const StepGateApp());

    expect(find.text('StepGate'), findsOneWidget);
    expect(find.text('No workflows yet'), findsOneWidget);
  });
}
