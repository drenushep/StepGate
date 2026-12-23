import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/features/tools/tools.dart';

void main() {
  List<String> errorsFor(Field field, Object? value) {
    final errors = <String>[];
    field.check('x', value, errors);
    return errors;
  }

  void accepts(Field field, Object? value) =>
      expect(errorsFor(field, value), isEmpty, reason: '$value');

  void rejects(Field field, Object? value, String message) =>
      expect(errorsFor(field, value), ['x $message'], reason: '$value');

  test('text', () {
    const field = TextField(maxLength: 3);
    accepts(field, 'abc');
    rejects(field, 5, 'must be text');
    rejects(field, null, 'must be text');
    rejects(field, '  ', 'must not be empty');
    rejects(field, 'abcd', 'must be at most 3 characters');
  });

  test('whole numbers', () {
    const field = IntegerField(min: 1, max: 5);
    accepts(field, 1);
    accepts(field, 5);
    rejects(field, '3', 'must be a whole number');
    rejects(field, 2.5, 'must be a whole number');
    rejects(field, 0, 'must be from 1 to 5');
    rejects(field, 6, 'must be from 1 to 5');
  });

  test('booleans', () {
    accepts(const BooleanField(), false);
    rejects(const BooleanField(), 'true', 'must be true or false');
  });

  test('choices', () {
    const field = ChoiceField({'low', 'high'});
    accepts(field, 'low');
    rejects(field, 'LOW', 'must be one of: low, high');
    rejects(field, null, 'must be one of: low, high');
  });

  test('dates and times', () {
    const field = DateTimeField();
    const message = 'must be a date and time with an offset';
    accepts(field, '2026-01-05T09:00Z');
    accepts(field, '2028-02-29T23:59:59+01:00');
    rejects(field, '2026-01-05T09:00', message);
    rejects(field, '2026-01-05', message);
    rejects(field, '2026-02-29T09:00Z', message);
    rejects(field, '2026-13-01T09:00Z', message);
    rejects(field, '2026-01-05T24:00Z', message);
    rejects(field, '2026-01-05T09:60Z', message);
    rejects(field, 1767603600, message);
  });

  test('lists', () {
    const field = ListField(TextField(), maxItems: 2);
    accepts(field, <Object?>[]);
    accepts(field, ['a', 'b']);
    rejects(field, 'a', 'must be a list');
    rejects(field, ['a', 'b', 'c'], 'must have at most 2 items');
    expect(errorsFor(field, ['a', 1]), ['x[1] must be text']);
  });

  group('objects', () {
    const schema = ToolSchema({
      'title': TextField(),
      'owner': ObjectField({'name': TextField()}, optional: true),
    });

    test('accept missing optional fields', () {
      expect(schema.validate('arguments', {'title': 'Standup'}), {
        'title': 'Standup',
      });
    });

    test('report every problem at once', () {
      expect(
        () => schema.validate('arguments', {
          'owner': {'name': 1},
          'approved': true,
        }),
        throwsA(
          isA<SchemaException>().having((e) => e.errors, 'errors', [
            'arguments has unknown field "approved"',
            'arguments.title is required',
            'arguments.owner.name must be text',
          ]),
        ),
      );
    });

    test('reject null for an optional field', () {
      expect(
        () => schema.validate('arguments', {'title': 'a', 'owner': null}),
        throwsA(isA<SchemaException>()),
      );
    });

    test('reject anything that is not an object', () {
      for (final value in [null, 'text', 1, <Object?>[]]) {
        expect(
          () => schema.validate('arguments', value),
          throwsA(isA<SchemaException>()),
        );
      }
    });
  });
}
