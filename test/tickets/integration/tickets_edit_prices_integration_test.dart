import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tools/ui/styleguide/bottom_modal_template.dart';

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
    // A focused field animates itself into view, and the page ignores pointers
    // for as long as it scrolls: let that finish before reaching the button.
    tester.binding.focusManager.primaryFocus?.unfocus();
    await pumpFrames(tester, 8);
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

  /// Opens the [button] sheet if needed, types [values] in its fields and
  /// submits it.
  Future<void> submitSheet(
    WidgetTester tester,
    String button,
    List<String> values,
  ) async {
    final sheet = find.byType(BottomModalTemplate);
    if (sheet.evaluate().isEmpty) {
      await scrollTo(tester, find.text(button));
      await tester.tap(find.text(button));
      await pumpFrames(tester, 14);
    }
    final fields = find.descendant(
      of: sheet,
      matching: find.byType(TextFormField),
    );
    for (final (index, value) in values.indexed) {
      await tester.enterText(fields.at(index), value);
    }
    await tester.tap(find.text(button).last);
    await pumpFrames(tester, 16);
  }

  for (final typed in ['5,50', '5.50', '5,5']) {
    testWidgets('a new category typed at $typed costs 550 cents', (
      tester,
    ) async {
      when(
        // ignore: void_checks
        () => scaffold.repository.ticketsAdminEventsEventIdCategoriesPost(
          eventId: any(named: 'eventId'),
          body: any(named: 'body'),
        ),
      ).thenAnswer((_) async => chopperResponse(CategoryComplete.empty()));
      await pumpEdit(
        scaffold,
        tester,
        sellerContainer(scaffold),
        eventFixture(),
      );
      await submitSheet(tester, 'Add category', ['VIP', typed]);

      final created =
          verify(
                () =>
                    scaffold.repository.ticketsAdminEventsEventIdCategoriesPost(
                      eventId: 'evt-1',
                      body: captureAny(named: 'body'),
                    ),
              ).captured.single
              as CategoryCreate;
      expect(created.price, 550);
      await scaffold.drainToast(tester);
    });
  }

  testWidgets('an invalid category stays in its sheet, unsent', (tester) async {
    await pumpEdit(scaffold, tester, sellerContainer(scaffold), eventFixture());
    for (final (price, error) in [
      ('abc', 'Invalid number'),
      ('0,50', 'Price must be 0€ or greater than 1€'),
      ('5,555', 'Invalid number'),
    ]) {
      await submitSheet(tester, 'Add category', ['VIP', price]);
      expect(find.text(error), findsOneWidget, reason: price);
    }
    await submitSheet(tester, 'Add category', [' ', '5', 'many']);
    expect(find.text('Please enter a value'), findsOneWidget);
    expect(find.text('Invalid number'), findsOneWidget);
    verifyNever(
      () => scaffold.repository.ticketsAdminEventsEventIdCategoriesPost(
        eventId: any(named: 'eventId'),
        body: any(named: 'body'),
      ),
    );
  });

  testWidgets('a new question keeps the cents of its price', (tester) async {
    when(
      // ignore: void_checks
      () => scaffold.repository.ticketsAdminEventsEventIdQuestionsPost(
        eventId: any(named: 'eventId'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async => chopperResponse(Question.empty()));
    await pumpEdit(scaffold, tester, sellerContainer(scaffold), eventFixture());
    await submitSheet(tester, 'Add a question', ['Meal?', 'abc']);
    expect(find.text('Invalid number'), findsOneWidget);
    await submitSheet(tester, 'Add a question', ['Meal?', '2,30']);

    final created =
        verify(
              () => scaffold.repository.ticketsAdminEventsEventIdQuestionsPost(
                eventId: 'evt-1',
                body: captureAny(named: 'body'),
              ),
            ).captured.single
            as QuestionCreate;
    expect(created.price, 230);
    await scaffold.drainToast(tester);
  });

  testWidgets('the rows save decimal prices', (tester) async {
    await pumpEdit(scaffold, tester, sellerContainer(scaffold), eventFixture());
    await scrollTo(tester, field('10.0'));
    await tester.enterText(field('10.0'), '12,50');
    await scrollTo(tester, field('0.5'));
    await tester.enterText(field('0.5'), '2,30');
    await save(tester);

    expect(sentCategory()['price'], 1250);
    final question = wire(
      verify(
        () => scaffold.repository
            .ticketsAdminEventsEventIdQuestionsQuestionIdPatch(
              eventId: 'evt-1',
              questionId: 'q-1',
              body: captureAny(named: 'body'),
            ),
      ).captured.single,
    );
    expect(question['price'], 230);
    await scaffold.drainToast(tester);
  });

  testWidgets('an invalid row blocks the whole save', (tester) async {
    await pumpEdit(scaffold, tester, sellerContainer(scaffold), eventFixture());
    await scrollTo(tester, field('10.0'));
    await tester.enterText(field('10.0'), '0,50');
    await save(tester);

    expect(find.text('Some fields are invalid'), findsOneWidget);
    expect(find.text('Price must be 0€ or greater than 1€'), findsOneWidget);
    verifyNever(
      () => scaffold.repository.ticketsAdminEventsEventIdPatch(
        eventId: any(named: 'eventId'),
        body: any(named: 'body'),
      ),
    );
    await scaffold.drainToast(tester);
  });

  testWidgets('a row renamed with spaces blocks the save', (tester) async {
    await pumpEdit(scaffold, tester, sellerContainer(scaffold), eventFixture());
    await scrollTo(tester, field('Category 1'));
    await tester.enterText(field('Category 1'), '  ');
    await save(tester);

    expect(find.text('Please enter a value'), findsOneWidget);
    verifyNever(
      () => scaffold.repository.ticketsAdminEventsEventIdPatch(
        eventId: any(named: 'eventId'),
        body: any(named: 'body'),
      ),
    );
    await scaffold.drainToast(tester);
  });
}
