import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.enums.swagger.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/raffle/router.dart';
import 'package:titan/raffle/ui/pages/main_page/main_page.dart';

import '../../shared/app_scaffold.dart';
import '../raffle_fixtures.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'deep link to /tombola/detail/<id> loads only that raffle and opens detail',
    (tester) async {
      when(() => scaffold.repository.tombolaRafflesGet()).thenAnswer(
        (_) async => chopperListResponse([
          raffleFixture('r-1', 'Other Gala', RaffleStatusType.open),
          RaffleComplete.empty().copyWith(
            id: 'r-2',
            name: 'Spring Gala',
            groupId: 'group-1',
            description: 'Raffle for the spring trip',
            status: RaffleStatusType.open,
          ),
        ]),
      );
      when(
        () => scaffold.repository.tombolaUsersUserIdCashGet(
          userId: any(named: 'userId'),
        ),
      ).thenAnswer(
        (_) async => chopperResponse(
          AppModulesRaffleSchemasRaffleCashComplete.empty().copyWith(
            userId: 'user-1',
            balance: 1250,
          ),
        ),
      );
      when(
        () => scaffold.repository.tombolaRafflesRaffleIdPackTicketsGet(
          raffleId: any(named: 'raffleId'),
        ),
      ).thenAnswer((_) async => chopperListResponse(<PackTicketSimple>[]));
      when(
        () => scaffold.repository.tombolaRafflesRaffleIdPrizesGet(
          raffleId: any(named: 'raffleId'),
        ),
      ).thenAnswer((_) async => chopperListResponse(<PrizeSimple>[]));

      final container = scaffold.makeContainer(
        user: CoreUser.empty().copyWith(id: 'user-1'),
      );
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);

      final path = RaffleRouter.detailPath('r-2');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 30);

      expect(QR.currentPath, path);
      expect(find.text('Spring Gala'), findsOneWidget);
      expect(find.text('Raffle for the spring trip'), findsOneWidget);
      expect(find.textContaining('1250.00'), findsOneWidget);
      expect(find.byType(RaffleMainPage), findsNothing);
      verify(() => scaffold.repository.tombolaRafflesGet())
          .called(greaterThanOrEqualTo(1));
      verify(
        () => scaffold.repository.tombolaRafflesRaffleIdPackTicketsGet(
          raffleId: 'r-2',
        ),
      ).called(1);
      verify(
        () => scaffold.repository.tombolaRafflesRaffleIdPrizesGet(
          raffleId: 'r-2',
        ),
      ).called(1);
      verifyNever(
        () => scaffold.repository.tombolaUsersUserIdTicketsGet(
          userId: any(named: 'userId'),
        ),
      );
    },
  );

  testWidgets('deep link to /tombola/detail/<missing> shows the error state', (
    tester,
  ) async {
    when(() => scaffold.repository.tombolaRafflesGet()).thenAnswer(
      (_) async => chopperListResponse([
        raffleFixture('r-1', 'Other Gala', RaffleStatusType.open),
      ]),
    );
    final container = scaffold.makeContainer(retry: (count, error) => null);
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);

    final path = RaffleRouter.detailPath('missing');
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: path,
      pumpAndSettle: false,
    );
    await settle(tester, frames: 30);

    expect(QR.currentPath, path);
    expect(find.text('Error'), findsOneWidget);
    expect(find.text('Other Gala'), findsNothing);
    expect(find.byType(RaffleMainPage), findsNothing);
    verify(() => scaffold.repository.tombolaRafflesGet())
        .called(greaterThanOrEqualTo(1));
    expect(tester.takeException(), isNull);
  });
}
