import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../app_services.dart';
import 'startup_cubit.dart';

/// Shows [builder] once the app's data is open.
class StartupScreen extends StatelessWidget {
  const StartupScreen({required this.builder, super.key});

  final Widget Function(AppServices services) builder;

  @override
  Widget build(BuildContext context) {
    final startup = context.read<StartupCubit>();
    return BlocBuilder<StartupCubit, StartupState>(
      builder: (context, state) => switch (state) {
        StartupInProgress() => const Scaffold(
          body: Center(
            child: CircularProgressIndicator(semanticsLabel: 'Opening the log'),
          ),
        ),
        StartupReady(:final services) => builder(services),
        StartupLogChanged() => _Problem(
          title: 'The log has been changed or damaged',
          explanation:
              'StepGate checks its log at every start, and this one does not '
              'match its own record. You can keep it as an old file and start '
              'a new log.',
          action: 'Start a new log',
          onAction: () => startup.open(setAsideOldLog: true),
        ),
        StartupLogUnavailable() => _Problem(
          title: 'The log could not be opened',
          explanation:
              'StepGate does not run without a log. Check that the device has '
              'free storage, then try again.',
          action: 'Try again',
          onAction: startup.open,
        ),
      },
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem({
    required this.title,
    required this.explanation,
    required this.action,
    required this.onAction,
  });

  final String title;
  final String explanation;
  final String action;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: text.headlineSmall),
                  const SizedBox(height: 12),
                  Text(explanation, style: text.bodyLarge),
                  const SizedBox(height: 24),
                  FilledButton(onPressed: onAction, child: Text(action)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
