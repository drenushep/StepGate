import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../agent_runtime/agent_runtime.dart';
import '../runs/argument_list.dart';
import '../tools/tools.dart';

/// Asks the user to approve one exact call.
///
/// The values come from the validated call, never from the planner's words.
class ApprovalPanel extends StatelessWidget {
  const ApprovalPanel({
    required this.request,
    required this.onApprove,
    required this.onReject,
    super.key,
  });

  final ApprovalRequest request;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tool = request.call.tool;
    final external = tool.tier == ToolTier.external;
    final expires = TimeOfDay.fromDateTime(request.expiresAt.toLocal());
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      child: SafeArea(
        top: false,
        child: Align(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 680,
              maxHeight: MediaQuery.sizeOf(context).height * 0.6,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  height: 4,
                  child: ColoredBox(color: context.signals.caution),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(20, 16, 20, 4),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          external
                              ? 'Let this leave StepGate?'
                              : 'Make this change?',
                          style: theme.textTheme.titleLarge,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          external
                              ? '${tool.description}. This cannot be undone.'
                              : '${tool.description}. You can undo it after '
                                    'the run.',
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        ArgumentList(
                          data: request.call.arguments,
                          asAdditions: !external,
                        ),
                        if (request.call.plannerNote case final note?) ...[
                          const SizedBox(height: 12),
                          Text(
                            'The planner’s reason, not checked: “$note”',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: onReject,
                          child: const Text('Reject'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FilledButton(
                          onPressed: onApprove,
                          child: const Text('Approve'),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    'Expires at ${expires.format(context)}',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
