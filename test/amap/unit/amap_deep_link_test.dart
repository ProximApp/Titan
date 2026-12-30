import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:titan/amap/providers/order_provider.dart';
import 'package:titan/amap/router.dart';

import '../../shared/repository_test_support.dart';
import '../amap_fixtures.dart';

void main() {
  test('orderDetailPath builds the encoded order deep link', () {
    expect(AmapRouter.orderDetailPath('o-1'), '/amap/detail_order/o-1');
    expect(
      AmapRouter.orderDetailPath('order with space'),
      '/amap/detail_order/order%20with%20space',
    );
  });

  test('orderByIdProvider loads the order by id', () async {
    final repository = MockOpenapi();
    when(() => repository.amapOrdersOrderIdGet(orderId: any(named: 'orderId')))
        .thenAnswer((_) async => chopperResponse(order('o-1', 'd-1', 750)));
    final container = makeRepositoryContainer(repository: repository);
    addTearDown(container.dispose);

    final result = await container.read(orderByIdProvider('o-1').future);

    expect(result.orderId, 'o-1');
    expect(result.amount, 750);
    verify(() => repository.amapOrdersOrderIdGet(orderId: 'o-1')).called(1);
  });

  test('orderByIdProvider fails when the order is not available', () async {
    final repository = MockOpenapi();
    when(() => repository.amapOrdersOrderIdGet(orderId: any(named: 'orderId')))
        .thenAnswer((_) async => chopperError(404));
    final container = makeRepositoryContainer(repository: repository);
    addTearDown(container.dispose);

    await expectLater(
      container.read(orderByIdProvider('missing').future),
      throwsA(isA<StateError>()),
    );
  });
}
