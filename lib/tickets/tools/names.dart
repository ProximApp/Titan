import 'package:titan/l10n/app_localizations.dart';

/// The error to show under a name, or null when it is valid.
///
/// TextEntry only refuses an empty value, while a name made of spaces hides the
/// category or the session from the booking page.
String? blankNameError(AppLocalizations l10n, String name) =>
    name.trim().isEmpty ? l10n.othersNoValue : null;
