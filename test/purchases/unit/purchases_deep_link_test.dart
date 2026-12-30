import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/purchases/providers/purchase_provider.dart';
import 'package:titan/purchases/router.dart';

import '../../shared/repository_test_support.dart';

PurchaseReturn purchaseFixture({
  String productVariantId = 'var-1',
  String productId = 'prod-1',
  String productName = 'Demo',
}) => PurchaseReturn.empty().copyWith(
  productVariantId: productVariantId,
  product: AppModulesCdrSchemasCdrProductComplete.empty().copyWith(
    id: productId,
    nameFr: productName,
  ),
);

void main() {
  test('purchaseDetailPath builds the encoded purchase deep link', () {
    expect(
      PurchasesRouter.purchaseDetailPath('var-1'),
      '/purchases/history/purchase/var-1',
    );
    expect(
      PurchasesRouter.purchaseDetailPath('purchase with space'),
      '/purchases/history/purchase/purchase%20with%20space',
    );
  });

  test('purchaseByIdProvider loads the purchase by variant id', () async {
    final repository = MockOpenapi();
    when(() => repository.cdrMePurchasesGet()).thenAnswer(
      (_) async => chopperListResponse([
        purchaseFixture(productVariantId: 'var-1', productName: 'Demo'),
        purchaseFixture(productVariantId: 'var-2', productName: 'Other'),
      ]),
    );
    final container = makeRepositoryContainer(repository: repository);
    addTearDown(container.dispose);

    final result = await container.read(purchaseByIdProvider('var-2').future);

    expect(result.productVariantId, 'var-2');
    expect(result.product.nameFr, 'Other');
    verify(() => repository.cdrMePurchasesGet()).called(1);
  });

  test('purchaseByIdProvider also matches the product id', () async {
    final repository = MockOpenapi();
    when(() => repository.cdrMePurchasesGet()).thenAnswer(
      (_) async => chopperListResponse([
        purchaseFixture(productVariantId: 'var-1', productId: 'prod-1'),
      ]),
    );
    final container = makeRepositoryContainer(repository: repository);
    addTearDown(container.dispose);

    final result = await container.read(purchaseByIdProvider('prod-1').future);

    expect(result.product.id, 'prod-1');
  });

  test('purchaseByIdProvider fails when the purchase is missing', () async {
    final repository = MockOpenapi();
    when(() => repository.cdrMePurchasesGet()).thenAnswer(
      (_) async =>
          chopperListResponse([purchaseFixture(productVariantId: 'var-1')]),
    );
    final container = makeRepositoryContainer(repository: repository);
    addTearDown(container.dispose);

    await expectLater(
      container.read(purchaseByIdProvider('missing').future),
      throwsA(isA<StateError>()),
    );
  });
}
