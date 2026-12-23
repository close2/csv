import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  const rows = [
    ['a', 'b,c;d'],
    ['e', 'f|g'],
  ];

  for (final delimiter in ['::', ' ', '~', ':']) {
    test('Csv(fieldDelimiter: "$delimiter") decodes its own output', () {
      final codec = Csv(fieldDelimiter: delimiter);
      expect(codec.decode(codec.encode(rows)), rows);
    });
  }

  test('decodeWithHeaders uses a custom delimiter', () {
    final decoded = Csv(fieldDelimiter: '::').decodeWithHeaders('a::b\n1::2');
    expect(decoded.single.toMap(), {'a': '1', 'b': '2'});
  });

  test('standard delimiters are still auto-detected', () {
    for (final configured in [',', ';', '\t', '|']) {
      for (final actual in [',', ';', '\t', '|']) {
        expect(Csv(fieldDelimiter: configured).decode('a${actual}b'), [
          ['a', 'b'],
        ]);
      }
    }
  });
}
