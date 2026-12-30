import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.enums.swagger.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/main.dart';
import 'package:titan/raffle/router.dart';
import 'package:titan/raffle/ui/pages/main_page/main_page.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';

import '../../shared/app_scaffold.dart';
import '../raffle_fixtures.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'a raffle app link opens the linked raffle detail and never falls back',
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
      final links = StreamController<Uri?>();
      addTearDown(links.close);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MyApp(appLinksStream: links.stream),
        ),
      );
      await settle(tester, frames: 20);

      expect(find.text('Aucune actualité disponible'), findsOneWidget);
      expect(QR.currentPath, FeedRouter.root);

      final detailPath = RaffleRouter.detailPath('r-2');
      links.add(Uri.parse('fr.myecl.titan.dev://tombola/detail/r-2'));
      await tester.pump();
      await settle(tester, frames: 30);

      expect(QR.currentPath, detailPath);
      expect(find.text('Spring Gala'), findsOneWidget);
      expect(find.text('Raffle for the spring trip'), findsOneWidget);
      expect(find.textContaining('1250.00'), findsOneWidget);
      expect(find.byType(RaffleMainPage), findsNothing);
      expect(find.text('Aucune actualité disponible'), findsNothing);
      expect(container.read(pathForwardingProvider).path, detailPath);
      expect(container.read(pathForwardingProvider).preAuth, isTrue);
      verify(
        () => scaffold.repository.tombolaRafflesGet(),
      ).called(greaterThanOrEqualTo(1));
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
      await scaffold.unmountApp(tester);
    },
  );
}
