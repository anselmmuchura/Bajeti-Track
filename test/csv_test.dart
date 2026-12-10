import 'package:flutter_test/flutter_test.dart';
import 'package:money_manager/core/csv.dart';

void main() {
  test('csvEscape quotes commas, quotes and line breaks', () {
    expect(csvEscape('plain'), 'plain');
    expect(csvEscape('a,b'), '"a,b"');
    expect(csvEscape('say "hi"'), '"say ""hi"""');
    expect(csvEscape('two\nlines'), '"two\nlines"');
  });

  test('csvSafeText defuses spreadsheet formulas', () {
    expect(csvSafeText('=1+1'), "'=1+1");
    expect(csvSafeText('+5'), "'+5");
    expect(csvSafeText('-5 for lunch'), "'-5 for lunch");
    expect(csvSafeText('@home'), "'@home");
    expect(csvSafeText('hello'), 'hello');
    expect(csvSafeText(''), '');
  });

  test('toCsv joins rows with CRLF and ends with one', () {
    expect(
      toCsv([
        ['a', 'b'],
        ['c,d', 'e'],
      ]),
      'a,b\r\n"c,d",e\r\n',
    );
  });
}
