import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  test('dynamicTyping does not change header names', () {
    const names = ['007', '1.50', '1e3', '0x10', 'true', 'name'];
    final rows = Csv(
      dynamicTyping: true,
    ).decodeWithHeaders('${names.join(',')}\n1,2,3,4,5,true');
    expect(rows.single.toMap(), {
      '007': 1,
      '1.50': 2,
      '1e3': 3,
      '0x10': 4,
      'true': 5,
      'name': true,
    });
  });

  test('fieldTransform receives header names as strings', () {
    final seen = <Object?>[];
    Csv(
      dynamicTyping: true,
      decoderTransform: (field, index, header) {
        seen.add((field, header));
        return field;
      },
    ).decodeWithHeaders('2024,b\n1,x');
    expect(seen, [('2024', null), ('b', null), (1, '2024'), ('x', 'b')]);
  });

  test('without parseHeaders the first row is still typed', () {
    expect(Csv(dynamicTyping: true).decode('1,true'), [
      [1, true],
    ]);
  });
}
