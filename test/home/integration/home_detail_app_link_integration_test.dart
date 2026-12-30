import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/home/router.dart';
import 'package:titan/home/ui/home.dart';
import 'package:titan/main.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';

import '../../shared/app_scaffold.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('an AppLinks calendar link opens the event detail', (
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
    when(() => scaffold.repository.calendarEventsGet()).thenAnswer(
      (_) async => chopperListResponse([other, wanted]),
    );
    when(
      () => scaffold.repository.calendarEventsConfirmedGet(),
    ).thenAnswer((_) async => chopperListResponse(<EventCompleteTicketUrl>[]));
    final links = StreamController<Uri?>();
    addTearDown(links.close);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MyApp(appLinksStream: links.stream),
      ),
    );
    await settle(tester, frames: 20);

    expect(QR.currentPath, FeedRouter.root);
    expect(find.text('Aucune actualité disponible'), findsOneWidget);

    final detailPath = HomeRouter.detailPath('e-2');
    links.add(Uri.parse('fr.myecl.titan.dev://home/detail/e-2'));
    await tester.pump();
    await settle(tester, frames: 20);

    expect(QR.currentPath, detailPath);
    expect(container.read(pathForwardingProvider).path, detailPath);
    expect(container.read(pathForwardingProvider).preAuth, isTrue);
    expect(find.text('Soirée Kino'), findsOneWidget);
    expect(find.text('BDE Info'), findsNWidgets(2));
    expect(find.text('Deux films, une discussion'), findsNWidgets(2));
    expect(find.text('Autre événement'), findsNothing);
    expect(find.text('Évènements à venir'), findsNothing);
    expect(find.text('Aucun évènement'), findsNothing);
    expect(find.byType(HomePage), findsNothing);
    expect(find.text('Aucune actualité disponible'), findsNothing);
    verify(() => scaffold.repository.calendarEventsGet()).called(1);
    await scaffold.unmountApp(tester);
  });
}
