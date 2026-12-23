import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/features/agent_runtime/agent_runtime.dart';

void main() {
  test('allows exactly the transitions in ADR-001', () {
    const allowed = {
      'idle>planning',
      'planning>planning',
      'planning>executingTool',
      'planning>awaitingApproval',
      'planning>completed',
      'planning>failed',
      'planning>aborted',
      'awaitingApproval>executingTool',
      'awaitingApproval>planning',
      'awaitingApproval>failed',
      'awaitingApproval>aborted',
      'executingTool>planning',
      'executingTool>failed',
      'executingTool>aborted',
    };
    final actual = {
      for (final from in RunState.values)
        for (final to in RunState.values)
          if (from.canMoveTo(to)) '${from.name}>${to.name}',
    };

    expect(actual, allowed);
  });

  test('completed, failed and aborted are final', () {
    expect(RunState.values.where((state) => state.isFinal), [
      RunState.completed,
      RunState.failed,
      RunState.aborted,
    ]);
  });
}
