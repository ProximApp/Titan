import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:titan/generated/openapi.swagger.dart';

import '../../shared/app_scaffold.dart';
import '../../shared/repository_test_support.dart' show chopperError;
import '../mypayment_fixtures.dart';

/// The first visit to MyPayment, and what happens when its terms are declined
/// or cannot be accepted.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  void stubTerms() => when(() => scaffold.repository.mypaymentUsersMeTosGet())
      .thenAnswer(
        (_) async => chopperResponse(
          tos().copyWith(acceptedTosVersion: 0, latestTosVersion: 2),
        ),
      );

  Future<void> openMyPayment(WidgetTester tester) async {
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);
    await scaffold.pumpApp(tester, container, initialPath: '/mypayment');
    await settle(tester, frames: 16);
  }

  testWidgets('a first visit shows the wallet once registered', (tester) async {
    stubMainPage(scaffold);
    var registered = false;
    when(() => scaffold.repository.mypaymentUsersMeTosGet()).thenAnswer(
      (_) async => registered
          ? chopperResponse(
              tos().copyWith(acceptedTosVersion: 0, latestTosVersion: 2),
            )
          : chopperError(404),
    );
    when(() => scaffold.repository.mypaymentUsersMeWalletGet()).thenAnswer(
      (_) async =>
          registered ? chopperResponse(wallet(2510)) : chopperError(404),
    );
    when(() => scaffold.repository.mypaymentUsersMeWalletHistoryGet())
        .thenAnswer(
          (_) async =>
              registered ? chopperListResponse(<History>[]) : chopperError(404),
        );
    when(() => scaffold.repository.mypaymentUsersMeRegisterPost())
        .thenAnswer((_) async {
          registered = true;
          return chopper.Response<void>(http.Response('', 204), null);
        });

    await openMyPayment(tester);
    expect(find.text('New Terms of Service'), findsOneWidget);
    await tester.tap(find.text('Decline'));
    await settle(tester);

    expect(find.textContaining('25,10'), findsOneWidget);
    expect(find.textContaining('could not be loaded'), findsNothing);
    verify(() => scaffold.repository.mypaymentUsersMeRegisterPost()).called(1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('declined terms can be read again and accepted', (tester) async {
    stubMainPage(scaffold);
    stubTerms();
    when(
      () =>
          scaffold.repository.mypaymentUsersMeTosPost(body: any(named: 'body')),
    ).thenAnswer((_) async => chopper.Response(http.Response('', 204), null));

    await openMyPayment(tester);
    await tester.tap(find.text('Decline'));
    await settle(tester);
    expect(find.text('New Terms of Service'), findsNothing);
    expect(find.textContaining('25,10'), findsOneWidget);

    await tester.tap(find.text('Read the terms'));
    await settle(tester);
    expect(find.text('New Terms of Service'), findsOneWidget);

    await tester.tap(find.text('Accept'));
    await settle(tester, frames: 16);
    expect(find.text('New Terms of Service'), findsNothing);
    expect(find.text('Read the terms'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('refused terms are reported and read again', (tester) async {
    stubMainPage(scaffold);
    var latest = 2;
    when(() => scaffold.repository.mypaymentUsersMeTosGet()).thenAnswer(
      (_) async => chopperResponse(
        tos().copyWith(acceptedTosVersion: 0, latestTosVersion: latest),
      ),
    );
    final signed = <int>[];
    when(
      () =>
          scaffold.repository.mypaymentUsersMeTosPost(body: any(named: 'body')),
    ).thenAnswer((invocation) async {
      final body = invocation.namedArguments[#body] as TOSSignature;
      signed.add(body.acceptedTosVersion);
      return body.acceptedTosVersion == 3
          ? chopper.Response(http.Response('', 204), null)
          : chopperError(400);
    });

    await openMyPayment(tester);
    latest = 3;
    await tester.tap(find.text('Accept'));
    await settle(tester, frames: 12);
    expect(
      find.text('The terms could not be accepted. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('New Terms of Service'), findsOneWidget);
    await scaffold.drainToast(tester);

    await tester.tap(find.text('Accept'));
    await settle(tester, frames: 16);
    expect(signed, [2, 3]);
    expect(find.text('New Terms of Service'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a wallet that cannot be read says so in plain words', (
    tester,
  ) async {
    stubMainPage(scaffold);
    when(() => scaffold.repository.mypaymentUsersMeWalletGet())
        .thenAnswer((_) async => chopperError(500));
    when(() => scaffold.repository.mypaymentUsersMeWalletHistoryGet())
        .thenAnswer((_) async => chopperError(500));

    await openMyPayment(tester);

    expect(find.text('The balance could not be loaded'), findsOneWidget);
    expect(find.text('The transactions could not be loaded'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a history holding only pending transactions is empty', (
    tester,
  ) async {
    stubMainPage(
      scaffold,
      historyList: [
        History.empty().copyWith(status: TransactionStatus.pending),
      ],
    );

    await openMyPayment(tester);

    expect(find.text('No transaction'), findsOneWidget);
  });

  testWidgets('terms accepted while offline stay on screen', (tester) async {
    stubMainPage(scaffold);
    stubTerms();
    when(
      () =>
          scaffold.repository.mypaymentUsersMeTosPost(body: any(named: 'body')),
    ).thenThrow(Exception('offline'));

    await openMyPayment(tester);
    when(() => scaffold.repository.mypaymentUsersMeTosGet())
        .thenThrow(Exception('offline'));
    await tester.tap(find.text('Accept'));
    await settle(tester, frames: 12);

    expect(
      find.text('The terms could not be accepted. Please try again.'),
      findsOneWidget,
    );
    expect(find.text('New Terms of Service'), findsOneWidget);
    expect(find.textContaining('Some terms'), findsOneWidget);
    await scaffold.drainToast(tester);
    expect(tester.takeException(), isNull);
  });
}
