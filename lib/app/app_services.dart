import '../core/audit/audit.dart';
import '../features/agent_runtime/agent_runtime.dart';
import '../features/scenarios/sample_scenarios.dart';
import '../features/scenarios/scenario.dart';
import '../features/tools/tools.dart';

/// Everything the screens share.
class AppServices {
  AppServices({
    required this.auditLog,
    required this.workspace,
    this.thinkingTime = const Duration(milliseconds: 700),
    this.newTraceId = TraceId.random,
  }) : registry = ToolRegistry([
         FindPeopleTool(workspace),
         ReadNotesTool(workspace),
         CheckAvailabilityTool(workspace),
         CreateEventTool(workspace),
         CreateDraftTool(workspace),
         SendMessageTool(workspace),
       ]),
       scenarios = sampleScenarios(workspace.workday);

  final AuditLog auditLog;
  final Workspace workspace;
  final ToolRegistry registry;
  final List<Scenario> scenarios;

  /// Pause before each scripted step.
  final Duration thinkingTime;

  final TraceId Function() newTraceId;

  AgentRun createRun(Scenario scenario) => AgentRun(
    prompt: scenario.prompt,
    planner: scenario.createPlanner(thinkingTime: thinkingTime),
    registry: registry,
    auditLog: auditLog,
    traceId: newTraceId(),
  );
}
