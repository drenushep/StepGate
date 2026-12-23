import 'package:material_ui/material_ui.dart';

import '../app_services.dart';

typedef OpenServices = Future<AppServices> Function({bool setAsideOldLog});

/// Opens the app's data, then shows [builder]. No run can start without a log.
class StartupScreen extends StatefulWidget {
  const StartupScreen({
    required this.openServices,
    required this.builder,
    super.key,
  });

  final OpenServices openServices;
  final Widget Function(AppServices services) builder;

  @override
  State<StartupScreen> createState() => _StartupScreenState();
}

class _StartupScreenState extends State<StartupScreen> {
  late Future<AppServices> _services = widget.openServices();

  void _retry({bool setAsideOldLog = false}) {
    setState(() {
      _services = widget.openServices(setAsideOldLog: setAsideOldLog);
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _services,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(
                semanticsLabel: 'Opening the log',
              ),
            ),
          );
        }
        if (snapshot.data case final services?) {
          return widget.builder(services);
        }
        return snapshot.error is FormatException
            ? _Problem(
                title: 'The log has been changed or damaged',
                explanation:
                    'StepGate checks its log at every start, and this one does '
                    'not match its own record. You can keep it as an old file '
                    'and start a new log.',
                action: 'Start a new log',
                onAction: () => _retry(setAsideOldLog: true),
              )
            : _Problem(
                title: 'The log could not be opened',
                explanation:
                    'StepGate does not run without a log. Check that the '
                    'device has free storage, then try again.',
                action: 'Try again',
                onAction: _retry,
              );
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
