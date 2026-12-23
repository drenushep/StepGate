import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Loads the app's fonts, so that goldens show real text.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final manifest = jsonDecode(
    await rootBundle.loadString('FontManifest.json'),
  ) as List<Object?>;
  for (final family in manifest.cast<Map<String, Object?>>()) {
    final loader = FontLoader(family['family']! as String);
    for (final font in family['fonts']! as List<Object?>) {
      final asset = (font! as Map<String, Object?>)['asset']! as String;
      loader.addFont(rootBundle.load(asset));
    }
    await loader.load();
  }
  await testMain();
}
