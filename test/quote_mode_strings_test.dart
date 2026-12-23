import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  group('QuoteMode.strings', () {
    test('quotes non-string fields that contain special characters', () {
      final rows = [
        [Uri.parse('http://x/?q=a,b'), 1],
        [
          [1, 2],
          2,
        ],
        [_Text('say "hi"'), 3],
        [_Text('line1\nline2'), 4],
      ];
      final encoded = const CsvEncoder(
        quoteMode: QuoteMode.strings,
      ).convert(rows);
      expect(
        encoded,
        '"http://x/?q=a,b",1\r\n'
        '"[1, 2]",2\r\n'
        '"say ""hi""",3\r\n'
        '"line1\nline2",4',
      );
      expect(const CsvDecoder(fieldDelimiter: ',').convert(encoded), [
        for (final row in rows) [for (final field in row) '$field'],
      ]);
    });

    test('quotes a double that contains the delimiter', () {
      final encoded =
          const CsvEncoder(
            fieldDelimiter: '.',
            quoteMode: QuoteMode.strings,
          ).convert([
            [1.5, 2],
          ]);
      expect(encoded, '"1.5".2');
    });

    test('still leaves plain non-string fields unquoted', () {
      final encoded = const CsvEncoder(quoteMode: QuoteMode.strings).convert([
        ['a', 1, 2.5, true, null, _Text('plain')],
      ]);
      expect(encoded, '"a",1,2.5,true,,plain');
    });
  });
}

class _Text {
  final String value;
  _Text(this.value);

  @override
  String toString() => value;
}
