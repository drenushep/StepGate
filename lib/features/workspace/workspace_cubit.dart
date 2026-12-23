import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../tools/tools.dart';

/// Follows the workspace, which the tools change.
class WorkspaceCubit extends Cubit<WorkspaceData> {
  WorkspaceCubit(Workspace workspace) : super(workspace.data) {
    _subscription = workspace.changes.listen(emit);
  }

  late final StreamSubscription<WorkspaceData> _subscription;

  @override
  Future<void> close() async {
    await _subscription.cancel();
    await super.close();
  }
}
