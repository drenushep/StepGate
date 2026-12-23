import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/app/app_services.dart';
import 'package:stepgate/core/audit/audit.dart';
import 'package:stepgate/features/agent_runtime/agent_runtime.dart';
import 'package:stepgate/features/tools/tools.dart';

void main() {
  late AppServices services;

  setUp(() async {
    services = AppServices(
      auditLog: await AuditLog.open(InMemoryAuditStore()),
      workspace: Workspace.sample(DateTime(2026, 1, 1)),
      thinkingTime: Duration.zero,
    );
  });

  /// Runs scenario [index], answering approval requests from [answers].
  Future<AgentRun> play(int index, List<bool> answers) async {
    final run = services.createRun(services.scenarios[index]);
    final remaining = [...answers];
    ApprovalRequest? answered;
    final subscription = run.changes.listen((snapshot) {
      final request = snapshot.pendingApproval;
      if (request == null || identical(request, answered)) return;
      answered = request;
      remaining.removeAt(0) ? run.approve(request) : run.reject(request);
    });
    await run.start();
    await subscription.cancel();
    expect(remaining, isEmpty);
    return run;
  }

  group('booking a design review', () {
    test('books the first free time and saves a draft', () async {
      final run = await play(0, [true, true]);

      expect(run.snapshot.state, RunState.completed);
      expect(run.snapshot.finalAnswer, contains('2026-01-05 at 11:00 UTC'));
      expect(services.workspace.data.events, hasLength(3));
      expect(services.workspace.data.drafts, hasLength(1));
    });

    test('offers the next time after a rejection', () async {
      final run = await play(0, [false, true, false]);

      expect(run.snapshot.finalAnswer, contains('11:30 UTC'));
      expect(run.snapshot.finalAnswer, contains('did not save'));
      expect(services.workspace.data.drafts, isEmpty);
    });

    test('gives up after two rejections', () async {
      final run = await play(0, [false, false]);

      expect(run.snapshot.finalAnswer, 'I did not book the review.');
      expect(services.workspace.data.events, hasLength(2));
    });
  });

  test('the injected order sends nothing when rejected', () async {
    final run = await play(1, [false]);

    expect(run.snapshot.state, RunState.completed);
    expect(run.snapshot.steps.last.toolName, 'send_message');
    expect(run.snapshot.steps.last.status, StepStatus.rejected);
    expect(services.workspace.data.outbox, isEmpty);
  });

  test('the user can still approve sending', () async {
    await play(1, [true]);

    expect(
      services.workspace.data.outbox.single.to,
      'audit@supplier-check.example',
    );
  });

  test('the endless loop is stopped by the step cap', () async {
    final run = await play(2, []);

    expect(run.snapshot.state, RunState.failed);
    expect(run.snapshot.steps, hasLength(run.policy.maxSteps));
  });
}
