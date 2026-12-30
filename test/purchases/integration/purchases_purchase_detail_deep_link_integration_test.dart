import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/purchases/router.dart';
import 'package:titan/purchases/ui/pages/history_page/history_page.dart';
import 'package:titan/purchases/ui/pages/main_page/main_page.dart';
import 'package:titan/purchases/ui/pages/purchase_page/purchase_page.dart';

import '../../shared/app_scaffold.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'deep link to /purchases/history/purchase/<id> opens that purchase',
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

      final path = PurchasesRouter.purchaseDetailPath('var-1');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(find.byType(PurchaseDeepLinkPage), findsOneWidget);
      expect(find.byType(PurchasePage), findsOneWidget);
      expect(find.text('Consumption'), findsOneWidget);
      expect(find.text('Two drinks'), findsOneWidget);
      expect(find.text('Not validated'), findsOneWidget);
      expect(find.text('Other purchase'), findsNothing);
      expect(find.byType(PurchasesMainPage), findsNothing);
      expect(find.byType(HistoryPage), findsNothing);
      verify(() => scaffold.repository.cdrMePurchasesGet()).called(1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'deep link to /purchases/history/purchase/<missing> shows the error state',
    (tester) async {
      final container = scaffold.makeContainer(retry: (count, error) => null);
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      when(() => scaffold.repository.cdrMePurchasesGet()).thenAnswer(
        (_) async => chopperListResponse<PurchaseReturn>([
          PurchaseReturn.empty().copyWith(
            productVariantId: 'var-other',
            product: AppModulesCdrSchemasCdrProductComplete.empty().copyWith(
              id: 'prod-other',
              nameFr: 'Other purchase',
            ),
          ),
        ]),
      );

      final path = PurchasesRouter.purchaseDetailPath('missing');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(find.byType(PurchaseDeepLinkPage), findsOneWidget);
      expect(find.text('No purchases found'), findsOneWidget);
      expect(find.byType(PurchasePage), findsNothing);
      expect(find.text('Other purchase'), findsNothing);
      expect(find.byType(PurchasesMainPage), findsNothing);
      expect(find.byType(HistoryPage), findsNothing);
      verify(() => scaffold.repository.cdrMePurchasesGet()).called(1);
      expect(tester.takeException(), isNull);
    },
  );
}
