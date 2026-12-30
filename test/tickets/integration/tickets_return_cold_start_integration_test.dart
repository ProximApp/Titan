import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/main.dart';
import 'package:titan/tickets/router.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';
import 'package:titan/version/providers/version_verifier_provider.dart';

import '../../shared/app_scaffold.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'a cold-start tickets return link opens tickets and keeps its query',
    (tester) async {
      final container = scaffold.makeContainer(
        holdVersionVerifier: true,
        seedAsyncUser: true,
        user: CoreUser.empty().copyWith(id: 'me'),
      );
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      when(() => scaffold.repository.ticketsUserMeTicketsGet()).thenAnswer(
        (_) async =>
            chopperResponse(<AppCoreTicketsSchemasTicketsTicketComplete>[]),
      );
      final links = StreamController<Uri?>();
      addTearDown(links.close);
      links.add(Uri.parse('fr.myecl.titan.dev://tickets?code=succeeded'));

      tester.binding.platformDispatcher.defaultRouteNameTestValue =
          '/?code=succeeded';
      addTearDown(
        tester.binding.platformDispatcher.clearDefaultRouteNameTestValue,
      );

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MyApp(appLinksStream: links.stream),
        ),
      );
      await settle(tester, frames: 20);

      container.read(versionVerifierProvider.notifier).state =
          AsyncValue.data(
            CoreInformation(
              ready: true,
              version: '1.0.0',
              minimalTitanVersionCode: 1,
            ),
          );
      await settle(tester, frames: 30);

      expect(QR.currentPath, TicketsRouter.root);
      expect(find.text('Billets'), findsOneWidget);
      expect(find.text('Aucune actualité disponible'), findsNothing);
      expect(find.text('Billet réservé !'), findsOneWidget);
      expect(container.read(pathForwardingProvider).path, TicketsRouter.root);
      expect(container.read(pathForwardingProvider).preAuth, isTrue);
      expect(FeedRouter.root, '/feed');
      await tester.pump(const Duration(seconds: 3));
      await scaffold.unmountApp(tester);
    },
  );
}
