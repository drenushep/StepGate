import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/content_width.dart';
import '../approvals/approval_panel.dart';
import '../scenarios/scenario.dart';
import 'run_bloc.dart';
import 'run_result.dart';
import 'run_timeline.dart';

/// Shows one run from start to finish. Leaving the screen ends the run.
class RunScreen extends StatelessWidget {
  const RunScreen({required this.services, required this.scenario, super.key});

  final AppServices services;
  final Scenario scenario;

  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        RunBloc(services.createRun(scenario))..add(const RunStarted()),
    child: _RunView(
      title: scenario.title,
      describe: (name) => services.registry.find(name)?.description,
    ),
  );
}

class _RunView extends StatefulWidget {
  const _RunView({required this.title, required this.describe});

  final String title;
  final String? Function(String toolName) describe;

  @override
  State<_RunView> createState() => _RunViewState();
}

class _RunViewState extends State<_RunView> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final end = _scroll.position.maxScrollExtent;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(end);
      } else {
        unawaited(
          _scroll.animateTo(
            end,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          ),
        );
      }
    });
  }

  Future<void> _confirmLeaving() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Stop this run?'),
        content: const Text(
          'Leaving ends the run. Changes you already approved stay in place.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Keep running'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Stop run'),
          ),
        ],
      ),
    );
    // Closing the screen closes the bloc, which ends the run.
    if (leave == true && mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return MultiBlocListener(
      listeners: [
        // Keeps the newest step, and finally the result, in view.
        BlocListener<RunBloc, RunViewState>(
          listenWhen: (before, now) =>
              before.run.steps.length != now.run.steps.length ||
              before.run.state.isFinal != now.run.state.isFinal,
          listener: (_, _) => _scrollToEnd(),
        ),
        BlocListener<RunBloc, RunViewState>(
          listenWhen: (_, now) => now.undoProblem != null,
          listener: (context, state) => ScaffoldMessenger.of(context)
              .showSnackBar(
                SnackBar(content: Text('Not undone: ${state.undoProblem}')),
              ),
        ),
      ],
      child: BlocBuilder<RunBloc, RunViewState>(builder: _buildRun),
    );
  }

  Widget _buildRun(BuildContext context, RunViewState state) {
    final bloc = context.read<RunBloc>();
    final run = state.run;
    final ended = run.state.isFinal;
    return PopScope(
      canPop: ended,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_confirmLeaving());
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.title),
          actions: [
            if (!ended)
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: TextButton(
                  onPressed: () => bloc.add(const RunStopped()),
                  child: const Text('Stop run'),
                ),
              ),
          ],
        ),
        body: ContentWidth(
          child: ListView(
            controller: _scroll,
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: [
              Text(run.prompt, style: Theme.of(context).textTheme.bodyLarge),
              const SizedBox(height: 20),
              RunTimeline(
                run: run,
                describe: widget.describe,
                undoing: state.undoing,
                onUndo: (number) => bloc.add(StepUndone(number)),
              ),
              if (ended) RunResult(run: run),
            ],
          ),
        ),
        bottomNavigationBar: switch (run.pendingApproval) {
          final request? => ApprovalPanel(
            key: ObjectKey(request),
            request: request,
            onApprove: () => bloc.add(CallApproved(request)),
            onReject: () => bloc.add(CallRejected(request)),
          ),
          null => null,
        },
      ),
    );
  }
}
