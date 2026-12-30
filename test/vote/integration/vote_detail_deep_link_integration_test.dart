import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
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
    'deep link to /vote/detail/<id> loads only that list and opens detail',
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

      final path = VoteRouter.detailPath('list-2');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 30);

      expect(QR.currentPath, path);
      expect(find.text('City List'), findsWidgets);
      expect(find.textContaining('Build a better campus'), findsOneWidget);
      expect(find.text('A clear program'), findsOneWidget);
      expect(find.text('Bureau des Sports'), findsWidgets);
      expect(find.byType(VoteMainPage), findsNothing);
      expect(container.read(listProvider).id, isNot('list-2'));
      verify(() => scaffold.repository.campaignListsGet()).called(1);
    },
  );

  testWidgets('deep link to /vote/detail/<missing> shows the error state', (
    tester,
  ) async {
    when(() => scaffold.repository.campaignListsGet()).thenAnswer(
      (_) async =>
          chopperListResponse([voteListFixture('list-1', 'Other List')]),
    );
    final container = scaffold.makeContainer(retry: (count, error) => null);
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);

    final path = VoteRouter.detailPath('missing');
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: path,
      pumpAndSettle: false,
    );
    await settle(tester, frames: 30);

    expect(QR.currentPath, path);
    expect(find.text('An error occurred'), findsOneWidget);
    expect(find.text('Other List'), findsNothing);
    expect(find.byType(VoteMainPage), findsNothing);
    verify(() => scaffold.repository.campaignListsGet()).called(1);
    expect(tester.takeException(), isNull);
  });
}
