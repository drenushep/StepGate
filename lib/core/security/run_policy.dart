/// The limits from ADR-001, kept in one place so tests can lower them.
class RunPolicy {
  const RunPolicy({
    this.maxSteps = 8,
    this.maxIdenticalCalls = 2,
    this.plannerTimeout = const Duration(seconds: 30),
    this.toolTimeout = const Duration(seconds: 10),
    this.maxReadRetries = 2,
    this.maxRunTime = const Duration(seconds: 120),
    this.approvalLifetime = const Duration(minutes: 10),
  });

  final int maxSteps;

  /// Identical calls allowed in a row. One more fails the run.
  final int maxIdenticalCalls;

  final Duration plannerTimeout;

  /// Limit for a single attempt, not for all retries together.
  final Duration toolTimeout;

  final int maxReadRetries;

  /// Excludes time spent waiting for approval.
  final Duration maxRunTime;

  final Duration approvalLifetime;
}
