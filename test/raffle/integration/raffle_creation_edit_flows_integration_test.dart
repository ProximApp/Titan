import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'
    show AsyncData, AsyncError, AsyncValue;
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/raffle/providers/raffle_id_provider.dart';
import 'package:titan/raffle/providers/raffle_list_provider.dart';
import 'package:titan/raffle/providers/raffle_provider.dart';
import 'package:titan/raffle/providers/tombola_logos_provider.dart';
import 'package:titan/tools/functions.dart' show getTitanLogo;
import 'package:titan/raffle/ui/pages/creation_edit_page/ticket_ui.dart';
import 'package:titan/tools/ui/heroicons.dart';

import '../../shared/app_scaffold.dart';
import '../../shared/repository_stubs.dart';
import '../raffle_fixtures.dart';

/// The creation page's edit half (`/tombola/detail/creation`): the raffle
/// NAME save (which never reached the wire — `updateRaffle` was a local
/// write only), the ticket strip's delete round trip, and the locked
/// status's winning-ticket strip. The existing creation test covers the
/// open/lock dialogs, the prize strip and the stats.
///
/// No test here leaves the page (convention 10): both journeys to a
/// deferred add/edit form get their own file —
/// `raffle_creation_ticket_edit_journey_` and `raffle_edit_prize_
/// integration_test.dart`.
final adminUser = CoreUser.empty().copyWith(
  id: 'user-1',
  groups: [
    CoreGroupSimple(
      name: 'admin_raffle',
      id: '0a25cb76-4b63-4fd3-b939-da6d9feabf28',
    ),
  ],
);

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  Future<void> pumpCreation(
    WidgetTester tester, {
    RaffleStatusType status = RaffleStatusType.creation,
    List<PackTicketSimple> packTickets = const [],
    List<dynamic> providerOverrides = const [],
  }) async {
    stubCreationData(
      scaffold,
      status: status,
      packTickets: packTickets,
      withRaffleTickets: true,
    );
    scaffold.setWideSurface(tester);
    final container = scaffold.makeContainer(
      user: adminUser,
      providerOverrides: providerOverrides,
    );
    addTearDown(container.dispose);
    container.read(raffleIdProvider.notifier).setId('r-1');
    // Seed the logo map as loaded with a logo: the edit page's build-time
    // `whenData` then assigns `logoFile` and its logo display runs the
    // non-null branch (the empty seed would leave logoFile null — the
    // page itself never kicks the fetch, only the cards do). The logo GET
    // is stubbed below in case a card on the page kicks it anyway.
    when(
      () => scaffold.repository.tombolaRafflesRaffleIdLogoGet(
        raffleId: any(named: 'raffleId'),
      ),
    ).thenAnswer((_) async => fileNotFound());
    container
        .read(tombolaLogosProvider.notifier)
        .setTData('r-1', AsyncData([Image.asset(getTitanLogo())]));
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: '/tombola/detail/creation',
      pumpAndSettle: false,
    );
    await settle(tester, frames: 24);
    expect(QR.currentPath, '/tombola/detail/creation');
  }

  testWidgets('saving the raffle name PATCHes it to the backend', (
    tester,
  ) async {
    when(
      // ignore: void_checks
      () => scaffold.repository.tombolaRafflesRaffleIdPatch(
        raffleId: any(named: 'raffleId'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async => chopperResponseVoid());
    await pumpCreation(tester);

    expect(find.byType(TextFormField), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), 'Gala 2026');
    await settle(tester, frames: 2);
    await scaffold.unfocus(tester);
    await scaffold.ensureOnScreen(tester, find.text('Edit'));
    await tester.tap(find.text('Edit'));
    await settle(tester, frames: 20);

    final captured = verify(
      () => scaffold.repository.tombolaRafflesRaffleIdPatch(
        raffleId: captureAny(named: 'raffleId'),
        body: captureAny(named: 'body'),
      ),
    ).captured;
    expect(captured[0], 'r-1');
    final body = captured[1] as RaffleEdit;
    expect(body.name, 'Gala 2026');
    expect(body.description, 'A good cause');
  });

  testWidgets('an empty raffle name never leaves the form', (tester) async {
    when(
      // ignore: void_checks
      () => scaffold.repository.tombolaRafflesRaffleIdPatch(
        raffleId: any(named: 'raffleId'),
        body: any(named: 'body'),
      ),
    ).thenAnswer((_) async => chopperResponseVoid());
    await pumpCreation(tester);

    await tester.enterText(find.byType(TextFormField), '');
    await settle(tester, frames: 2);
    await scaffold.unfocus(tester);
    await scaffold.ensureOnScreen(tester, find.text('Edit'));
    await tester.tap(find.text('Edit'));
    await settle(tester, frames: 20);

    expect(find.text('This field is required'), findsOneWidget);
    verifyNever(
      () => scaffold.repository.tombolaRafflesRaffleIdPatch(
        raffleId: any(named: 'raffleId'),
        body: any(named: 'body'),
      ),
    );
  });

  testWidgets(
    'deleting a pack ticket confirms through the dialog then DELETEs',
    (tester) async {
      final ticket = PackTicketSimple.empty().copyWith(
        id: 'pt-1',
        price: 25,
        packSize: 10,
        raffleId: 'r-1',
      );
      stubCreationData(
        scaffold,
        packTickets: [ticket],
        withRaffleTickets: true,
      );
      when(
        // ignore: void_checks
        () => scaffold.repository.tombolaPackTicketsPackticketIdDelete(
          packticketId: any(named: 'packticketId'),
        ),
      ).thenAnswer((_) async => chopperResponseVoid());

      scaffold.setWideSurface(tester);
      final container = scaffold.makeContainer(user: adminUser);
      addTearDown(container.dispose);
      container.read(raffleIdProvider.notifier).setId('r-1');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: '/tombola/detail/creation',
        pumpAndSettle: false,
      );
      await settle(tester, frames: 24);

      expect(find.byType(TicketUI), findsOneWidget);
      // Two trash icons live on this page (prize card + ticket card); the
      // ticket strip owns its own.
      await tester.tap(
        find.descendant(
          of: find.byType(TicketUI),
          matching: find.byWidgetPredicate(
            (w) => w is HeroIcon && w.icon == HeroIcons.trash,
          ),
        ),
      );
      await settle(tester, frames: 12);

      expect(find.text('Supprimer le ticket'), findsOneWidget);
      expect(
        find.text('Voulez-vous vraiment supprimer ce ticket?'),
        findsOneWidget,
      );
      await tester.tap(find.text('Confirm'));
      await settle(tester, frames: 16);

      verify(
        () => scaffold.repository.tombolaPackTicketsPackticketIdDelete(
          packticketId: 'pt-1',
        ),
      ).called(1);
      expect(find.text('Ticket deleted'), findsOneWidget);
      await scaffold.drainToast(tester);
    },
  );

  testWidgets('a locked raffle shows the winning-ticket strip instead', (
    tester,
  ) async {
    await pumpCreation(tester, status: RaffleStatusType.lock);

    expect(find.text('Tickets gagnants'), findsOneWidget);
    expect(find.text("Il n'y a pas de ticket gagnant"), findsOneWidget);
    expect(find.byType(TicketUI), findsNothing);
  });

  /// Taps the Edit button after filling the name, with the list the page
  /// watched held in [state]. The edit itself always answers success, so the
  /// only thing deciding the outcome is the arm that runs afterwards.
  Future<void> editWithListIn(
    WidgetTester tester,
    AsyncValue<List<RaffleComplete>> state,
  ) async {
    await pumpCreation(
      tester,
      providerOverrides: [
        // The page renders its form from `raffleProvider`; pin that so the
        // form is a real creation-status raffle while the LIST stays in the
        // state under test.
        raffleProvider.overrideWithValue(
          raffleFixture('r-1', 'Gala', RaffleStatusType.creation),
        ),
        raffleListProvider.overrideWith(() => FixedRaffleListWithWrite(state)),
      ],
    );

    await tester.enterText(find.byType(TextFormField), 'Gala 2026');
    await settle(tester, frames: 2);
    await scaffold.unfocus(tester);
    await scaffold.ensureOnScreen(tester, find.text('Edit'));
    await tester.tap(find.text('Edit'));
    await settle(tester, frames: 20);
  }

  testWidgets('an edit that lands while the list is loading keeps the form', (
    tester,
  ) async {
    // The `loading` arm: the raffle was saved, but the list the page reads to
    // decide where to go next has not answered, so the page stays put instead
    // of routing on a list it does not have.
    await editWithListIn(tester, const AsyncValue.loading());

    expect(find.byType(TextFormField), findsOneWidget);
    expect(QR.currentPath, '/tombola/detail/creation');
    expect(tester.takeException(), isNull);
  });

  testWidgets('an edit that lands on a failed list keeps the form', (
    tester,
  ) async {
    // The `error` arm, same contract: the save happened, the list did not
    // load, so nothing is routed and nothing is redrawn as if it had.
    await editWithListIn(
      tester,
      AsyncError('the list never loaded', StackTrace.current),
    );

    expect(find.byType(TextFormField), findsOneWidget);
    expect(QR.currentPath, '/tombola/detail/creation');
    expect(tester.takeException(), isNull);
  });
}
