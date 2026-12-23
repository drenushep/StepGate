import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../app/app_services.dart';
import '../../app/content_width.dart';
import '../../core/audit/audit.dart';
import '../agent_runtime/agent_runtime.dart';
import '../approvals/approval_panel.dart';
import '../scenarios/scenario.dart';
import 'run_result.dart';
import 'run_timeline.dart';

/// Shows one run from start to finish. Leaving the screen ends the run.
class RunScreen extends StatefulWidget {
  const RunScreen({required this.services, required this.scenario, super.key});

  final AppServices services;
  final Scenario scenario;

  @override
  State<RunScreen> createState() => _RunScreenState();
}

class _RunScreenState extends State<RunScreen> {
  late final AgentRun _run = widget.services.createRun(widget.scenario);

  final _scroll = ScrollController();
  int _shownSteps = 0;

  @override
  void initState() {
    super.initState();
    _run.addListener(_followNewSteps);
    unawaited(_run.start());
  }

  @override
  void dispose() {
    _scroll.dispose();
    _run.dispose();
    super.dispose();
  }

  /// Keeps the newest step, and finally the result, in view.
  void _followNewSteps() {
    final shown = _run.steps.length + (_run.state.isFinal ? 1 : 0);
    if (shown == _shownSteps) return;
    _shownSteps = shown;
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
    if (leave != true || !mounted) return;
    _run.cancel();
    Navigator.pop(context);
  }

  Future<void> _undo(int number) async {
    String? problem;
    try {
      final outcome = await _run.undo(number);
      if (outcome is! ToolSucceeded) problem = _run.steps[number - 1].message;
    } on AuditWriteException {
      problem = 'The undo could not be recorded in the log';
    }
    if (problem == null || !mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Not undone: $problem')));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _run,
      builder: (context, _) {
        final ended = _run.state.isFinal;
        return PopScope(
          canPop: ended,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) unawaited(_confirmLeaving());
          },
          child: Scaffold(
            appBar: AppBar(
              title: Text(widget.scenario.title),
              actions: [
                if (!ended)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: TextButton(
                      onPressed: _run.cancel,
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
                  Text(
                    _run.prompt,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 20),
                  RunTimeline(
                    run: _run,
                    describe: (name) =>
                        widget.services.registry.find(name)?.description,
                    onUndo: (number) => unawaited(_undo(number)),
                  ),
                  if (ended) RunResult(run: _run),
                ],
              ),
            ),
            bottomNavigationBar: switch (_run.pendingApproval) {
              final request? => ApprovalPanel(
                key: ObjectKey(request),
                request: request,
                onApprove: _run.approve,
                onReject: _run.reject,
              ),
              null => null,
            },
          ),
        );
      },
    );
  }
}
