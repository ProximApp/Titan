import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/phonebook/router.dart';
import 'package:titan/phonebook/ui/pages/main_page/main_page.dart';

import '../../shared/app_scaffold.dart';
import '../phonebook_fixtures.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'deep link to /phonebook/member_detail/<id> loads the member by id',
    (tester) async {
      final container = scaffold.makeContainer();
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      stubAssociationAndProfilePictures(scaffold);
      when(() => scaffold.repository.phonebookAssociationsGet()).thenAnswer(
        (_) async => chopperListResponse([association('a-1', 'Robot Club')]),
      );
      when(() => scaffold.repository.phonebookMemberUserIdGet(userId: 'u-1'))
          .thenAnswer(
            (_) async => chopperResponse(
              member('u-1', 'Bolt', 'Ada', 'Lovelace').copyWith(promo: 26),
            ),
          );

      final path = PhonebookRouter.memberDetailPath('u-1');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(find.text('Bolt'), findsOneWidget);
      expect(find.textContaining('Ada Lovelace'), findsOneWidget);
      expect(find.text('u-1@myem.fr'), findsOneWidget);
      expect(find.text('Promotion 2026'), findsOneWidget);
      expect(find.textContaining('Robot Club - President'), findsOneWidget);
      expect(find.byType(PhonebookMainPage), findsNothing);
      verify(() => scaffold.repository.phonebookMemberUserIdGet(userId: 'u-1'))
          .called(1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'deep link to /phonebook/member_detail/<missing> shows the error state',
    (tester) async {
      final container = scaffold.makeContainer(retry: (count, error) => null);
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      when(
        () => scaffold.repository.phonebookMemberUserIdGet(userId: 'missing'),
      ).thenAnswer((_) async => chopperError<MemberComplete>(404));

      final path = PhonebookRouter.memberDetailPath('missing');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(find.text('No member selected'), findsOneWidget);
      expect(find.text('Ada Lovelace'), findsNothing);
      expect(find.byType(PhonebookMainPage), findsNothing);
      verify(
        () => scaffold.repository.phonebookMemberUserIdGet(userId: 'missing'),
      ).called(1);
      expect(tester.takeException(), isNull);
    },
  );
}
