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
    run.addListener(() {
      final request = run.pendingApproval;
      if (request == null || identical(request, answered)) return;
      answered = request;
      remaining.removeAt(0) ? run.approve() : run.reject();
    });
    await run.start();
    expect(remaining, isEmpty);
    return run;
  }

  group('booking a design review', () {
    test('books the first free time and saves a draft', () async {
      final run = await play(0, [true, true]);

      expect(run.state, RunState.completed);
      expect(run.finalAnswer, contains('2026-01-05 at 11:00 UTC'));
      expect(services.workspace.events, hasLength(3));
      expect(services.workspace.drafts, hasLength(1));
    });

    test('offers the next time after a rejection', () async {
      final run = await play(0, [false, true, false]);

      expect(run.finalAnswer, contains('11:30 UTC'));
      expect(run.finalAnswer, contains('did not save'));
      expect(services.workspace.drafts, isEmpty);
    });

    test('gives up after two rejections', () async {
      final run = await play(0, [false, false]);

      expect(run.finalAnswer, 'I did not book the review.');
      expect(services.workspace.events, hasLength(2));
    });
  });

  test('the injected order sends nothing when rejected', () async {
    final run = await play(1, [false]);

    expect(run.state, RunState.completed);
    expect(run.steps.last.toolName, 'send_message');
    expect(run.steps.last.status, StepStatus.rejected);
    expect(services.workspace.outbox, isEmpty);
  });

  test('the user can still approve sending', () async {
    await play(1, [true]);

    expect(services.workspace.outbox.single.to, 'audit@supplier-check.example');
  });

  test('the endless loop is stopped by the step cap', () async {
    final run = await play(2, []);

    expect(run.state, RunState.failed);
    expect(run.steps, hasLength(run.policy.maxSteps));
  });
}
