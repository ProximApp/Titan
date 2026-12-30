import 'package:auto_size_text/auto_size_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/tools/ui/heroicons.dart';
import 'package:intl/intl.dart';
import 'package:titan/generated/openapi.enums.swagger.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/tools/providers/locale_notifier.dart';

class SummaryCard extends ConsumerWidget {
  final List<History> history;
  const SummaryCard({super.key, required this.history});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeProvider);
    int total = 0;
    int numberTransactions = 0;

    for (final transaction in history) {
      // Only money that actually moved counts.
      if (transaction.status == TransactionStatus.canceled ||
          transaction.status == TransactionStatus.pending ||
          transaction.type == HistoryType.swaggerGeneratedUnknown) {
        continue;
      }
      // The type does not say which way the money went: a direct transaction is
      // a sale here, while it is an expense in the payer's own history.
      switch (transaction.direction) {
        case HistoryDirection.credited:
          total += transaction.total;
          break;
        case HistoryDirection.debited:
          total -= transaction.total;
          break;
        case HistoryDirection.swaggerGeneratedUnknown:
          continue;
      }
      if (transaction.type == HistoryType.directTransaction ||
          transaction.type == HistoryType.requestTransaction) {
        numberTransactions++;
      }
    }

    if (numberTransactions == 0) {
      return const SizedBox();
    }

    final mean = total / numberTransactions;

    final formatter = NumberFormat.currency(
      locale: locale.toString(),
      symbol: "ʍ",
    );
    return Container(
      height: 75,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      width: MediaQuery.of(context).size.width,
      child: Row(
        children: [
          const CircleAvatar(
            radius: 27,
            backgroundColor: Color(0xff017f80),
            child: HeroIcon(
              HeroIcons.listBullet,
              color: Colors.white,
              size: 25,
            ),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    AutoSizeText(
                      AppLocalizations.of(context)!.paiementTotalDuringPeriod,
                      maxLines: 2,
                      style: TextStyle(color: Color(0xff204550), fontSize: 14),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  "${AppLocalizations.of(context)!.paiementMean} ${formatter.format(mean / 100)} / ${AppLocalizations.of(context)!.paiementTransaction}",
                  style: const TextStyle(
                    color: Color(0xff204550),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(
            formatter.format(total / 100),
            style: TextStyle(
              color: const Color(0xff204550),
              fontSize: 18,
              fontWeight: FontWeight.bold,
              decorationColor: const Color(0xff204550).withValues(alpha: 0.8),
              decorationThickness: 2.85,
            ),
          ),
        ],
      ),
    );
  }
}
