import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/core/security/security.dart';

void main() {
  test('defaults match ADR-001', () {
    const policy = RunPolicy();

    expect(policy.maxSteps, 8);
    expect(policy.maxIdenticalCalls, 2);
    expect(policy.plannerTimeout, const Duration(seconds: 30));
    expect(policy.toolTimeout, const Duration(seconds: 10));
    expect(policy.maxReadRetries, 2);
    expect(policy.maxRunTime, const Duration(seconds: 120));
    expect(policy.approvalLifetime, const Duration(minutes: 10));
  });
}
