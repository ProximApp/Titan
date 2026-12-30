import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tools/providers/single_notifier.dart';
import 'package:titan/tools/repository/repository.dart';

class PurchaseNotifier extends SingleNotifier<PurchaseReturn> {
  @override
  AsyncValue<PurchaseReturn> build() {
    return const AsyncValue.loading();
  }

  void setPurchase(PurchaseReturn i) {
    state = AsyncValue.data(i);
  }
}

final purchaseProvider =
    NotifierProvider<PurchaseNotifier, AsyncValue<PurchaseReturn>>(
      PurchaseNotifier.new,
    );

final purchaseByIdProvider = FutureProvider.family<PurchaseReturn, String>((
  ref,
  purchaseId,
) async {
  final response = await ref.watch(repositoryProvider).cdrMePurchasesGet();
  if (!response.isSuccessful || response.body == null) {
    throw StateError('Purchase not found: $purchaseId');
  }
  for (final purchase in response.body!) {
    if (purchase.productVariantId == purchaseId ||
        purchase.product.id == purchaseId) {
      return purchase;
    }
  }
  throw StateError('Purchase not found: $purchaseId');
});
