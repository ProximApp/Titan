import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.enums.swagger.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/mypayment/providers/refund_amount_provider.dart';
import 'package:titan/mypayment/providers/selected_store_provider.dart';
import 'package:titan/mypayment/ui/components/transaction_card.dart';
import 'package:titan/mypayment/ui/pages/store_stats_page/refund_page.dart';
import 'package:titan/navigation/providers/navbar_visibility_provider.dart';

class StoreTransactionsDetail extends ConsumerWidget {
  final List<History> history;
  const StoreTransactionsDetail({super.key, required this.history});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selectedStore = ref.watch(selectedStoreProvider);
    final refundAmountNotifier = ref.watch(refundAmountProvider.notifier);
    final navbarVisibilityNotifier = ref.read(
      navbarVisibilityProvider.notifier,
    );

    void showCancelModal(History history) {
      navbarVisibilityNotifier.hide();
      showModalBottomSheet(
        context: context,
        backgroundColor: Colors.transparent,
        scrollControlDisabledMaxHeightRatio:
            (1 - 80 / MediaQuery.of(context).size.height),
        builder: (context) => ReFundPage(history: history),
      ).then((_) {
        refundAmountNotifier.setRefundAmount("");
        navbarVisibilityNotifier.show();
      });
    }

    history.sort((a, b) => b.creation.compareTo(a.creation));

    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      child: Column(
        children: history
            .map(
              (t) => TransactionCard(
                transaction: t,
                onTap: () => {
                  if (selectedStore.canCancel &&
                      t.status == TransactionStatus.confirmed &&
                      t.type == HistoryType.requestTransaction)
                    {showCancelModal(t)},
                },
                storeView: true,
              ),
            )
            .toList(),
      ),
    );
  }
}
