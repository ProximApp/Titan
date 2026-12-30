import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:titan/generated/openapi.swagger.dart';

import '../../shared/app_scaffold.dart';
import '../tickets_fixtures.dart';

/// The money and capacity fields of `/tickets/edit`, checked on the JSON the
/// backend receives: a wrong value here is stored silently, under a success
/// toast.
EventAdmin eventFixture({int? quota, int categorySold = 0}) =>
    EventAdmin.empty().copyWith(
      id: 'evt-1',
      name: 'Gala 2026',
      storeId: 'store-1',
      openDatetime: DateTime(2026, 1, 10, 18),
      quota: quota,
      categories: [
        CategoryAdmin.empty().copyWith(
          id: 'cat-1',
          name: 'Normal',
          price: 1000,
          ticketsSold: categorySold,
        ),
      ],
      sessions: [
        SessionAdmin.empty().copyWith(
          id: 'ses-1',
          name: 'Saturday',
          startDatetime: DateTime(2026, 1, 11, 20),
        ),
      ],
      questions: [
        QuestionAdmin.empty().copyWith(
          id: 'q-1',
          question: 'Drink?',
          answerType: AnswerType.boolean,
          price: 50,
        ),
      ],
    );

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
    when(
      // ignore: void_checks
      () => scaffold.repository.ticketsAdminEventsEventIdPatch(
        eventId: any(named: 'eventId'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async => chopperResponseVoid());
    when(
      // ignore: void_checks
      () => scaffold.repository
          .ticketsAdminEventsEventIdCategoriesCategoryIdPatch(
            eventId: any(named: 'eventId'),
            categoryId: any(named: 'categoryId'),
            body: any(named: 'body'),
          ),
    ).thenAnswer((_) async => chopperResponseVoid());
    when(
      // ignore: void_checks
      () =>
          scaffold.repository.ticketsAdminEventsEventIdQuestionsQuestionIdPatch(
            eventId: any(named: 'eventId'),
            questionId: any(named: 'questionId'),
            body: any(named: 'body'),
          ),
    ).thenAnswer((_) async => chopperResponseVoid());
    when(() => scaffold.repository.ticketsEventsGet()).thenAnswer(
      (_) async => chopperListResponse<EventSimple>(<EventSimple>[]),
    );
  });

  Map<String, dynamic> wire(Object? body) =>
      jsonDecode(jsonEncode(body)) as Map<String, dynamic>;

  Finder field(String label) => find.widgetWithText(TextFormField, label);

  Future<void> save(WidgetTester tester) async {
    await scrollTo(tester, find.text('Save changes'));
    await tester.tap(find.text('Save changes'));
    await pumpFrames(tester, 12);
  }

  Map<String, dynamic> sentEvent() => wire(
    verify(
      () => scaffold.repository.ticketsAdminEventsEventIdPatch(
        eventId: 'evt-1',
        body: captureAny(named: 'body'),
      ),
    ).captured.single,
  );

  Map<String, dynamic> sentCategory() => wire(
    verify(
      () => scaffold.repository
          .ticketsAdminEventsEventIdCategoriesCategoryIdPatch(
            eventId: 'evt-1',
            categoryId: 'cat-1',
            body: captureAny(named: 'body'),
          ),
    ).captured.single,
  );

  testWidgets('renaming an unlimited event keeps it unlimited', (tester) async {
    await pumpEdit(scaffold, tester, sellerContainer(scaffold), eventFixture());
    await tester.enterText(field('Gala 2026'), 'Gala renamed');
    await save(tester);

    final body = sentEvent();
    expect(body['name'], 'Gala renamed');
    expect(body['quota'], isNull, reason: 'a quota of 0 reads as sold out');
    await scaffold.drainToast(tester);
  });

  testWidgets('emptying the event quota lifts it', (tester) async {
    await pumpEdit(
      scaffold,
      tester,
      sellerContainer(scaffold),
      eventFixture(quota: 200),
    );
    await tester.enterText(field('Quota (Optional)').first, '');
    await save(tester);

    final body = sentEvent();
    expect(body, contains('quota'), reason: 'a missing key means unchanged');
    expect(body['quota'], isNull);
    await scaffold.drainToast(tester);
  });

  testWidgets('a sold category can be disabled', (tester) async {
    await pumpEdit(
      scaffold,
      tester,
      sellerContainer(scaffold),
      eventFixture(categorySold: 1),
    );
    await scrollTo(tester, find.text('Category activated'));
    await tester.tap(find.byType(Switch).at(1));
    await pumpFrames(tester, 4);
    await save(tester);

    final body = sentCategory();
    expect(body['disabled'], isTrue);
    expect(
      body,
      isNot(contains('price')),
      reason: 'the backend answers 400 to any price once a ticket is sold',
    );
    await scaffold.drainToast(tester);
  });
}
