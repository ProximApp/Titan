import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/amap/providers/order_provider.dart';
import 'package:titan/amap/ui/amap.dart';
import 'package:titan/amap/ui/components/order_ui.dart';
import 'package:titan/amap/ui/components/product_ui.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:titan/tools/ui/widgets/align_left_text.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:qlevar_router/qlevar_router.dart';

class DetailPage extends HookConsumerWidget {
  const DetailPage({super.key, this.order});

  final OrderReturn? order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final OrderReturn resolvedOrder = order ?? ref.watch(orderProvider);
    return AmapTemplate(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(30.0),
              child: Column(
                children: [
                  const SizedBox(height: 60),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: Colors.grey.shade50,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withValues(alpha: 0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 50),
                        AlignLeftText(
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          AppLocalizations.of(context)!.amapProducts,
                          fontSize: 25,
                        ),
                        const SizedBox(height: 10),
                        if (resolvedOrder.productsdetail.isNotEmpty)
                          Wrap(
                            children: resolvedOrder.productsdetail
                                .map(
                                  (product) => ProductCard(
                                    product: product.product,
                                    quantity: product.quantity,
                                    showButton: false,
                                  ),
                                )
                                .toList(),
                          ),
                        const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Center(
                child: OrderUI(
                  order: resolvedOrder,
                  showButton: false,
                  isDetail: true,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class OrderDetailDeepLinkPage extends HookConsumerWidget {
  const OrderDetailDeepLinkPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final orderId = QR.params['orderId']?.toString() ?? '';
    final order = ref.watch(orderByIdProvider(orderId));

    return AsyncChild<OrderReturn>(
      value: order,
      builder: (context, value) => DetailPage(order: value),
      errorBuilder: (error, stack) => AmapTemplate(
        child: Center(child: Text(AppLocalizations.of(context)!.amapError)),
      ),
    );
  }
}
