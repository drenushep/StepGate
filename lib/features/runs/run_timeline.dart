import 'package:material_ui/material_ui.dart';

import '../agent_runtime/agent_runtime.dart';
import '../tools/tools.dart';
import 'argument_list.dart';
import 'track_marker.dart';

/// The steps of a run along a track, with a gate at each change.
class RunTimeline extends StatelessWidget {
  const RunTimeline({
    required this.run,
    required this.describe,
    required this.onUndo,
    this.undoing = const {},
    super.key,
  });

  final RunSnapshot run;

  /// Returns a tool's description, or null if there is no such tool.
  final String? Function(String toolName) describe;

  final void Function(int number) onUndo;

  /// Steps whose undo button is off, because the undo is running.
  final Set<int> undoing;

  @override
  Widget build(BuildContext context) {
    final steps = run.steps;
    final planning = run.state == RunState.planning;
    return Column(
      children: [
        for (final step in steps)
          _StepRow(
            step: step,
            title: describe(step.toolName) ?? 'Unknown tool',
            isLast: step == steps.last && !planning,
            canUndo: run.state.isFinal && step.canUndo,
            onUndo: undoing.contains(step.number)
                ? null
                : () => onUndo(step.number),
          ),
        if (planning)
          const _TrackRow(
            marker: TrackMarker.busy(),
            isLast: true,
            child: Padding(
              padding: EdgeInsets.only(top: 5, bottom: 24),
              child: Text('Choosing the next step'),
            ),
          ),
      ],
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.step,
    required this.title,
    required this.isLast,
    required this.canUndo,
    required this.onUndo,
  });

  final RunStep step;
  final String title;
  final bool isLast;
  final bool canUndo;
  final VoidCallback? onUndo;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final needsUser = step.status == StepStatus.awaitingApproval;
    return _TrackRow(
      marker: TrackMarker(
        status: step.status,
        gated: step.tier?.needsApproval ?? false,
      ),
      isLast: isLast,
      child: Padding(
        padding: const EdgeInsets.only(top: 3, bottom: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 2),
            Semantics(
              liveRegion: needsUser,
              child: Text(
                _statusText(step),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: needsUser ? theme.colorScheme.onSurface : muted,
                  fontWeight: needsUser ? FontWeight.w600 : null,
                ),
              ),
            ),
            // While the call waits, the approval panel shows its arguments.
            if (!needsUser) _Details(step: step),
            if (canUndo)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton(
                  onPressed: onUndo,
                  child: const Text('Undo'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _statusText(RunStep step) {
    final message = step.message;
    return switch (step.status) {
      StepStatus.checking => 'Checking the call',
      StepStatus.awaitingApproval => 'Waiting for you',
      StepStatus.running => 'Running',
      StepStatus.succeeded => switch (step.tier) {
        ToolTier.write || ToolTier.external => 'Approved and done',
        _ => 'Done without asking, because it only reads',
      },
      StepStatus.undone => 'Undone',
      StepStatus.failed => 'Failed: $message',
      StepStatus.refused => 'Refused: $message',
      StepStatus.rejected || StepStatus.stopped => message!,
      StepStatus.unknown => 'Outcome unknown: $message',
    };
  }
}

class _Details extends StatelessWidget {
  const _Details({required this.step});

  final RunStep step;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Theme(
      data: theme.copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        title: Text('Details', style: theme.textTheme.bodyMedium),
        dense: true,
        tilePadding: EdgeInsets.zero,
        childrenPadding: const EdgeInsets.only(bottom: 8),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        controlAffinity: ListTileControlAffinity.leading,
        children: [
          Text('Sent to ${step.toolName}', style: theme.textTheme.labelLarge),
          const SizedBox(height: 4),
          ArgumentList(data: step.arguments),
          if (step.output case final output?) ...[
            const SizedBox(height: 12),
            Text('Returned', style: theme.textTheme.labelLarge),
            const SizedBox(height: 4),
            ArgumentList(data: output),
          ],
        ],
      ),
    );
  }
}

class _TrackRow extends StatelessWidget {
  const _TrackRow({
    required this.marker,
    required this.isLast,
    required this.child,
  });

  final TrackMarker marker;
  final bool isLast;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TrackSegment(marker: marker, isLast: isLast),
          const SizedBox(width: 12),
          Expanded(child: child),
        ],
      ),
    );
  }
}
