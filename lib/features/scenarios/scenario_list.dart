import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/content_width.dart';
import '../runs/run_screen.dart';

class ScenarioList extends StatelessWidget {
  const ScenarioList({required this.services, super.key});

  final AppServices services;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return ContentWidth(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          Text(
            'Nothing changes until you open the gate',
            style: theme.textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            'Pick a task and watch the agent work. It reads on its own, but '
            'every change waits for you. These tasks follow fixed scripts, so '
            'no AI model is used.',
            style: theme.textTheme.bodyLarge?.copyWith(color: muted),
          ),
          const SizedBox(height: 20),
          for (final scenario in services.scenarios) ...[
            const Divider(height: 1),
            InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) =>
                      RunScreen(services: services, scenario: scenario),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 18),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            scenario.title,
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: 4),
                          Text(
                            scenario.summary,
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Icon(Icons.chevron_right, color: muted),
                  ],
                ),
              ),
            ),
          ],
          const Divider(height: 1),
        ],
      ),
    );
  }
}
