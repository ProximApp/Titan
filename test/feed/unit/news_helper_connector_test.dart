import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'news_subtitle_cases.dart';

/// French picks its article after the day it introduces, which assembling
/// words got wrong ("De vendredi", "Jusqu'au demain").
void main() {
  const locale = Locale('fr', 'FR');

  testNewsSubtitles(locale);

  testWidgets('tomorrow is still tomorrow across the new year', (tester) async {
    expect(
      await newsSubtitle(
        tester,
        locale,
        DateTime(2027, 1, 1, 19),
        null,
        now: DateTime(2026, 12, 31, 12),
      ),
      'Demain à 19:00',
    );
  });
}
