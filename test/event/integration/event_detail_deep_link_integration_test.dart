import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/event/router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';

import '../../shared/app_scaffold.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('deep link to /event/detail/<id> opens that event', (
    tester,
  ) async {
    final now = DateTime.now();
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);
    final wanted = EventCompleteTicketUrl.empty().copyWith(
      id: 'e-2',
      name: 'Soirée Kino',
      location: 'Amphi Darwin',
      description: 'Deux films, une discussion',
      association: Association.empty().copyWith(name: 'BDE Info'),
      start: now.add(const Duration(days: 2, hours: 20)),
      end: now.add(const Duration(days: 2, hours: 23)),
    );
    final other = EventCompleteTicketUrl.empty().copyWith(
      id: 'e-1',
      name: 'Autre événement',
      start: now.add(const Duration(days: 3)),
      end: now.add(const Duration(days: 3, hours: 2)),
    );
    when(() => scaffold.repository.calendarEventsGet())
        .thenAnswer((_) async => chopperListResponse([other, wanted]));
    when(
      () => scaffold.repository.calendarEventsConfirmedGet(),
    ).thenAnswer((_) async => chopperListResponse(<EventCompleteTicketUrl>[]));

    final path = EventRouter.detailPath('e-2');
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: path,
      pumpAndSettle: false,
    );
    await settle(tester, frames: 20);

    expect(QR.currentPath, path);
    expect(find.text('Soirée Kino'), findsOneWidget);
    expect(find.text('BDE Info'), findsNWidgets(2));
    expect(find.text('Deux films, une discussion'), findsNWidgets(2));
    expect(find.text('Autre événement'), findsNothing);
    expect(find.text('Mes événements'), findsNothing);
    expect(find.text('Aucun événement'), findsNothing);
    verify(() => scaffold.repository.calendarEventsGet()).called(1);
  });

  testWidgets('deep link to /event/detail/<missing> shows the error state', (
    tester,
  ) async {
    final container = scaffold.makeContainer(retry: (count, error) => null);
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);
    when(
      () => scaffold.repository.calendarEventsGet(),
    ).thenAnswer((_) async => chopperListResponse(<EventCompleteTicketUrl>[]));

    final path = EventRouter.detailPath('e-missing');
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: path,
      pumpAndSettle: false,
    );
    await settle(tester, frames: 20);

    expect(QR.currentPath, path);
    expect(find.text('No event'), findsOneWidget);
    expect(find.text('Mes événements'), findsNothing);
    verify(() => scaffold.repository.calendarEventsGet()).called(1);
    expect(tester.takeException(), isNull);
  });
}
