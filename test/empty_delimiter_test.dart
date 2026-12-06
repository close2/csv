import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  final invalidDelimiter = isA<ArgumentError>()
      .having((error) => error.name, 'name', 'fieldDelimiter')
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
}

class _DiscardSink implements Sink<List<dynamic>> {
  @override
  void add(List<dynamic> row) {}

  @override
  void close() {}
}
