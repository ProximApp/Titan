final RegExp _euroAmount = RegExp(r'^(\d{1,9})(?:[.,](\d{0,2}))?$');

/// The amount typed in [text], in cents, or null when it is not a valid one:
/// empty, negative, unreadable, or more precise than a cent.
///
/// Both decimal separators are accepted, as well as the "12," a numeric keypad
/// leaves while the cents are being typed. The cents are read from the digits
/// themselves: going through a double loses one on amounts such as 0.29 or
/// 1.15, whose product by 100 falls just under the expected integer.
int? parseEurosToCents(String text) {
  final match = _euroAmount.firstMatch(text.trim());
  if (match == null) return null;
  final cents = (match.group(2) ?? '').padRight(2, '0');
  return int.parse(match.group(1)!) * 100 + int.parse(cents);
}
