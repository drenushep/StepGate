import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/content_width.dart';
import '../tools/tools.dart';
import 'workspace_cubit.dart';

/// Shows the data the tools work on, so that their effects can be checked.
class WorkspaceScreen extends StatelessWidget {
  const WorkspaceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<WorkspaceCubit, WorkspaceData>(
      builder: (context, workspace) => ContentWidth(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: [
            _Section(
              title: 'Schedule',
              empty: 'No events.',
              items: [
                for (final event in workspace.events)
                  _Item(
                    title: event.title,
                    subtitle:
                        '${_day(event.start)}, ${_time(event.start)} to '
                        '${_time(event.end)} UTC\n'
                        '${event.attendees.join(', ')}',
                  ),
              ],
            ),
            _Section(
              title: 'Drafts',
              empty: 'No drafts. Run “Book a design review” to make one.',
              items: [
                for (final draft in workspace.drafts)
                  _Item(
                    title: draft.subject,
                    subtitle: 'To ${draft.to.join(', ')}\n${draft.body}',
                  ),
              ],
            ),
            _Section(
              title: 'Sent, simulated',
              empty: 'Nothing was sent.',
              items: [
                for (final message in workspace.outbox)
                  _Item(title: 'To ${message.to}', subtitle: message.body),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static String _day(DateTime time) =>
      '${_weekdays[time.weekday - 1]} '
      '${time.toIso8601String().substring(0, 10)}';

  static String _time(DateTime time) =>
      time.toIso8601String().substring(11, 16);
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.empty,
    required this.items,
  });

  final String title;
  final String empty;
  final List<_Item> items;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Text(
              empty,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ...items,
        ],
      ),
    );
  }
}

class _Item extends StatelessWidget {
  const _Item({required this.title, required this.subtitle});

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(title, style: theme.textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
