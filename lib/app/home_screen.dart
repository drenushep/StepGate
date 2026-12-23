import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../features/log/log_cubit.dart';
import '../features/log/log_screen.dart';
import '../features/scenarios/scenario_list.dart';
import '../features/workspace/workspace_cubit.dart';
import '../features/workspace/workspace_screen.dart';
import 'app_services.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({required this.services, super.key});

  final AppServices services;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _railWidth = 720.0;
  static const _tabs = [
    (icon: Icons.alt_route, label: 'Tasks'),
    (icon: Icons.calendar_today_outlined, label: 'Workspace'),
    (icon: Icons.receipt_long_outlined, label: 'Log'),
  ];

  int _index = 0;

  void _select(int index) => setState(() => _index = index);

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= _railWidth;
    final page = switch (_index) {
      0 => ScenarioList(services: widget.services),
      1 => BlocProvider(
        create: (_) => WorkspaceCubit(widget.services.workspace),
        child: const WorkspaceScreen(),
      ),
      _ => BlocProvider(
        create: (_) {
          final cubit = LogCubit(widget.services.auditLog);
          unawaited(cubit.load());
          return cubit;
        },
        child: const LogScreen(),
      ),
    };
    return Scaffold(
      appBar: AppBar(title: const Text('StepGate')),
      body: wide
          ? Row(
              children: [
                NavigationRail(
                  labelType: NavigationRailLabelType.all,
                  selectedIndex: _index,
                  onDestinationSelected: _select,
                  destinations: [
                    for (final tab in _tabs)
                      NavigationRailDestination(
                        icon: Icon(tab.icon),
                        label: Text(tab.label),
                      ),
                  ],
                ),
                Expanded(child: page),
              ],
            )
          : page,
      bottomNavigationBar: wide
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _select,
              destinations: [
                for (final tab in _tabs)
                  NavigationDestination(icon: Icon(tab.icon), label: tab.label),
              ],
            ),
    );
  }
}
