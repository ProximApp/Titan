import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tools/repository/repository.dart';

class OrderNotifier extends Notifier<OrderReturn> {
  @override
  OrderReturn build() {
    return OrderReturn.empty();
  }

  void setOrder(OrderReturn order) {
    state = order;
  }
}

final orderProvider = NotifierProvider<OrderNotifier, OrderReturn>(
  OrderNotifier.new,
);

final orderByIdProvider = FutureProvider.family<OrderReturn, String>((
  ref,
  orderId,
) async {
  final response = await ref
      .watch(repositoryProvider)
      .amapOrdersOrderIdGet(orderId: orderId);
  if (!response.isSuccessful || response.body == null) {
    throw StateError('AMAP order not found: $orderId');
  }
  return response.body!;
});
