import 'dart:async';
import 'dart:convert';

import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/main.dart';
import 'package:titan/ph/router.dart';
import 'package:titan/ph/ui/pages/main_page/main_page.dart';
import 'package:titan/ph/ui/pages/past_ph_selection_page/past_ph_selection_page.dart';
import 'package:titan/ph/ui/pages/view_ph/view_ph.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';
import 'package:pdfx/pdfx.dart';

import '../../shared/app_scaffold.dart';
import '../ph_fixtures.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'an AppLinks stream link opens the PH PDF and never falls back to feed',
    (tester) async {
      final container = scaffold.makeContainer(user: CoreUser.empty());
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);

      when(() => scaffold.repository.phGet()).thenAnswer(
        (_) async => chopperListResponse(<PaperComplete>[
          paperFixture('p1', 'Journal March', 2026, 3),
          paperFixture('p2', 'Journal April', 2026, 4),
        ]),
      );
      when(
        () => scaffold.repository.phPaperIdPdfGet(
          paperId: any(named: 'paperId'),
        ),
      ).thenAnswer(
        (_) async => chopper.Response<List<int>>(
          http.Response.bytes(utf8.encode('%PDF-1.4 fake'), 200),
          utf8.encode('%PDF-1.4 fake'),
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

      expect(find.text('Aucune actualité disponible'), findsOneWidget);
      expect(QR.currentPath, FeedRouter.root);

      final path = PhRouter.viewPhPath('p1');
      links.add(
        Uri.parse(
          'fr.myecl.titan.dev://ph/past_ph_selection/view_ph/p1',
        ),
      );
      await tester.pump();
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(find.byType(ViewPhPage), findsOneWidget);
      expect(find.byType(PdfView), findsOneWidget);
      expect(find.text('No PH yet in database'), findsNothing);
      expect(find.text('Aucune actualité disponible'), findsNothing);
      expect(find.byType(PhMainPage), findsNothing);
      expect(find.byType(PastPhSelectionPage), findsNothing);
      expect(container.read(pathForwardingProvider).path, path);
      expect(container.read(pathForwardingProvider).preAuth, isTrue);
      verify(() => scaffold.repository.phGet()).called(1);
      verifyNever(() => scaffold.repository.phAdminGet());
      verify(
        () => scaffold.repository.phPaperIdPdfGet(paperId: 'p1'),
      ).called(1);
      expect(tester.takeException(), isNull);
      await scaffold.unmountApp(tester);
    },
  );
}
