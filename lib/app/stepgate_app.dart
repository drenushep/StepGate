import 'package:material_ui/material_ui.dart';

import 'home_screen.dart';

class StepGateApp extends StatelessWidget {
  const StepGateApp({super.key});

  static const _seed = Color(0xFF1F6F5C);

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'StepGate',
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: const HomeScreen(),
    );
  }

  static ThemeData _theme(Brightness brightness) => ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: _seed, brightness: brightness),
  );
}
