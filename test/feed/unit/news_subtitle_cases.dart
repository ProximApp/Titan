import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:titan/feed/tools/news_helper.dart';
import 'package:titan/generated/openapi.models.swagger.dart';

import '../../shared/app_scaffold.dart';

/// A Wednesday.
final _now = DateTime(2026, 6, 10, 12);

// start, end, French, English
final _cases = <(DateTime, DateTime?, String, String)>[
  // One date.
  (DateTime(2026, 6, 10, 20), null, "Aujourd'hui à 20:00", 'Today at 20:00'),
  (DateTime(2026, 6, 12, 20), null, 'Vendredi à 20:00', 'Friday at 20:00'),
  (DateTime(2026, 6, 8, 20), null, 'Lundi à 20:00', 'Last Monday at 20:00'),
  // A whole day, as saved now and as saved before.
  (
    DateTime(2026, 6, 12),
    DateTime(2026, 6, 12, 23, 59),
    'Vendredi, toute la journée',
    'Friday, all day',
  ),
  (
    DateTime(2026, 6, 10),
    DateTime(2026, 6, 10, 23, 59),
    "Aujourd'hui, toute la journée",
    'Today, all day',
  ),
  (
    DateTime(2026, 7, 8),
    DateTime(2026, 7, 8),
    '8 juil., toute la journée',
    'Jul 8, all day',
  ),
  // Ongoing.
  (
    DateTime(2026, 6, 9),
    DateTime(2026, 6, 10, 18),
    "Jusqu'à aujourd'hui à 18:00",
    'Until today at 18:00',
  ),
  (
    DateTime(2026, 6, 9),
    DateTime(2026, 6, 11, 12),
    "Jusqu'à demain à 12:00",
    'Until tomorrow at 12:00',
  ),
  (
    DateTime(2026, 6, 9),
    DateTime(2026, 6, 14, 12),
    "Jusqu'à dimanche à 12:00",
    'Until Sunday at 12:00',
  ),
  (
    DateTime(2026, 6, 9),
    DateTime(2026, 7, 8, 12),
    "Jusqu'au 8 juil. à 12:00",
    'Until Jul 8 at 12:00',
  ),
  // Within a day.
  (
    DateTime(2026, 6, 11, 20),
    DateTime(2026, 6, 11, 23, 30),
    'Demain de 20:00 à 23:30',
    'Tomorrow from 20:00 to 23:30',
  ),
  // Over several days.
  (
    DateTime(2026, 6, 12, 19),
    DateTime(2026, 6, 14, 12),
    'Du vendredi à 19:00 au dimanche à 12:00',
    'From Friday at 19:00 to Sunday at 12:00',
  ),
  (
    DateTime(2026, 6, 10, 19),
    DateTime(2026, 6, 11, 2),
    "D'aujourd'hui à 19:00 à demain à 02:00",
    'From today at 19:00 to tomorrow at 02:00',
  ),
  (
    DateTime(2026, 6, 11, 19),
    DateTime(2026, 7, 8, 12),
    'De demain à 19:00 au 8 juil. à 12:00',
    'From tomorrow at 19:00 to Jul 8 at 12:00',
  ),
  (
    DateTime(2026, 6, 8, 19),
    DateTime(2026, 6, 9, 2),
    'Du lundi à 19:00 à hier à 02:00',
    'From last Monday at 19:00 to yesterday at 02:00',
  ),
  (
    DateTime(2026, 12, 30, 19),
    DateTime(2027, 1, 2, 12),
    'Du 30 déc. à 19:00 au 2 janvier 2027 à 12:00',
    'From Dec 30 at 19:00 to January 2, 2027 at 12:00',
  ),
];

Future<String> newsSubtitle(
  WidgetTester tester,
  Locale locale,
  DateTime start,
  DateTime? end, {
  DateTime? now,
}) async {
  var captured = '';
  await pumpWidgetAt(
    tester,
    Builder(
      builder: (context) {
        captured = getNewsSubtitle(
          News.empty().copyWith(start: start, end: end),
          context: context,
          now: now ?? _now,
        );
        return const SizedBox();
      },
    ),
    locale: locale,
  );
  await tester.pumpAndSettle();
  return captured;
}

/// The sentences of `getNewsSubtitle` at a fixed date. Only the first language
/// an isolate loads renders in a test, so each one has its own test file.
void testNewsSubtitles(Locale locale) {
  for (final (start, end, french, english) in _cases) {
    final expected = locale.languageCode == 'fr' ? french : english;
    testWidgets(expected, (tester) async {
      expect(await newsSubtitle(tester, locale, start, end), expected);
    });
  }
}
