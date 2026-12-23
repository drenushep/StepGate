import '../../core/security/canonical_json.dart';

/// Describes one value a tool accepts or returns.
sealed class Field {
  const Field({this.optional = false});

  /// Whether the value may be left out. A present value may never be null.
  final bool optional;

  /// Adds a message to [errors] for each problem found in [value].
  void check(String path, Object? value, List<String> errors);
}

class TextField extends Field {
  const TextField({super.optional, this.maxLength = 1000});

  final int maxLength;

  @override
  void check(String path, Object? value, List<String> errors) {
    if (value is! String) {
      errors.add('$path must be text');
    } else if (value.trim().isEmpty) {
      errors.add('$path must not be empty');
    } else if (value.length > maxLength) {
      errors.add('$path must be at most $maxLength characters');
    }
  }
}

class IntegerField extends Field {
  const IntegerField({super.optional, required this.min, required this.max});

  final int min;
  final int max;

  @override
  void check(String path, Object? value, List<String> errors) {
    if (value is! int) {
      errors.add('$path must be a whole number');
    } else if (value < min || value > max) {
      errors.add('$path must be from $min to $max');
    }
  }
}

class BooleanField extends Field {
  const BooleanField({super.optional});

  @override
  void check(String path, Object? value, List<String> errors) {
    if (value is! bool) errors.add('$path must be true or false');
  }
}

class ChoiceField extends Field {
  const ChoiceField(this.choices, {super.optional});

  final Set<String> choices;

  @override
  void check(String path, Object? value, List<String> errors) {
    if (!choices.contains(value)) {
      errors.add('$path must be one of: ${choices.join(', ')}');
    }
  }
}

/// A date and time with an explicit offset, such as `2026-01-05T09:00:00Z`.
class DateTimeField extends Field {
  const DateTimeField({super.optional});

  static final _pattern = RegExp(
    r'^(\d{4})-(\d\d)-(\d\d)T(\d\d):(\d\d)(?::(\d\d))?(?:Z|[+-]\d\d:\d\d)$',
  );

  @override
  void check(String path, Object? value, List<String> errors) {
    if (value is! String || !_isValid(value)) {
      errors.add('$path must be a date and time with an offset');
    }
  }

  static bool _isValid(String value) {
    final match = _pattern.firstMatch(value);
    if (match == null) return false;
    final [year, month, day, hour, minute, second] = [
      for (var i = 1; i <= 6; i++) int.parse(match[i] ?? '0'),
    ];
    // DateTime turns 31 February into 3 March, so compare the parts.
    final parsed = DateTime.utc(year, month, day, hour, minute, second);
    return parsed.month == month &&
        parsed.day == day &&
        parsed.hour == hour &&
        parsed.minute == minute &&
        parsed.second == second;
  }
}

class ListField extends Field {
  const ListField(this.item, {super.optional, this.maxItems = 100});

  final Field item;
  final int maxItems;

  @override
  void check(String path, Object? value, List<String> errors) {
    if (value is! List<Object?>) {
      errors.add('$path must be a list');
    } else if (value.length > maxItems) {
      errors.add('$path must have at most $maxItems items');
    } else {
      for (final (index, entry) in value.indexed) {
        item.check('$path[$index]', entry, errors);
      }
    }
  }
}

class ObjectField extends Field {
  const ObjectField(this.fields, {super.optional});

  final Map<String, Field> fields;

  @override
  void check(String path, Object? value, List<String> errors) {
    if (value is! Map<Object?, Object?>) {
      errors.add('$path must be an object');
      return;
    }
    for (final key in value.keys) {
      if (!fields.containsKey(key)) {
        errors.add('$path has unknown field "$key"');
      }
    }
    for (final MapEntry(key: name, value: field) in fields.entries) {
      if (value.containsKey(name)) {
        field.check('$path.$name', value[name], errors);
      } else if (!field.optional) {
        errors.add('$path.$name is required');
      }
    }
  }
}

/// Thrown when data does not match a [ToolSchema].
class SchemaException implements Exception {
  const SchemaException(this.errors);

  final List<String> errors;

  @override
  String toString() => errors.join('; ');
}

/// The exact shape of a tool's input or output. Unknown fields are errors.
class ToolSchema {
  const ToolSchema(this.fields);

  final Map<String, Field> fields;

  /// Returns an unmodifiable copy of [data].
  ///
  /// Throws a [SchemaException] listing every problem found.
  Map<String, Object?> validate(String name, Object? data) {
    final errors = <String>[];
    ObjectField(fields).check(name, data, errors);
    if (errors.isNotEmpty) throw SchemaException(List.unmodifiable(errors));
    return frozenJsonMap(data! as Map<Object?, Object?>);
  }
}
