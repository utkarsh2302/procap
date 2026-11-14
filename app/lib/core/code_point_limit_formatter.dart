import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Limits text to [maxCodePoints] Unicode code points, the way the database's char_length counts.
/// Flutter's LengthLimitingTextInputFormatter counts visible characters instead, and a Hindi letter with a vowel sign
/// (ते) is one visible character but two code points, so Hindi text it allows could be refused by the server.
/// Cuts only between whole visible characters.
class CodePointLimitFormatter extends TextInputFormatter {
  const CodePointLimitFormatter(this.maxCodePoints);

  final int maxCodePoints;

  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    if (newValue.text.runes.length <= maxCodePoints) return newValue;
    final kept = StringBuffer();
    var codePoints = 0;
    for (final character in newValue.text.characters) {
      codePoints += character.runes.length;
      if (codePoints > maxCodePoints) break;
      kept.write(character);
    }
    final text = kept.toString();
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
