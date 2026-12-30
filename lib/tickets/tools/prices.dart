import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/tools/amount.dart';

/// The smallest amount HelloAsso accepts, in cents. A category costs at least
/// this much, or nothing.
const int minHelloAssoPrice = 100;

/// The error to show under the price of a category, or null when it is valid.
String? categoryPriceError(AppLocalizations l10n, String text) {
  final cents = parseEurosToCents(text);
  if (cents == null) return l10n.toolInvalidNumber;
  return cents != 0 && cents < minHelloAssoPrice
      ? l10n.ticketsMinPriceError
      : null;
}

/// The error to show under the price of a question, or null when it is valid.
/// It adds up with the category's, so it has no minimum of its own.
String? questionPriceError(AppLocalizations l10n, String text) =>
    parseEurosToCents(text) == null ? l10n.toolInvalidNumber : null;
