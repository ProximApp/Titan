import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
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
    'deep link to /phonebook/association_detail/<id> loads the association by id',
    (tester) async {
      final container = scaffold.makeContainer();
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      stubAssociationAndProfilePictures(scaffold);
      when(() => scaffold.repository.phonebookAssociationsGet()).thenAnswer(
        (_) async => chopperListResponse([
          association('a-1', 'Robot Club'),
          association('a-2', 'Other Club'),
        ]),
      );
      when(
        () => scaffold.repository
            .phonebookAssociationsAssociationIdMembersMandateYearGet(
              associationId: 'a-1',
              mandateYear: 2026,
            ),
      ).thenAnswer(
        (_) async =>
            chopperListResponse([member('u-1', 'Bolt', 'Ada', 'Lovelace')]),
      );

      final path = PhonebookRouter.associationDetailPath('a-1');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(find.text('Robot Club'), findsOneWidget);
      expect(find.text('Other Club'), findsNothing);
      expect(find.textContaining('2026 term'), findsOneWidget);
      expect(find.text('We build robots'), findsOneWidget);
      expect(find.textContaining('Bolt - President'), findsOneWidget);
      expect(find.byType(PhonebookMainPage), findsNothing);
      verify(() => scaffold.repository.phonebookAssociationsGet())
          .called(greaterThanOrEqualTo(1));
      verify(
        () => scaffold.repository
            .phonebookAssociationsAssociationIdMembersMandateYearGet(
              associationId: 'a-1',
              mandateYear: 2026,
            ),
      ).called(1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'deep link to /phonebook/association_detail/<missing> shows the error state',
    (tester) async {
      final container = scaffold.makeContainer(retry: (count, error) => null);
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      when(() => scaffold.repository.phonebookAssociationsGet()).thenAnswer(
        (_) async => chopperListResponse([association('a-1', 'Robot Club')]),
      );

      final path = PhonebookRouter.associationDetailPath('missing');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(find.text('Error loading association'), findsOneWidget);
      expect(find.text('Robot Club'), findsNothing);
      expect(find.byType(PhonebookMainPage), findsNothing);
      verify(() => scaffold.repository.phonebookAssociationsGet())
          .called(greaterThanOrEqualTo(1));
      expect(tester.takeException(), isNull);
    },
  );
}
