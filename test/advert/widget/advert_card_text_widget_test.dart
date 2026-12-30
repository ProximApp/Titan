import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:titan/advert/ui/pages/main_page/advert_card.dart';
import 'package:titan/generated/openapi.swagger.dart';

import '../../shared/app_scaffold.dart';

/// The text of an advert card: its content is cut after 100 characters, with
/// a button to read the rest.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    when(() => scaffold.repository.associationsGet())
        .thenAnswer((_) async => chopperListResponse(<Association>[]));
  });

  Future<void> pumpCard(
    WidgetTester tester, {
    required String content,
    String title = '',
  }) async {
    final container = scaffold.makeContainer(retry: (_, _) => null);
    addTearDown(container.dispose);
    await scaffold.pumpWidgetApp(
      tester,
      SingleChildScrollView(
        child: AdvertCard(
          advert: AdvertComplete.empty().copyWith(
            id: 'a-1',
            title: title,
            content: content,
            date: DateTime(2026, 5, 1),
          ),
        ),
      ),
      container,
      surface: const ui.Size(500, 900),
    );
    expect(tester.takeException(), isNull);
  }

  /// The spans of the card's body, the only ones ending with the button or
  /// holding the content.
  List<InlineSpan> bodySpans(WidgetTester tester) =>
      (tester
              .widgetList<RichText>(
                find.descendant(
                  of: find.byType(AdvertCard),
                  matching: find.byType(RichText),
                ),
              )
              .map((richText) => richText.text)
              .whereType<TextSpan>()
              .where((span) => span.style?.height == 1.4)
              .single)
          .children!;

  String body(WidgetTester tester) =>
      bodySpans(tester).whereType<TextSpan>().map((span) => span.text).join();

  testWidgets('a long title does not cut a short content', (tester) async {
    await pumpCard(tester, title: 't' * 60, content: 'c' * 60);

    expect(body(tester), '${'t' * 60}  ${'c' * 60}');
    expect(find.text('voir plus'), findsNothing);
  });

  testWidgets('a content of 100 characters is shown in full', (tester) async {
    await pumpCard(tester, content: 'c' * 100);

    expect(body(tester), 'c' * 100);
    expect(find.text('voir plus'), findsNothing);
  });

  testWidgets('a longer content is cut until it is expanded', (tester) async {
    await pumpCard(tester, content: 'c' * 101);
    expect(body(tester).trim(), '${'c' * 100}...');

    await tester.tap(find.text('voir plus'));
    await tester.pump();
    expect(body(tester).trim(), 'c' * 101);

    await tester.tap(find.text('voir moins'));
    await tester.pump();
    expect(body(tester).trim(), '${'c' * 100}...');
  });

  testWidgets('an emoji on the limit is kept whole', (tester) async {
    await pumpCard(tester, content: '${'c' * 99}😀 and more');

    expect(body(tester).trim(), '${'c' * 99}😀...');
  });

  List<String?> links(WidgetTester tester) =>
      bodySpans(tester)
          .whereType<TextSpan>()
          .where((span) => span.recognizer is TapGestureRecognizer)
          .map((span) => span.text)
          .toList();

  testWidgets('a link ends with its line', (tester) async {
    const content = 'Tickets:\nhttps://example.com/a\nSee  you\nthere';
    await pumpCard(tester, content: content);

    expect(links(tester), ['https://example.com/a']);
    expect(body(tester), content);
  });

  testWidgets('a link across the limit is left out until expanded', (
    tester,
  ) async {
    final link = 'https://example.com/${'a' * 40}';
    await pumpCard(tester, content: '${'c' * 80} $link end');
    expect(links(tester), isEmpty);
    expect(body(tester).trim(), '${'c' * 80}...');

    await tester.tap(find.text('voir plus'));
    await tester.pump();
    expect(links(tester), [link]);
  });

  testWidgets('a long link opening the content is kept whole', (tester) async {
    final link = 'https://example.com/${'a' * 100}';
    await pumpCard(tester, content: link);
    expect(links(tester), [link]);
    expect(find.text('voir plus'), findsNothing);

    await pumpCard(tester, content: '$link and more');
    expect(links(tester), [link]);
    expect(body(tester).trim(), '$link...');
    expect(find.text('voir plus'), findsOneWidget);
  });
}
