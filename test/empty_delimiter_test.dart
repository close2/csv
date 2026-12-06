import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  final invalidDelimiter = isA<ArgumentError>()
      .having((error) => error.name, 'name', 'fieldDelimiter')
      .having((error) => error.invalidValue, 'invalidValue', '');
  final invalidLineDelimiter = isA<ArgumentError>()
      .having((error) => error.name, 'name', 'lineDelimiter')
      .having((error) => error.invalidValue, 'invalidValue', '');

  test('chunked conversion rejects an empty delimiter', () {
    expect(
      () => const CsvDecoder(
        fieldDelimiter: '',
      ).startChunkedConversion(_DiscardSink()),
      throwsA(invalidDelimiter),
    );
  });

  test('batch conversion rejects an empty delimiter without hanging', () {
    expect(
      () => const CsvDecoder(fieldDelimiter: '').convert('a'),
      throwsA(invalidDelimiter),
    );
  });

  test('empty input still validates the configured delimiter', () {
    expect(
      () => const CsvDecoder(fieldDelimiter: '').convert(''),
      throwsA(invalidDelimiter),
    );
  });

  test('stream conversion rejects an empty delimiter', () async {
    await expectLater(
      () => Stream.value(
        'a',
      ).transform(const CsvDecoder(fieldDelimiter: '')).toList(),
      throwsA(invalidDelimiter),
    );
  });

  test('Csv facade rejects an empty decoding delimiter', () {
    expect(
      () => Csv(fieldDelimiter: '', autoDetect: false).decode('a'),
      throwsA(invalidDelimiter),
    );
  });

  test('null still selects automatic delimiter detection', () {
    expect(const CsvDecoder().convert('a,b'), [
      ['a', 'b'],
    ]);
    expect(const CsvDecoder().convert(''), isEmpty);
  });

  test('a nonempty multicharacter delimiter remains supported', () {
    expect(const CsvDecoder(fieldDelimiter: '::').convert('a::b'), [
      ['a', 'b'],
    ]);
  });

  test('CsvEncoder rejects an empty fieldDelimiter', () {
    expect(
      () => const CsvEncoder(fieldDelimiter: '').convert([
        ['a', 'b'],
      ]),
      throwsA(invalidDelimiter),
    );
    expect(
      () => const CsvEncoder(fieldDelimiter: '').convert([]),
      throwsA(invalidDelimiter),
    );
    expect(
      () => CsvEncoder.encodeField(
        'a',
        '',
        '"',
        '"',
        QuoteMode.necessary,
        null,
        0,
        null,
      ),
      throwsA(invalidDelimiter),
    );
  });

  test('CsvEncoder stream rejects an empty fieldDelimiter', () async {
    await expectLater(
      () => Stream<List<dynamic>>.value([
        'a',
        'b',
      ]).transform(const CsvEncoder(fieldDelimiter: '')).toList(),
      throwsA(invalidDelimiter),
    );
  });

  test('CsvEncoder rejects an empty lineDelimiter', () {
    expect(
      () => const CsvEncoder(lineDelimiter: '').convert([
        ['a'],
      ]),
      throwsA(invalidLineDelimiter),
    );
  });

  test('CsvEncoder stream rejects an empty lineDelimiter', () async {
    await expectLater(
      () => Stream<List<dynamic>>.value([
        'a',
      ]).transform(const CsvEncoder(lineDelimiter: '')).toList(),
      throwsA(invalidLineDelimiter),
    );
  });

  test('Csv facade rejects empty delimiters even with autoDetect enabled', () {
    expect(() => Csv(fieldDelimiter: ''), throwsA(invalidDelimiter));
    expect(() => Csv(lineDelimiter: ''), throwsA(invalidLineDelimiter));
  });
}

class _DiscardSink implements Sink<List<dynamic>> {
  @override
  void add(List<dynamic> row) {}

  @override
  void close() {}
}
