import 'dart:convert';

import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  final batches = <List<List<dynamic>>>[
    [
      ['a', 'b'],
      ['c,d', 1],
    ],
    [],
    [
      ['e', null],
    ],
  ];
  final allRows = [for (final batch in batches) ...batch];

  group('asCodec().encoder as a stream transformer', () {
    test('encodes batches of rows', () async {
      final output = await Stream.fromIterable(
        batches,
      ).transform(csv.asCodec().encoder).join();
      expect(output, csv.encode(allRows));
    });

    test('writes the BOM once', () async {
      final output = await Stream.fromIterable(
        batches,
      ).transform(excel.asCodec().encoder).join();
      expect(output, excel.encode(allRows));
    });

    test('can be fused', () async {
      final bytes = await Stream.fromIterable(
        batches,
      ).transform(csv.asCodec().encoder.fuse(utf8.encoder)).toList();
      expect(utf8.decode(bytes.expand((b) => b).toList()), csv.encode(allRows));
    });

    test('works together with the decoder', () async {
      final codec = Csv(autoDetect: false).asCodec();
      final output = await Stream.fromIterable([
        'a,b\r\nc',
        ',d\r\n"e\r',
        '\n",f',
      ]).transform(codec.decoder.fuse(codec.encoder)).join();
      expect(output, 'a,b\r\nc,d\r\n"e\r\n",f');
    });
  });

  test('CsvEncoder.startChunkedConversion writes one fragment per row', () {
    final fragments = <String>[];
    final sink = const CsvEncoder().startChunkedConversion(
      StringConversionSink.fromStringSink(_ListStringSink(fragments)),
    );
    allRows.forEach(sink.add);
    sink.close();
    expect(fragments, ['a,b', '\r\n"c,d",1', '\r\ne,']);
  });
}

class _ListStringSink implements StringSink {
  final List<String> fragments;
  _ListStringSink(this.fragments);

  @override
  void write(Object? object) => fragments.add('$object');

  @override
  void writeAll(Iterable<dynamic> objects, [String separator = '']) =>
      write(objects.join(separator));

  @override
  void writeCharCode(int charCode) => write(String.fromCharCode(charCode));

  @override
  void writeln([Object? object = '']) => write('$object\n');
}
