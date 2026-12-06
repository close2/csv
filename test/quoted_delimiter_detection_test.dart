import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  for (final delimiter in [',', ';', '\t', '|']) {
    for (final quotedDelimiter in [',', ';', '\t', '|']) {
      if (delimiter == quotedDelimiter) continue;
      test('detects ${delimiter.codeUnitAt(0)} outside quoted '
          '${quotedDelimiter.codeUnitAt(0)} fields', () {
        final note = [
          'one',
          'two',
          'three',
          'four',
          'five',
          'six',
        ].join(quotedDelimiter);
        final input = 'name${delimiter}notes\nAlice$delimiter"$note"';
        expect(const CsvDecoder().convert(input), [
          ['name', 'notes'],
          ['Alice', note],
        ]);
      });
    }
  }

  test('quoted newlines do not split the detection sample', () {
    const note = 'one;two;three\nfour;five;six';
    expect(const CsvDecoder().convert('name,notes\nAlice,"$note"'), [
      ['name', 'notes'],
      ['Alice', note],
    ]);
  });

  test('custom quote and escape characters are respected', () {
    const input = "name,notes\nAlice,'one;two;three\\'four'";
    expect(
      const CsvDecoder(
        quoteCharacter: "'",
        escapeCharacter: '\\',
      ).convert(input),
      [
        ['name', 'notes'],
        ['Alice', "one;two;three'four"],
      ],
    );
  });

  test('doubled quotes do not expose quoted delimiters', () {
    expect(const CsvDecoder().convert('name,notes\nAlice,"one;""two;three"'), [
      ['name', 'notes'],
      ['Alice', 'one;"two;three'],
    ]);
  });

  test('stream chunks may split quoted data during detection', () async {
    final rows = await Stream.fromIterable([
      'name,notes\nAlice,"one;',
      'two;three',
      '"',
    ]).transform(const CsvDecoder()).toList();
    expect(rows, [
      ['name', 'notes'],
      ['Alice', 'one;two;three'],
    ]);
  });
}
