import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/main.dart';
import 'package:titan/phonebook/router.dart';
import 'package:titan/phonebook/ui/pages/main_page/main_page.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';

import '../../shared/app_scaffold.dart';
import '../phonebook_fixtures.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'an association app link opens the association detail by id',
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

      final path = PhonebookRouter.associationDetailPath('a-1');
      links.add(
        Uri.parse('fr.myecl.titan.dev://phonebook/association_detail/a-1'),
      );
      await tester.pump();
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(container.read(pathForwardingProvider).path, path);
      expect(container.read(pathForwardingProvider).preAuth, isTrue);
      expect(find.text('Robot Club'), findsOneWidget);
      expect(find.text('Other Club'), findsNothing);
      expect(find.textContaining('2026'), findsOneWidget);
      expect(find.text('We build robots'), findsOneWidget);
      expect(find.textContaining('Bolt - President'), findsOneWidget);
      expect(find.text('Aucune actualité disponible'), findsNothing);
      expect(find.byType(PhonebookMainPage), findsNothing);
      verify(
        () => scaffold.repository.phonebookAssociationsGet(),
      ).called(greaterThanOrEqualTo(1));
      verify(
        () => scaffold.repository
            .phonebookAssociationsAssociationIdMembersMandateYearGet(
              associationId: 'a-1',
              mandateYear: 2026,
            ),
      ).called(1);
      expect(tester.takeException(), isNull);
      await scaffold.unmountApp(tester);
    },
  );
}
