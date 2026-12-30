import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/main.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';
import 'package:titan/vote/providers/list_provider.dart';
import 'package:titan/vote/router.dart';
import 'package:titan/vote/ui/pages/main_page/main_page.dart';

import '../../shared/app_scaffold.dart';
import '../../shared/repository_stubs.dart';
import '../vote_fixtures.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'a vote app link opens the linked list detail and never falls back',
    (tester) async {
      when(() => scaffold.repository.campaignListsGet()).thenAnswer(
        (_) async => chopperListResponse([
          voteListFixture('list-1', 'Other List'),
          ListReturn.empty().copyWith(
            id: 'list-2',
            name: 'City List',
            description: 'Build a better campus',
            program: 'A clear program',
            section: sectionFixture('s-1', 'Bureau des Sports'),
            members: const [],
          ),
        ]),
      );
      when(
        () => scaffold.repository.campaignListsListIdLogoGet(
          listId: any(named: 'listId'),
        ),
      ).thenAnswer((_) async => fileNotFound());

      final container = scaffold.makeContainer();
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

      final detailPath = VoteRouter.detailPath('list-2');
      links.add(Uri.parse('fr.myecl.titan.dev://vote/detail/list-2'));
      await tester.pump();
      await settle(tester, frames: 30);

      expect(QR.currentPath, detailPath);
      expect(find.text('City List'), findsWidgets);
      expect(find.textContaining('Build a better campus'), findsOneWidget);
      expect(find.text('A clear program'), findsOneWidget);
      expect(find.text('Bureau des Sports'), findsWidgets);
      expect(find.byType(VoteMainPage), findsNothing);
      expect(find.text('Aucune actualité disponible'), findsNothing);
      expect(container.read(pathForwardingProvider).path, detailPath);
      expect(container.read(pathForwardingProvider).preAuth, isTrue);
      expect(container.read(listProvider).id, isNot('list-2'));
      verify(() => scaffold.repository.campaignListsGet()).called(1);
      await scaffold.unmountApp(tester);
    },
  );
}
