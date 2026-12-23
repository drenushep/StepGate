import '../../core/audit/audit.dart';
import '../../core/security/security.dart';
import '../tools/tools.dart';
import 'tool_registry.dart';

/// What the gate decided about a proposal.
sealed class GateDecision {
  const GateDecision();
}

/// The call may run now.
class CallPermitted extends GateDecision {
  const CallPermitted(this.permit);

  final ExecutionPermit permit;
}

/// The call must not run. The planner may be told [reason].
class CallRefused extends GateDecision {
  const CallRefused(this.reason);

  final String reason;
}

/// The call waits for the user.
class ApprovalRequired extends GateDecision {
  const ApprovalRequired(this.request);

  final ApprovalRequest request;
}

/// Asks the user to approve one exact call.
class ApprovalRequest {
  ApprovalRequest._(this.call, this.callId, this.expiresAt);

  final ToolCall call;

  /// Sequence number of the audit entry in which the call was proposed.
  final int callId;

  final DateTime expiresAt;
}

/// The right to run one call, once. Only [PermissionGate] can create one.
class ExecutionPermit {
  ExecutionPermit._(this.traceId, this.callId, this._call);

  final TraceId traceId;
  final int callId;
  final ToolCall _call;
  bool _used = false;

  ToolTier get tier => _call.tool.tier;

  /// Uses up the permit and returns its call.
  ToolCall redeem() {
    if (_used) throw StateError('This permit was already used');
    _used = true;
    return _call;
  }
}

class ApprovalExpiredException implements Exception {
  const ApprovalExpiredException();

  @override
  String toString() => 'The approval request has expired';
}

/// Decides which calls in one run may go ahead, and records every decision.
///
/// If a decision cannot be recorded, the [AuditWriteException] is passed on and
/// no permit is given.
class PermissionGate {
  PermissionGate({
    required this.traceId,
    required this._registry,
    required this._auditLog,
    this._policy = const RunPolicy(),
    this._clock = DateTime.now,
  });

  final TraceId traceId;
  final ToolRegistry _registry;
  final AuditLog _auditLog;
  final RunPolicy _policy;
  final DateTime Function() _clock;

  final _rejected = <String>{};
  ApprovalRequest? _pending;
  bool _submitting = false;

  /// Throws a [StateError] while an earlier proposal is still undecided.
  Future<GateDecision> submit(ToolProposal proposal) async {
    if (_submitting || _pending != null) {
      throw StateError('Another call is still waiting for a decision');
    }
    _submitting = true;
    try {
      return await _decide(proposal);
    } finally {
      _submitting = false;
    }
  }

  /// Gives a permit for exactly the call shown in [request].
  Future<ExecutionPermit> approve(ApprovalRequest request) async {
    await _close(request);
    await _record(AuditEvent.approvalGranted, request.callId);
    return ExecutionPermit._(traceId, request.callId, request.call);
  }

  /// Refuses the call, and the identical call for the rest of the run.
  Future<void> reject(ApprovalRequest request) async {
    await _close(request);
    _rejected.add(request.call.fingerprint);
    await _record(AuditEvent.approvalRejected, request.callId);
  }

  /// Ends the wait without a decision.
  Future<void> expire(ApprovalRequest request) async {
    _release(request);
    await _record(AuditEvent.approvalExpired, request.callId);
  }

  Future<GateDecision> _decide(ToolProposal proposal) async {
    final proposed = await _auditLog.append(traceId, AuditEvent.callProposed, {
      'tool': proposal.toolName,
      'arguments': loggableJson(proposal.arguments),
      'plannerNote': proposal.plannerNote,
    });
    final callId = proposed.sequence;

    final ToolCall call;
    try {
      call = _registry.resolve(proposal);
    } on InvalidProposalException catch (error) {
      return _refuse(callId, error.reason);
    }
    if (_rejected.contains(call.fingerprint)) {
      return _refuse(callId, 'The user already rejected this exact call');
    }

    switch (call.tool.tier) {
      case ToolTier.read:
        return CallPermitted(ExecutionPermit._(traceId, callId, call));
      case ToolTier.write || ToolTier.external:
        final expiresAt = _clock().add(_policy.approvalLifetime);
        await _record(AuditEvent.approvalRequested, callId, {
          'tier': call.tool.tier.name,
          'expiresAt': expiresAt.toUtc().toIso8601String(),
        });
        final request = ApprovalRequest._(call, callId, expiresAt);
        _pending = request;
        return ApprovalRequired(request);
    }
  }

  Future<CallRefused> _refuse(int callId, String reason) async {
    await _record(AuditEvent.callRefused, callId, {'reason': reason});
    return CallRefused(reason);
  }

  Future<void> _close(ApprovalRequest request) async {
    if (!_clock().isBefore(request.expiresAt)) {
      await expire(request);
      throw const ApprovalExpiredException();
    }
    _release(request);
  }

  /// Runs before anything is awaited, so a second tap cannot decide again.
  void _release(ApprovalRequest request) {
    if (!identical(request, _pending)) {
      throw StateError('This request is not waiting for a decision');
    }
    _pending = null;
  }

  Future<void> _record(
    AuditEvent event,
    int callId, [
    Map<String, Object?> data = const {},
  ]) async {
    await _auditLog.append(traceId, event, {'callId': callId, ...data});
  }
}
