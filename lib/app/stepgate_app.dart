import 'package:material_ui/material_ui.dart';

import 'home_screen.dart';
import 'startup/startup_screen.dart';
import 'theme/app_theme.dart';

class StepGateApp extends StatelessWidget {
  const StepGateApp({required this.openServices, super.key});

  final OpenServices openServices;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StepGate',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      home: StartupScreen(
        openServices: openServices,
        builder: (services) => HomeScreen(services: services),
      ),
    );
  }
}
