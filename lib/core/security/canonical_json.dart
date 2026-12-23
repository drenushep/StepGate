import 'dart:convert';

/// Encodes [value] with sorted keys, so equal data always gives equal text.
String canonicalJson(Object? value) => jsonEncode(_sorted(value));

/// Returns a deep, unmodifiable copy of JSON data.
///
/// Throws an [ArgumentError] if [value] is not plain JSON.
Object? frozenJson(Object? value) => switch (value) {
  null || bool() || String() || int() => value,
  double() when value.isFinite => value,
  List<Object?>() => List<Object?>.unmodifiable(value.map(frozenJson)),
  Map<Object?, Object?>() => frozenJsonMap(value),
  _ => throw ArgumentError.value(value, 'value', 'is not JSON'),
};

Map<String, Object?> frozenJsonMap(Map<Object?, Object?> map) {
  return Map<String, Object?>.unmodifiable({
    for (final MapEntry(:key, :value) in map.entries)
      _stringKey(key): frozenJson(value),
  });
}

String _stringKey(Object? key) => key is String
    ? key
    : throw ArgumentError.value(key, 'key', 'is not a string');

/// Like [frozenJson], but describes data that is not JSON instead of throwing.
Object? loggableJson(Object? value) {
  try {
    return frozenJson(value);
  } on ArgumentError {
    return 'Not JSON: ${value.runtimeType}';
  }
}

Object? _sorted(Object? value) => switch (value) {
  Map<String, Object?>() => {
    for (final key in value.keys.toList()..sort()) key: _sorted(value[key]),
  },
  List<Object?>() => [for (final item in value) _sorted(item)],
  _ => value,
};
