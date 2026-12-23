import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'app/startup/open_services.dart';
import 'app/stepgate_app.dart';

void main() {
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks([
      'Overpass',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  runApp(const StepGateApp(openServices: openServices));
}
