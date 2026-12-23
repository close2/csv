import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  test('a field ending in part of the delimiter survives a round trip', () {
    const cases = {
      '||': ['b|', 'a'],
      '::': ['a:', ':b'],
      'aba': ['xab', 'y'],
    };
    for (final MapEntry(key: delimiter, value: row) in cases.entries) {
      for (final escape in ['"', r'\']) {
        final encoded = CsvEncoder(
          fieldDelimiter: delimiter,
          escapeCharacter: escape,
        ).convert([row]);
        final decoded = CsvDecoder(
          fieldDelimiter: delimiter,
          escapeCharacter: escape,
        ).convert(encoded);
        expect(decoded, [row], reason: encoded);
      }
    }
  });
}
