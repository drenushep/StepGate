import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/content_width.dart';
import '../../core/audit/audit.dart';
import '../agent_runtime/agent_runtime.dart';
import '../runs/argument_list.dart';
import 'log_cubit.dart';

/// Shows every recorded run, newest first, and whether the log is intact.
class LogScreen extends StatelessWidget {
  const LogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<LogCubit, LogState>(
      builder: (context, state) => switch (state) {
        LogLoading() => const SizedBox.shrink(),
        LogChanged() => const _Message(
          'The log no longer matches its own record. Someone or something '
          'changed it.',
        ),
        LogUnreadable() => const _Message('The log could not be read.'),
        LogLoaded(entryCount: 0) => const _Message(
          'The log is empty. Start a task, and each step it takes appears '
          'here.',
        ),
        LogLoaded(:final entryCount, :final runs) => ContentWidth(
          child: ListView(
            padding: const EdgeInsets.only(top: 8, bottom: 32),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  '$entryCount entries. No changed entries found.',
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
              for (final run in runs) _RunEntries(entries: run),
            ],
          ),
        ),
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => ContentWidth(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
      child: Align(
        alignment: Alignment.topLeft,
        child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
      ),
    ),
  );
}

class _RunEntries extends StatelessWidget {
  const _RunEntries({required this.entries});

  final List<AuditEntry> entries;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    final first = entries.first;
    return ExpansionTile(
      title: Text(
        '${first.data['prompt'] ?? 'Run'}',
        style: theme.textTheme.titleMedium,
      ),
      subtitle: Text(
        '${_time(first.at, withDate: true)}, trace '
        '${first.traceId.value.substring(0, 8)}',
        style: theme.textTheme.bodyMedium?.copyWith(color: muted),
      ),
      tilePadding: const EdgeInsets.symmetric(horizontal: 20),
      childrenPadding: const EdgeInsets.only(left: 12),
      children: [
        for (final entry in entries)
          ExpansionTile(
            title: Text(
              _title(entry),
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            subtitle: Text(
              '${entry.sequence}, ${_time(entry.at)}',
              style: theme.textTheme.bodyMedium?.copyWith(color: muted),
            ),
            dense: true,
            shape: const Border(),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            children: [
              ArgumentList(
                data: {
                  ...entry.data,
                  'hash': entry.hash,
                  'previous': entry.previousHash,
                },
              ),
            ],
          ),
      ],
    );
  }

  static String _title(AuditEntry entry) {
    final tool = entry.data['tool'];
    return switch (entry.event) {
      AuditEvent.runStarted => 'Run started',
      AuditEvent.stateChanged => _stateTitle(entry),
      AuditEvent.callProposed => 'Planner proposed $tool',
      AuditEvent.callRefused => 'Call refused',
      AuditEvent.approvalRequested => 'Approval requested',
      AuditEvent.approvalGranted => 'You approved the call',
      AuditEvent.approvalRejected => 'You rejected the call',
      AuditEvent.approvalExpired => 'Approval request expired',
      AuditEvent.callStarted => 'Started $tool',
      AuditEvent.callRetried => 'Tried $tool again',
      AuditEvent.callSucceeded => 'Finished $tool',
      AuditEvent.callFailed => 'Failed $tool',
      AuditEvent.callOutcomeUnknown => 'Outcome of $tool unknown',
      AuditEvent.callFinishedLate => 'Late result from $tool',
      AuditEvent.undoStarted => 'Undo of $tool started',
      AuditEvent.undoSucceeded => 'Undid $tool',
      AuditEvent.undoFailed => 'Undo of $tool failed',
      AuditEvent.undoOutcomeUnknown => 'Outcome of undoing $tool unknown',
    };
  }

  static String _stateTitle(AuditEntry entry) {
    final state = RunState.values.asNameMap()[entry.data['to']];
    return switch (state) {
      RunState.planning => 'Choosing the next step',
      RunState.awaitingApproval => 'Waiting for approval',
      RunState.executingTool => 'Running a tool',
      RunState.completed => 'Run finished',
      RunState.failed => 'Run failed',
      RunState.aborted => 'Run stopped',
      RunState.idle || null => 'State changed',
    };
  }

  static String _time(DateTime time, {bool withDate = false}) {
    final local = time.toLocal().toIso8601String();
    final clock = local.substring(11, 19);
    return withDate ? '${local.substring(0, 10)} $clock' : clock;
  }
}
