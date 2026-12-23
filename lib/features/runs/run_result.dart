import 'package:material_ui/material_ui.dart';

import '../../app/theme/app_theme.dart';
import '../agent_runtime/agent_runtime.dart';

/// The answer, or the reason why there is none.
class RunResult extends StatelessWidget {
  const RunResult({required this.run, super.key});

  final RunSnapshot run;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (color, title, text) = switch (run.state) {
      RunState.completed => (
        context.signals.clear,
        'Finished',
        run.finalAnswer,
      ),
      RunState.aborted => (
        theme.colorScheme.outline,
        'Run stopped',
        run.stopReason,
      ),
      _ => (context.signals.stop, 'Run failed', run.stopReason),
    };
    return Semantics(
      liveRegion: true,
      child: Container(
        margin: const EdgeInsets.only(top: 8),
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          border: Border(left: BorderSide(color: color, width: 4)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(text ?? '', style: theme.textTheme.bodyLarge),
          ],
        ),
      ),
    );
  }
}
