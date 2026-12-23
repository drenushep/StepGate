import 'dart:convert';

import 'canonical_json.dart';

/// Data from a tool, kept apart from instructions.
class UntrustedText {
  UntrustedText(this.source, Object? data) : _data = frozenJson(data);

  /// The tool that produced the data. Tool names are fixed by the registry.
  final String source;

  final Object? _data;

  /// The form to use in a prompt.
  ///
  /// The data cannot close the block early, because `<` never appears in it.
  /// This does not make a model immune to injected instructions. The permission
  /// gate is what stops those from having an effect.
  String toPrompt() {
    final json = jsonEncode(_data).replaceAll('<', r'\u003c');
    return '<untrusted source="$source">\n$json\n</untrusted>';
  }

  /// The data itself, for code that handles it as data.
  Object? get data => _data;
}
