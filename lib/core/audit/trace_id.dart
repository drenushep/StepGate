import 'dart:math';

/// Links everything that happens in one run.
extension type const TraceId(String value) {
  /// Creates a random 128-bit ID.
  factory TraceId.random([Random? random]) {
    final source = random ?? Random.secure();
    return TraceId(
      [
        for (var i = 0; i < 16; i++)
          source.nextInt(256).toRadixString(16).padLeft(2, '0'),
      ].join(),
    );
  }
}
