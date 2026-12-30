import 'dart:convert';

import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/ph/router.dart';
import 'package:titan/ph/ui/pages/main_page/main_page.dart';
import 'package:titan/ph/ui/pages/past_ph_selection_page/past_ph_selection_page.dart';
import 'package:titan/ph/ui/pages/view_ph/view_ph.dart';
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
    'deep link to /ph/past_ph_selection/view_ph/<id> opens that PDF',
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
        () =>
            scaffold.repository.phPaperIdPdfGet(paperId: any(named: 'paperId')),
      ).thenAnswer(
        (_) async => chopper.Response<List<int>>(
          http.Response.bytes(utf8.encode('%PDF-1.4 fake'), 200),
          utf8.encode('%PDF-1.4 fake'),
        ),
      );

      final path = PhRouter.viewPhPath('p1');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(find.byType(ViewPhPage), findsOneWidget);
      expect(find.byType(PdfView), findsOneWidget);
      expect(find.text('No PH yet in database'), findsNothing);
      expect(find.byType(PhMainPage), findsNothing);
      expect(find.byType(PastPhSelectionPage), findsNothing);
      verify(() => scaffold.repository.phGet()).called(1);
      verifyNever(() => scaffold.repository.phAdminGet());
      verify(() => scaffold.repository.phPaperIdPdfGet(paperId: 'p1'))
          .called(1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'deep link to /ph/past_ph_selection/view_ph/<missing> shows the error state',
    (tester) async {
      final container = scaffold.makeContainer(
        user: CoreUser.empty(),
        retry: (count, error) => null,
      );
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      when(() => scaffold.repository.phGet())
          .thenAnswer((_) async => chopperListResponse(<PaperComplete>[]));

      final path = PhRouter.viewPhPath('missing');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(find.byType(ViewPhDeepLinkPage), findsOneWidget);
      expect(find.text('No PH yet in database'), findsOneWidget);
      expect(find.byType(ViewPhPage), findsNothing);
      expect(find.byType(PdfView), findsNothing);
      expect(find.byType(PhMainPage), findsNothing);
      expect(find.byType(PastPhSelectionPage), findsNothing);
      verify(() => scaffold.repository.phGet()).called(1);
      verifyNever(() => scaffold.repository.phAdminGet());
      expect(tester.takeException(), isNull);
    },
  );
}
