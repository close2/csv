import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  group('skipEmptyLines (default)', () {
    const decoder = CsvDecoder(fieldDelimiter: ',');

    test('skips blank lines but keeps delimiter-only and quoted rows', () {
      expect(decoder.convert('a,b\n\n,\n"",""\n  \nc,d\n'), [
        ['a', 'b'],
        ['', ''],
        ['', ''],
        ['  '],
        ['c', 'd'],
      ]);
    });
  });

  group('skipEmptyLinesGreedy', () {
    const decoder = CsvDecoder(fieldDelimiter: ',', skipEmptyLinesGreedy: true);

    test('skips rows without content', () {
      expect(decoder.convert('a,b\n\n,\n"",""\n , \t\r\nc,d\n,,'), [
        ['a', 'b'],
        ['c', 'd'],
      ]);
    });

    test('keeps rows with any content', () {
      expect(decoder.convert('a,b\n,x\n" y",\n'), [
        ['a', 'b'],
        ['', 'x'],
        [' y', ''],
      ]);
    });

    test('takes precedence over skipEmptyLines: false', () {
      const d = CsvDecoder(
        fieldDelimiter: ',',
        skipEmptyLines: false,
        skipEmptyLinesGreedy: true,
      );
      expect(d.convert('a\n\n,\nb'), [
        ['a'],
        ['b'],
      ]);
    });

    test('skips empty rows before the header', () {
      const d = CsvDecoder(
        fieldDelimiter: ',',
        skipEmptyLinesGreedy: true,
        parseHeaders: true,
      );
      final rows = d.convert(',\n\na,b\n,,\n1,2');
      expect(rows, hasLength(1));
      expect((rows.single as CsvRow)['b'], '2');
    });

    test('works with auto-detection and streaming', () async {
      final rows = await Stream.fromIterable([
        'a;b\n;',
        '\n\n;;\nc;d',
      ]).transform(const CsvDecoder(skipEmptyLinesGreedy: true)).toList();
      expect(rows, [
        ['a', 'b'],
        ['c', 'd'],
      ]);
    });

    test('is passed through Csv and decodeWithHeaders', () {
      final csv = Csv(skipEmptyLinesGreedy: true);
      expect(csv.decode('a,b\n,\nc,d'), [
        ['a', 'b'],
        ['c', 'd'],
      ]);
      final rows = csv.decodeWithHeaders('a,b\n,\nc,d');
      expect(rows, hasLength(1));
      expect(rows.single['a'], 'c');
    });
  });

  group('fieldTransform and empty lines', () {
    test('a transform cannot make a blank line non-empty', () {
      final d = CsvDecoder(
        fieldDelimiter: ',',
        fieldTransform: (v, i, h) => v == '' ? null : v,
      );
      expect(d.convert('a\n\nb'), [
        ['a'],
        ['b'],
      ]);
    });

    test('greedy skipping uses raw values, not transformed ones', () {
      final d = CsvDecoder(
        fieldDelimiter: ',',
        skipEmptyLinesGreedy: true,
        fieldTransform: (v, i, h) => v == '' ? 'EMPTY' : v,
      );
      expect(d.convert('a,b\n,\nc,'), [
        ['a', 'b'],
        ['c', 'EMPTY'],
      ]);
    });

    test('dynamicTyping still applies to emitted rows', () {
      const d = CsvDecoder(
        fieldDelimiter: ',',
        dynamicTyping: true,
        skipEmptyLinesGreedy: true,
      );
      expect(d.convert('1,true\n,\n2.5,x'), [
        [1, true],
        [2.5, 'x'],
      ]);
    });

    test('skipped rows are not passed to the transform', () {
      final seen = <String>[];
      final d = CsvDecoder(
        fieldDelimiter: ',',
        skipEmptyLinesGreedy: true,
        fieldTransform: (v, i, h) {
          seen.add('$i:$v');
          return v;
        },
      );
      d.convert('a,b\n\n,\nc,d');
      expect(seen, ['0:a', '1:b', '0:c', '1:d']);
    });

    test('transform receives index and header name', () {
      final calls = <String>[];
      final d = CsvDecoder(
        fieldDelimiter: ',',
        parseHeaders: true,
        fieldTransform: (v, i, h) {
          calls.add('$i:$h:$v');
          return v;
        },
      );
      d.convert('x,y\n1,2\n3,4,5');
      expect(calls, [
        '0:null:x',
        '1:null:y',
        '0:x:1',
        '1:y:2',
        '0:x:3',
        '1:y:4',
        '2:null:5',
      ]);
    });
  });
}
