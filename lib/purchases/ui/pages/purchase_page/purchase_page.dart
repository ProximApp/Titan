import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/purchases/providers/purchase_provider.dart';
import 'package:titan/purchases/ui/purchases.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:titan/tools/ui/layouts/refresher.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:qlevar_router/qlevar_router.dart';

class PurchasePage extends HookConsumerWidget {
  const PurchasePage({super.key, this.purchase});

  final PurchaseReturn? purchase;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchase = this.purchase != null
        ? AsyncValue.data(this.purchase!)
        : ref.watch(purchaseProvider);

    return PurchasesTemplate(
      child: Refresher(
        controller: ScrollController(),
        onRefresh: () async {},
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 30),
          child: AsyncChild(
            value: purchase,
            builder: (context, data) {
              return Column(
                children: [
                  const SizedBox(height: 20),
                  Text(
                    data.product.nameFr,
                    style: const TextStyle(fontSize: 40, color: Colors.black),
                  ),
                  ...!data.validated
                      ? [
                          const SizedBox(height: 10),
                          Text(
                            AppLocalizations.of(context)!.purchasesNotPaid,
                            style: const TextStyle(
                              fontSize: 20,
                              color: Colors.red,
                            ),
                          ),
                        ]
                      : [],
                  const SizedBox(height: 10),
                  Text(
                    data.product.descriptionFr ?? "",
                    style: const TextStyle(fontSize: 15, color: Colors.black),
                  ),
                  const SizedBox(height: 10),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class PurchaseDeepLinkPage extends HookConsumerWidget {
  const PurchaseDeepLinkPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final purchaseId = QR.params['purchaseId']?.toString() ?? '';
    final purchase = ref.watch(purchaseByIdProvider(purchaseId));

    return AsyncChild<PurchaseReturn>(
      value: purchase,
      builder: (context, value) => PurchasePage(purchase: value),
      errorBuilder: (error, stack) => PurchasesTemplate(
        child: Center(
          child: Text(AppLocalizations.of(context)!.purchasesNoPurchasesFound),
        ),
      ),
    );
  }
}
