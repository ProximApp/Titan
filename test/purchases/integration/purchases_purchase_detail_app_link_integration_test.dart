import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/main.dart';
import 'package:titan/purchases/router.dart';
import 'package:titan/purchases/ui/pages/history_page/history_page.dart';
import 'package:titan/purchases/ui/pages/main_page/main_page.dart';
import 'package:titan/purchases/ui/pages/purchase_page/purchase_page.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';

import '../../shared/app_scaffold.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'an AppLinks stream link opens the purchase and never falls back to feed',
    (tester) async {
      final container = scaffold.makeContainer();
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);

      PurchaseReturn purchase({
        required String variantId,
        required String name,
        required bool validated,
        String? description,
      }) => PurchaseReturn.empty().copyWith(
        productVariantId: variantId,
        product: AppModulesCdrSchemasCdrProductComplete.empty().copyWith(
          id: 'prod-$variantId',
          nameFr: name,
          descriptionFr: description,
        ),
        validated: validated,
      );

      when(() => scaffold.repository.cdrMePurchasesGet()).thenAnswer(
        (_) async => chopperListResponse<PurchaseReturn>([
          purchase(
            variantId: 'var-1',
            name: 'Consumption',
            validated: false,
            description: 'Two drinks',
          ),
          purchase(
            variantId: 'var-2',
            name: 'Other purchase',
            validated: true,
            description: 'Not this one',
          ),
        ]),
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

      final path = PurchasesRouter.purchaseDetailPath('var-1');
      links.add(
        Uri.parse(
          'fr.myecl.titan.dev://purchases/history/purchase/var-1',
        ),
      );
      await tester.pump();
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(find.byType(PurchaseDeepLinkPage), findsOneWidget);
      expect(find.byType(PurchasePage), findsOneWidget);
      expect(find.text('Consumption'), findsOneWidget);
      expect(find.text('Two drinks'), findsOneWidget);
      expect(find.text('Non validé'), findsOneWidget);
      expect(find.text('Other purchase'), findsNothing);
      expect(find.text('Aucune actualité disponible'), findsNothing);
      expect(find.byType(PurchasesMainPage), findsNothing);
      expect(find.byType(HistoryPage), findsNothing);
      expect(container.read(pathForwardingProvider).path, path);
      expect(container.read(pathForwardingProvider).preAuth, isTrue);
      verify(() => scaffold.repository.cdrMePurchasesGet()).called(1);
      expect(tester.takeException(), isNull);
      await scaffold.unmountApp(tester);
    },
  );
}
