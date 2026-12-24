import 'package:csv/csv.dart';
import 'package:test/test.dart';

void main() {
  Object? typed(String field) => const CsvDecoder(
    fieldDelimiter: ',',
    dynamicTyping: true,
  ).convert(field).single.single;

  group('dynamicTyping keeps as string', () {
    for (final field in [
      // Would lose digits as a double.
      '12345678901234567890',
      '-12345678901234567890',
      '0x1F',
      'NaN',
      'Infinity',
      '-Infinity',
      '1e999',
    ]) {
      test(field, () => expect(typed(field), field));
    }
  });

  group('dynamicTyping converts', () {
    for (final (field, value) in [
      ('9007199254740991', 9007199254740991),
      ('-9007199254740991', -9007199254740991),
      ('+5', 5),
      (' 12 ', 12),
      ('1.', 1.0),
      ('.5', 0.5),
      ('-1.5E-3', -0.0015),
      ('12345678901234567890.5', 12345678901234567890.5),
    ]) {
      test(field, () => expect(typed(field), value));
    }
  });

  test('dynamicTyping converts 64-bit integers natively', () {
    expect(typed('9223372036854775807'), int.parse('9223372036854775807'));
  }, testOn: 'vm');

  test('dynamicTyping keeps integers beyond 2^53 as string in JavaScript', () {
    expect(typed('9007199254740993'), '9007199254740993');
  }, testOn: 'js');
}
