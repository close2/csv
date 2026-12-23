import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  test('encoder passes the header of every CsvRow column to the transform', () {
    final rows = csv.decodeWithHeaders('id,name\n1,Alice,extra\n2,Bob,extra');
    final headers = <String?>[];
    CsvEncoder(
      fieldTransform: (field, index, header) {
        headers.add(header);
        return field;
      },
    ).convert(rows);
    expect(headers, ['id', 'name', null, 'id', 'name', null]);
  });

  test('header passed to the transform matches CsvRow.getHeaderName', () {
    // Two names for column 0: getHeaderName returns the first one.
    final row = CsvRow(['x', 'y'], {'a': 0, 'alias': 0, 'b': 1});
    final headers = <String?>[];
    CsvEncoder(
      fieldTransform: (field, index, header) {
        headers.add(header);
        return field;
      },
    ).convert([row]);
    expect(headers, [row.getHeaderName(0), row.getHeaderName(1)]);
    expect(headers, ['a', 'b']);
  });
}
