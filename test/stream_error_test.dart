import 'dart:async';

import 'package:csv/csv.dart';
import 'package:test/test.dart';

dynamic _throwOnBad(dynamic field, int index, String? header) =>
    field == 'bad' ? throw const FormatException('bad field') : field;

/// Collects data events and, as the string 'error', error events. Fails with a
/// timeout if [stream] is never done.
Future<List<Object?>> _events(Stream<Object?> stream) {
  final events = <Object?>[];
  final done = Completer<List<Object?>>();
  stream.listen(
    events.add,
    onError: (Object error) {
      expect(error, isFormatException);
      events.add('error');
    },
    onDone: () => done.complete(events),
  );
  return done.future.timeout(const Duration(seconds: 5));
}

void main() {
  const decoder = CsvDecoder(fieldDelimiter: ',', fieldTransform: _throwOnBad);

  group('decoder: fieldTransform that throws', () {
    test('only loses the affected row', () async {
      final input = Stream.fromIterable(['1,2\n3,bad\n5,6\n7,', '8\n9,10\n']);
      expect(await _events(input.transform(decoder)), [
        ['1', '2'],
        'error',
        ['5', '6'],
        ['7', '8'],
        ['9', '10'],
      ]);
    });

    test('in the last row still ends the stream', () async {
      final input = Stream.fromIterable(['1,2\n3,bad']);
      expect(await _events(input.transform(decoder)), [
        ['1', '2'],
        'error',
      ]);
    });

    test('in the header row does not turn data into headers', () async {
      const decoder = CsvDecoder(
        fieldDelimiter: ',',
        fieldTransform: _throwOnBad,
        parseHeaders: true,
      );
      final input = Stream.fromIterable(['id,bad\n1,2\n']);
      final events = await _events(input.transform(decoder));
      expect(events, hasLength(2));
      expect(events[0], 'error');
      expect((events[1] as CsvRow).toMap(), {'id': '1', 'bad': '2'});
    });

    test('is still thrown by convert()', () {
      expect(() => decoder.convert('1,bad'), throwsFormatException);
    });
  });

  test('encoder: fieldTransform that throws in the first row keeps the BOM and '
      'does not start with an empty line', () async {
    const encoder = CsvEncoder(addBom: true, fieldTransform: _throwOnBad);
    final input = Stream<List<dynamic>>.fromIterable([
      ['bad'],
      ['x'],
      ['y'],
    ]);
    expect(await _events(input.transform(encoder)), [
      'error',
      '\ufeffx',
      '\r\ny',
    ]);
  });
}
