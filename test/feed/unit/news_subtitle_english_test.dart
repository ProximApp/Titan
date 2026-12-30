import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'news_subtitle_cases.dart';

void main() {
  group('the event dates in English', () {
    testNewsSubtitles(const Locale('en', 'US'));
  });
}
