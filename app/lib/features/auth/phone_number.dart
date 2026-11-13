/// Turns what a person typed into an Indian mobile number in E.164 form (+91 and 10 digits),
/// or null if it is not one. Accepts spaces, dashes, a leading 0, or a leading 91 / +91.
/// Indian numbers only at launch (Jaipur).
String? toIndianMobileE164(String typed) {
  var digits = typed.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('91')) digits = digits.substring(2);
  if (digits.length == 11 && digits.startsWith('0')) digits = digits.substring(1);
  return RegExp(r'^[6-9]\d{9}$').hasMatch(digits) ? '+91$digits' : null;
}
