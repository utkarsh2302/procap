import 'package:flutter_test/flutter_test.dart';
import 'package:procap/core/code_point_limit_formatter.dart';

void main() {
  String typed(String text, int limit) =>
      CodePointLimitFormatter(limit).formatEditUpdate(TextEditingValue.empty, TextEditingValue(text: text)).text;

  test('counts code points like the database, not visible characters', () {
    // ते is one visible character but two code points.
    expect(typed('तेते', 4), 'तेते');
    expect(typed('तेतेते', 4), 'तेते');
  });

  test('never cuts a visible character in half', () {
    expect(typed('तेते', 3), 'ते');
    expect(typed('ab👨‍👩‍👧', 6), 'ab', reason: 'the family emoji is 5 code points and does not fit in 4');
  });

  test('leaves text within the limit alone', () {
    expect(typed('Plots in Jaipur', 1000), 'Plots in Jaipur');
  });
}
