import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';

import '../../shared/app_scaffold.dart';
import '../../shared/repository_test_support.dart' show chopperError;

/// What `/tickets/book` sends and announces when questions are involved: the
/// backend charges every question it receives an answer for, so the answers
/// sent and the total displayed have to agree.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
    when(
      () => scaffold.repository.ticketsEventsEventIdCheckoutPost(
        eventId: any(named: 'eventId'),
        body: any(named: 'body'),
      ),
    ).thenAnswer(
      (_) async => chopperResponse(CheckoutResponse.empty().copyWith(price: 0)),
    );
  });

  QuestionPublic question(
    String id,
    AnswerType type, {
    int? price,
    bool required = false,
  }) => QuestionPublic.empty().copyWith(
    id: id,
    question: id,
    answerType: type,
    price: price,
    required: required,
  );

  /// Pumps the page for an event with a single category, which is therefore
  /// already selected. [balance] is the wallet's, in cents, or null for a
  /// member whose wallet cannot pay.
  Future<void> pumpBook(
    WidgetTester tester, {
    int categoryPrice = 550,
    List<QuestionPublic> questions = const [],
    int? balance,
    bool walletFails = false,
    String? termsError,
    bool deviceUnreachable = false,
  }) async {
    when(() => scaffold.repository.ticketsEventsEventIdGet(eventId: 'evt-1'))
        .thenAnswer(
          (_) async => chopperResponse(
            EventPublic.empty().copyWith(
              id: 'evt-1',
              name: 'Gala 2026',
              categories: [
                CategoryPublic.empty().copyWith(
                  id: 'cat-1',
                  name: 'Normal',
                  price: categoryPrice,
                ),
              ],
              sessions: [
                SessionPublic.empty().copyWith(
                  id: 'ses-1',
                  name: 'Saturday',
                  startDatetime: DateTime(2026, 1, 11, 20),
                ),
              ],
              questions: questions,
            ),
          ),
        );
    when(() => scaffold.repository.mypaymentUsersMeTosGet()).thenAnswer(
      (_) async => termsError != null
          ? chopperError(400, error: termsError)
          : chopperResponse(
              TOSSignatureResponse.empty().copyWith(
                acceptedTosVersion: 1,
                latestTosVersion: 1,
              ),
            ),
    );
    when(() => scaffold.repository.mypaymentUsersMeWalletGet()).thenAnswer(
      (_) async => walletFails
          ? chopperError<Wallet>(500)
          : chopperResponse(Wallet.empty().copyWith(balance: balance ?? 0)),
    );
    when(
      () => scaffold.repository.mypaymentUsersMeWalletDevicesWalletDeviceIdGet(
        walletDeviceId: any(named: 'walletDeviceId'),
      ),
    ).thenAnswer(
      (_) async => deviceUnreachable
          ? throw Exception('offline')
          : chopperResponse(
              WalletDevice.empty().copyWith(status: WalletDeviceStatus.active),
            ),
    );
    when(() => scaffold.repository.ticketsUserMeTicketsGet()).thenAnswer(
      (_) async =>
          chopperListResponse<AppCoreTicketsSchemasTicketsTicketComplete>([]),
    );

    scaffold.setWideSurface(tester);
    final container = scaffold.makeContainer(
      deviceKeyId: balance == null ? null : 'key-1',
    );
    addTearDown(container.dispose);
    container
        .read(pathForwardingProvider.notifier)
        .forward('/tickets/book', queryParameters: {'ticketEventId': 'evt-1'});
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: '/tickets/book',
      pumpAndSettle: false,
    );
    await settle(tester, frames: 12);
  }

  final bookButton = find.widgetWithText(ElevatedButton, 'Book');

  bool canBook(WidgetTester tester) =>
      tester.widget<ElevatedButton>(bookButton).onPressed != null;

  Future<Map<String, dynamic>> book(WidgetTester tester) async {
    tester.binding.focusManager.primaryFocus?.unfocus();
    await settle(tester, frames: 8);
    await tester.ensureVisible(bookButton);
    await tester.tap(bookButton);
    await settle(tester, frames: 12);
    final body = verify(
      () => scaffold.repository.ticketsEventsEventIdCheckoutPost(
        eventId: 'evt-1',
        body: captureAny(named: 'body'),
      ),
    ).captured.single;
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
    return jsonDecode(jsonEncode(body)) as Map<String, dynamic>;
  }

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byType(TextFormField), text);
    await settle(tester, frames: 4);
  }

  testWidgets('a cleared text answer is not sent', (tester) async {
    await pumpBook(tester, questions: [question('Name', AnswerType.text)]);
    await type(tester, 'Alice');
    await type(tester, '');

    expect((await book(tester))['answers'], isEmpty);
  });

  testWidgets('a cleared number answer is not sent', (tester) async {
    await pumpBook(tester, questions: [question('Age', AnswerType.number)]);
    await type(tester, '20');
    await type(tester, '');

    expect((await book(tester))['answers'], isEmpty);
  });

  testWidgets('an unreadable number blocks the booking', (tester) async {
    await pumpBook(tester, questions: [question('Age', AnswerType.number)]);
    expect(canBook(tester), isTrue, reason: 'the question is optional');

    await type(tester, 'twenty');
    expect(canBook(tester), isFalse);

    await type(tester, '20');
    expect(canBook(tester), isTrue);
    expect((await book(tester))['answers'], [
      {'question_id': 'Age', 'answer': 20},
    ]);
  });

  /// The amount on the "Total" line.
  String total(WidgetTester tester) => tester
      .widget<Text>(
        find
            .descendant(
              of: find
                  .ancestor(of: find.text('Total'), matching: find.byType(Row))
                  .first,
              matching: find.byType(Text),
            )
            .last,
      )
      .data!;

  testWidgets('the total follows the answers to paid questions', (
    tester,
  ) async {
    await pumpBook(
      tester,
      questions: [question('Name on the card', AnswerType.text, price: 230)],
    );
    expect(total(tester), '5.5€');
    expect(find.text('+ 2.3€'), findsOneWidget);

    await type(tester, 'Alice');
    expect(total(tester), '7.8€');

    await type(tester, ' ');
    expect(total(tester), '5.5€');
  });

  testWidgets('answering No to a paid question costs nothing', (tester) async {
    await pumpBook(
      tester,
      questions: [question('Drink?', AnswerType.boolean, price: 200)],
    );
    await tester.tap(find.text('Yes'));
    await settle(tester, frames: 4);
    expect(total(tester), '7.5€');

    await tester.tap(find.text('No'));
    await settle(tester, frames: 4);
    expect(total(tester), '5.5€');
    // The answer is still sent: the question may be required
    expect((await book(tester))['answers'], [
      {'question_id': 'Drink?', 'answer': false},
    ]);
  });

  testWidgets('a zero is charged like any other number', (tester) async {
    await pumpBook(
      tester,
      questions: [question('Guests', AnswerType.number, price: 200)],
    );
    await type(tester, '0');

    expect(total(tester), '7.5€');
  });

  testWidgets('refusing the paid option of a free ticket needs no payment', (
    tester,
  ) async {
    await pumpBook(
      tester,
      categoryPrice: 0,
      questions: [
        question('Drink?', AnswerType.boolean, price: 200, required: true),
      ],
    );
    await tester.tap(find.text('Yes'));
    await settle(tester, frames: 4);
    expect(find.text('Payment method'), findsOneWidget);

    await tester.tap(find.text('No'));
    await settle(tester, frames: 4);
    expect(find.text('Payment method'), findsNothing);
    expect(canBook(tester), isTrue);
  });

  testWidgets('a free question announces no price', (tester) async {
    await pumpBook(tester, questions: [question('Name', AnswerType.text)]);

    expect(find.textContaining('+ '), findsNothing);
  });

  testWidgets('a paid answer on a free category asks for a payment method', (
    tester,
  ) async {
    await pumpBook(
      tester,
      categoryPrice: 0,
      questions: [question('Name', AnswerType.text, price: 300)],
    );
    expect(find.text('Payment method'), findsNothing);

    await type(tester, 'Alice');
    expect(find.text('Payment method'), findsOneWidget);
  });

  testWidgets('the balance is compared with the whole total', (tester) async {
    await pumpBook(
      tester,
      balance: 600,
      questions: [question('Name', AnswerType.text, price: 100)],
    );
    expect(find.text('Insufficient Funds'), findsNothing);

    await type(tester, 'Alice');
    expect(find.text('Insufficient Funds'), findsOneWidget);
  });

  testWidgets('below one euro the wallet is the method used', (tester) async {
    await pumpBook(tester, categoryPrice: 50, balance: 600);

    expect(find.text('From 1€'), findsOneWidget);
    expect(canBook(tester), isTrue);
    // The disabled tile is not a selectable one.
    await tester.tap(find.text('HelloAsso'));
    await settle(tester, frames: 4);
    expect(
      (await book(tester))['mypayment_request_method'],
      RequestType.transactionRequest.value,
    );
  });

  testWidgets('below one euro without a wallet nothing can pay', (
    tester,
  ) async {
    await pumpBook(tester, categoryPrice: 50);

    expect(find.text('From 1€'), findsOneWidget);
    expect(find.text('Device not registered'), findsOneWidget);
    expect(canBook(tester), isFalse);
  });

  testWidgets('a free ticket needs no payment method', (tester) async {
    await pumpBook(tester, categoryPrice: 0);

    expect(find.text('Payment method'), findsNothing);
    expect(canBook(tester), isTrue);
    await book(tester);
  });

  testWidgets('HelloAsso comes back once an answer reaches one euro', (
    tester,
  ) async {
    await pumpBook(
      tester,
      categoryPrice: 0,
      questions: [
        question('Cheap', AnswerType.text, price: 50),
        question('Drink?', AnswerType.boolean, price: 50),
      ],
    );
    await type(tester, 'x');
    expect(canBook(tester), isFalse);

    await tester.tap(find.text('Yes'));
    await settle(tester, frames: 4);
    expect(find.text('From 1€'), findsNothing);
    expect(
      (await book(tester))['mypayment_request_method'],
      RequestType.transferRequest.value,
    );
  });

  testWidgets('an unavailable HelloAsso is explained', (tester) async {
    await pumpBook(tester);
    when(
      () => scaffold.repository.ticketsEventsEventIdCheckoutPost(
        eventId: any(named: 'eventId'),
        body: any(named: 'body'),
      ),
    ).thenAnswer(
      (_) async =>
          chopperError(503, error: '{"detail":"HelloAsso is unavailable"}'),
    );
    await tester.ensureVisible(bookButton);
    await tester.tap(bookButton);
    await settle(tester, frames: 12);

    expect(
      find.text('HelloAsso is unavailable at the moment. Try again later.'),
      findsOneWidget,
    );
    await scaffold.drainToast(tester);
  });

  testWidgets('a wallet that cannot be read is not reported as empty', (
    tester,
  ) async {
    await pumpBook(tester, balance: 600, walletFails: true);

    expect(find.text('Wallet unavailable'), findsOneWidget);
    expect(find.text('Insufficient Funds'), findsNothing);
    expect(canBook(tester), isTrue, reason: 'HelloAsso can still pay');
  });

  testWidgets('terms that cannot be read are not reported as refused', (
    tester,
  ) async {
    await pumpBook(tester, balance: 600, termsError: 'Internal error');

    expect(find.text('Wallet unavailable'), findsOneWidget);
    expect(find.text('Please accept the Terms of Service.'), findsNothing);
  });

  testWidgets('a member without a wallet is asked to accept the terms', (
    tester,
  ) async {
    await pumpBook(
      tester,
      termsError: '{"detail":"User is not registered for MyPayment"}',
    );

    expect(find.text('Please accept the Terms of Service.'), findsOneWidget);
  });

  testWidgets('an unreachable device check is reported while it is retried', (
    tester,
  ) async {
    await pumpBook(
      tester,
      categoryPrice: 50,
      balance: 600,
      deviceUnreachable: true,
    );

    expect(find.text('Wallet unavailable'), findsOneWidget);
    expect(canBook(tester), isFalse);
    // Let the background retries run out.
    await tester.pump(const Duration(minutes: 2));
  });
}
