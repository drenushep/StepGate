import 'package:flutter_test/flutter_test.dart';
import 'package:stepgate/core/security/security.dart';

void main() {
  test('key order does not change the encoding', () {
    expect(
      canonicalJson({
        'b': [
          {'y': 1, 'x': 2},
        ],
        'a': null,
      }),
      '{"a":null,"b":[{"x":2,"y":1}]}',
    );
  });

  test('list order does change the encoding', () {
    expect(canonicalJson([1, 2]), isNot(canonicalJson([2, 1])));
  });

  test('a frozen copy ignores later changes and cannot be modified', () {
    final names = <Object?>['Ana'];
    final frozen = frozenJsonMap({'names': names});
    names.add('Ben');

    expect(frozen, {
      'names': ['Ana'],
    });
    expect(() => frozen['names'] = null, throwsUnsupportedError);
    expect(
      () => (frozen['names']! as List<Object?>).add('Ben'),
      throwsUnsupportedError,
    );
  });

  test('values that are not JSON are rejected', () {
    expect(() => frozenJson(DateTime(2026)), throwsArgumentError);
    expect(() => frozenJson(double.nan), throwsArgumentError);
    expect(() => frozenJson({1: 'one'}), throwsArgumentError);
  });
}
