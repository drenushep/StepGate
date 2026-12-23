import 'package:flutter_bloc/flutter_bloc.dart';

import '../app_services.dart';

typedef OpenServices = Future<AppServices> Function({bool setAsideOldLog});

sealed class StartupState {
  const StartupState();
}

class StartupInProgress extends StartupState {
  const StartupInProgress();
}

class StartupReady extends StartupState {
  const StartupReady(this.services);

  final AppServices services;
}

/// The stored log does not match its hashes.
class StartupLogChanged extends StartupState {
  const StartupLogChanged();
}

class StartupLogUnavailable extends StartupState {
  const StartupLogUnavailable();
}

/// Opens the app's data. No run can start without a log.
class StartupCubit extends Cubit<StartupState> {
  StartupCubit(this._openServices) : super(const StartupInProgress());

  final OpenServices _openServices;

  Future<void> open({bool setAsideOldLog = false}) async {
    emit(const StartupInProgress());
    StartupState next;
    try {
      next = StartupReady(await _openServices(setAsideOldLog: setAsideOldLog));
    } on FormatException {
      next = const StartupLogChanged();
    } on Object catch (error, stackTrace) {
      addError(error, stackTrace);
      next = const StartupLogUnavailable();
    }
    if (!isClosed) emit(next);
  }
}
