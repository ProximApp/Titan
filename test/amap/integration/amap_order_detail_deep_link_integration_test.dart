import 'package:auto_size_text/auto_size_text.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/amap/router.dart';
import 'package:titan/amap/ui/components/order_ui.dart';
import 'package:titan/amap/ui/components/product_ui.dart';
import 'package:titan/amap/ui/pages/detail_page/detail_page.dart';
import 'package:titan/amap/ui/pages/main_page/main_page.dart';
import 'package:titan/generated/openapi.swagger.dart';

import '../../shared/app_scaffold.dart';
import '../amap_fixtures.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('deep link to /amap/detail_order/<id> opens that order', (
    tester,
  ) async {
    final container = scaffold.makeContainer(userId: 'user-1');
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);

    final honey = AppModulesAmapSchemasAmapProductComplete.empty().copyWith(
      id: 'p-1',
      name: 'Honey jar',
      category: 'Fruits',
      price: 350,
    );
    final jam = AppModulesAmapSchemasAmapProductComplete.empty().copyWith(
      id: 'p-2',
      name: 'Jam jar',
      category: 'Fruits',
      price: 150,
    );
    final order = OrderReturn.empty().copyWith(
      orderId: 'o-1',
      deliveryId: 'd-1',
      amount: 750,
      deliveryDate: DateTime(2100, 12, 31),
      user: CoreUserSimple.empty().copyWith(
        id: 'user-1',
        name: 'Doe',
        firstname: 'Jane',
      ),
      productsdetail: [
        ProductQuantity(quantity: 2, product: honey),
        ProductQuantity(quantity: 1, product: jam),
      ],
    );

    when(() => scaffold.repository.amapOrdersOrderIdGet(orderId: 'o-1'))
        .thenAnswer((_) async => chopperResponse(order));
    when(
      () => scaffold.repository.amapUsersUserIdOrdersGet(
        userId: any(named: 'userId'),
      ),
    ).thenAnswer((_) async => chopperListResponse([order]));
    when(
      () => scaffold.repository.amapUsersUserIdCashGet(
        userId: any(named: 'userId'),
      ),
    ).thenAnswer((_) async => chopperResponse(cash(420)));

    final path = AmapRouter.orderDetailPath('o-1');
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: path,
      pumpAndSettle: false,
    );
    await settle(tester, frames: 24);

    expect(QR.currentPath, path);
    expect(find.byType(OrderDetailDeepLinkPage), findsOneWidget);
    expect(find.byType(DetailPage), findsOneWidget);
    expect(find.byType(OrderUI), findsOneWidget);
    expect(find.byType(ProductCard), findsNWidgets(2));
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is AutoSizeText &&
            (widget.data?.contains('Honey jar') ?? false),
      ),
      findsOneWidget,
    );
    expect(
      find.byWidgetPredicate(
        (widget) =>
            widget is AutoSizeText &&
            (widget.data?.contains('Quantity : 2') ?? false),
      ),
      findsOneWidget,
    );
    expect(find.textContaining('products'), findsWidgets);
    expect(find.byType(AmapMainPage), findsNothing);
    verify(() => scaffold.repository.amapOrdersOrderIdGet(orderId: 'o-1'))
        .called(1);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'deep link to /amap/detail_order/<missing> shows the error state',
    (tester) async {
      final container = scaffold.makeContainer(
        userId: 'user-1',
        retry: (count, error) => null,
      );
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);

      when(() => scaffold.repository.amapOrdersOrderIdGet(orderId: 'o-missing'))
          .thenAnswer((_) async => chopperError<OrderReturn>(404));

      final path = AmapRouter.orderDetailPath('o-missing');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(find.byType(OrderDetailDeepLinkPage), findsOneWidget);
      expect(find.text('Error'), findsOneWidget);
      expect(find.byType(DetailPage), findsNothing);
      expect(find.byType(OrderUI), findsNothing);
      expect(find.byType(AmapMainPage), findsNothing);
      verify(
        () => scaffold.repository.amapOrdersOrderIdGet(orderId: 'o-missing'),
      ).called(1);
      expect(tester.takeException(), isNull);
    },
  );
}
