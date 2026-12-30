import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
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
    'a member app link opens the member detail by id',
    (tester) async {
      final container = scaffold.makeContainer();
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      stubAssociationAndProfilePictures(scaffold);
      when(() => scaffold.repository.phonebookAssociationsGet()).thenAnswer(
        (_) async => chopperListResponse([association('a-1', 'Robot Club')]),
      );
      when(
        () => scaffold.repository.phonebookMemberUserIdGet(userId: 'u-1'),
      ).thenAnswer(
        (_) async => chopperResponse(
          member('u-1', 'Bolt', 'Ada', 'Lovelace').copyWith(promo: 26),
        ),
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

      final path = PhonebookRouter.memberDetailPath('u-1');
      links.add(Uri.parse('fr.myecl.titan.dev://phonebook/member_detail/u-1'));
      await tester.pump();
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(container.read(pathForwardingProvider).path, path);
      expect(container.read(pathForwardingProvider).preAuth, isTrue);
      expect(find.text('Bolt'), findsOneWidget);
      expect(find.textContaining('Ada Lovelace'), findsOneWidget);
      expect(find.text('u-1@myem.fr'), findsOneWidget);
      expect(find.text('Promotion 2026'), findsOneWidget);
      expect(find.textContaining('Robot Club - President'), findsOneWidget);
      expect(find.text('Aucune actualité disponible'), findsNothing);
      expect(find.byType(PhonebookMainPage), findsNothing);
      verify(
        () => scaffold.repository.phonebookMemberUserIdGet(userId: 'u-1'),
      ).called(1);
      expect(tester.takeException(), isNull);
      await scaffold.unmountApp(tester);
    },
  );
}
