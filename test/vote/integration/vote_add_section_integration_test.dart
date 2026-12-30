import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:titan/generated/openapi.enums.swagger.dart' as enums;
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/vote/providers/sections_list_provider.dart';
import 'package:titan/vote/router.dart';

import '../../shared/app_scaffold.dart';
import '../../shared/repository_stubs.dart';
import '../../shared/repository_test_support.dart' show chopperError;
import '../vote_fixtures.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'the add-section form mounts from /vote/admin and creates a section',
    (tester) async {
      final container = scaffold.makeContainer(user: voteAdminUserFixture());
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      stubVoteAdmin(
        scaffold,
        status: enums.StatusType.waiting,
        sections: const [],
      );

      await scaffold.pumpApp(
        tester,
        container,
        initialPath:
            '${VoteRouter.root}${VoteRouter.admin}${VoteRouter.addSection}',
        pumpAndSettle: false,
      );
      await settle(tester);

      // The add-section form renders its title and both fields.
      expect(find.text('Add a section'), findsOneWidget);
      expect(find.text('Section name'), findsOneWidget);
      expect(find.text('Section description'), findsOneWidget);

      // Fill and submit: the real POST fires, then the page navigates back.
      when(
        () =>
            scaffold.repository.campaignSectionsPost(body: any(named: 'body')),
      ).thenAnswer(
        (_) async => chopperResponse(
          SectionComplete.empty().copyWith(
            id: 's-new',
            name: 'Culture',
            description: 'Everything culture',
          ),
        ),
      );
      await tester.enterText(find.byType(TextField).first, 'Culture');
      await tester.enterText(find.byType(TextField).last, 'Everything culture');
      await settle(tester, frames: 4);
      await tester.tap(find.text('Add'));
      await settle(tester, frames: 10);

      // The admin page is back and the new section chip is rendered.
      expect(find.text('Administration'), findsOneWidget);
      expect(find.text('Culture'), findsOneWidget);
      // Drain the success-toast timer so nothing stays pending.
      await tester.pump(const Duration(seconds: 3));
      await tester.pump();
    },
  );

  testWidgets('a refused create keeps the form open and reports the failure', (
    tester,
  ) async {
    final container = scaffold.makeContainer(user: voteAdminUserFixture());
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);
    stubVoteAdmin(
      scaffold,
      status: enums.StatusType.waiting,
      sections: const [],
    );
    when(
      () => scaffold.repository.campaignSectionsPost(body: any(named: 'body')),
    ).thenAnswer((_) async => chopperError(500));

    await scaffold.pumpApp(
      tester,
      container,
      initialPath:
          '${VoteRouter.root}${VoteRouter.admin}${VoteRouter.addSection}',
      pumpAndSettle: false,
    );
    await settle(tester);

    await tester.enterText(find.byType(TextField).first, 'Culture');
    await tester.enterText(find.byType(TextField).last, 'Everything culture');
    await settle(tester, frames: 4);
    await tester.tap(find.text('Add'));
    await settle(tester, frames: 12);

    // The section was not created, so the page stays put and says so.
    expect(find.text('Error adding'), findsOneWidget);
    expect(find.text('Section added'), findsNothing);
    expect(find.text('Add a section'), findsOneWidget);
    await scaffold.drainToast(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('adding a section keeps the lists of the others', (tester) async {
    final container = scaffold.makeContainer(user: voteAdminUserFixture());
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);
    final sport = sectionFixture('s-1', 'Bureau des Sports');
    final culture = sectionFixture('s-new', 'Culture');
    stubVoteAdmin(
      scaffold,
      status: enums.StatusType.waiting,
      sections: [sport],
      lists: [voteListFixture('l-1', 'Les Rapides', section: sport)],
    );
    when(
      () => scaffold.repository.campaignListsListIdLogoGet(
        listId: any(named: 'listId'),
      ),
    ).thenAnswer((_) async => fileNotFound());
    when(
      () => scaffold.repository.campaignSectionsPost(body: any(named: 'body')),
    ).thenAnswer((_) async => chopperResponse(culture));

    await scaffold.pumpApp(
      tester,
      container,
      initialPath:
          '${VoteRouter.root}${VoteRouter.admin}${VoteRouter.addSection}',
      pumpAndSettle: false,
    );
    await settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Culture');
    await settle(tester, frames: 4);
    await tester.tap(find.text('Add'));
    await settle(tester, frames: 10);

    final lists = container.read(sectionListProvider);
    expect(lists[sport]?.value?.map((list) => list.id), ['l-1']);
    // Empty, and not loading forever.
    expect(lists[culture]?.value, isEmpty);
    await scaffold.drainToast(tester);
    expect(tester.takeException(), isNull);
  });
}
