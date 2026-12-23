import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/core/audit/audit.dart';
import 'package:stepgate/core/security/security.dart';
import 'package:stepgate/features/agent_runtime/agent_runtime.dart';

import '../../support/fakes.dart';

void main() {
  const trace = TraceId('trace-1');
  const readProposal = ToolProposal(
    toolName: 'find_slots',
    arguments: {'day': 'Monday'},
  );
  const writeProposal = ToolProposal(
    toolName: 'create_event',
    arguments: {'title': 'Standup'},
  );
  const externalProposal = ToolProposal(
    toolName: 'send_message',
    arguments: {'text': 'Hello'},
  );

  late DateTime now;
  late FailingAuditStore store;
  late AuditLog log;
  late PermissionGate gate;

  setUp(() async {
    now = DateTime.utc(2026, 1, 5, 9);
    store = FailingAuditStore();
    log = await AuditLog.open(store, clock: () => now);
    gate = PermissionGate(
      traceId: trace,
      registry: ToolRegistry([
        FakeReadTool((_) async => {'slots': <Object?>[]}),
        FakeWriteTool(),
        FakeExternalTool(),
      ]),
      auditLog: log,
      clock: () => now,
    );
  });

  Future<List<AuditEvent>> events() async => [
    for (final entry in await log.entries(traceId: trace)) entry.event,
  ];

  Future<ApprovalRequest> request(ToolProposal proposal) async =>
      (await gate.submit(proposal) as ApprovalRequired).request;

  test('permits a read without asking', () async {
    expect(await gate.submit(readProposal), isA<CallPermitted>());
    expect(await events(), [AuditEvent.callProposed]);
  });

  test('asks before a write and before an external call', () async {
    final write = await request(writeProposal);
    expect(write.call.arguments, {'title': 'Standup'});
    expect(write.expiresAt, now.add(const RunPolicy().approvalLifetime));
    await gate.reject(write);

    expect(await gate.submit(externalProposal), isA<ApprovalRequired>());
  });

  test('approval gives a permit for the call that was shown', () async {
    final pending = await request(writeProposal);
    final permit = await gate.approve(pending);

    expect(permit.redeem(), same(pending.call));
    expect(permit.traceId, trace);
    expect(await events(), [
      AuditEvent.callProposed,
      AuditEvent.approvalRequested,
      AuditEvent.approvalGranted,
    ]);
  });

  test('a permit works once', () async {
    final permit = await gate.approve(await request(writeProposal));
    permit.redeem();

    expect(permit.redeem, throwsStateError);
  });

  test('a request can be decided once, even by two quick taps', () async {
    final pending = await request(writeProposal);
    final first = gate.approve(pending);
    final second = gate.approve(pending);

    await expectLater(second, throwsStateError);
    await expectLater(first, completes);
    await expectLater(gate.reject(pending), throwsStateError);
  });

  test('approving a call does not approve it the next time', () async {
    await gate.approve(await request(writeProposal));

    expect(await gate.submit(writeProposal), isA<ApprovalRequired>());
  });

  test('refuses a rejected call without asking again', () async {
    await gate.reject(await request(writeProposal));

    final repeated = await gate.submit(writeProposal);
    expect(
      repeated,
      isA<CallRefused>().having((d) => d.reason, 'reason', contains('reject')),
    );

    const changed = ToolProposal(
      toolName: 'create_event',
      arguments: {'title': 'Retro'},
    );
    expect(await gate.submit(changed), isA<ApprovalRequired>());
  });

  test('refuses an invalid call and records the reason', () async {
    final decision = await gate.submit(
      const ToolProposal(toolName: 'create_event', arguments: {'title': 1}),
    );

    expect(decision, isA<CallRefused>());
    final refusal = (await log.entries()).last;
    expect(refusal.event, AuditEvent.callRefused);
    expect(refusal.data['reason'], 'arguments.title must be text');
  });

  test('refuses arguments that are not JSON', () async {
    final decision = await gate.submit(
      ToolProposal(toolName: 'create_event', arguments: {'title': now}),
    );

    expect(decision, isA<CallRefused>());
    expect(
      (await log.entries()).first.data['arguments'],
      startsWith('Not JSON'),
    );
  });

  test('an approval request expires', () async {
    final pending = await request(writeProposal);
    now = pending.expiresAt;

    await expectLater(
      gate.approve(pending),
      throwsA(
        isA<ApprovalExpiredException>().having(
          (e) => e.toString(),
          'text',
          contains('expired'),
        ),
      ),
    );
    await expectLater(gate.approve(pending), throwsStateError);
    expect(await events(), isNot(contains(AuditEvent.approvalGranted)));
    expect((await events()).last, AuditEvent.approvalExpired);
  });

  test('takes one proposal at a time', () async {
    final first = gate.submit(writeProposal);
    await expectLater(gate.submit(readProposal), throwsStateError);
    await first;
    await expectLater(gate.submit(readProposal), throwsStateError);
  });

  test('gives no permit if the approval cannot be recorded', () async {
    final pending = await request(writeProposal);
    store.failOn = {AuditEvent.approvalGranted};

    await expectLater(
      gate.approve(pending),
      throwsA(isA<AuditWriteException>()),
    );
    await expectLater(gate.approve(pending), throwsStateError);
  });
}
