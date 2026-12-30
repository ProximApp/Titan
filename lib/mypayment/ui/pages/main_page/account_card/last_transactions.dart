import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.enums.swagger.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/mypayment/providers/my_history_provider.dart';
import 'package:titan/mypayment/providers/should_display_tos_dialog.dart';
import 'package:titan/mypayment/providers/tos_provider.dart';
import 'package:titan/mypayment/ui/pages/main_page/account_card/day_divider.dart';
import 'package:titan/mypayment/ui/components/transaction_card.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:titan/tools/ui/styleguide/button.dart';
import 'package:timeago/timeago.dart' as timeago;

class LastTransactions extends ConsumerWidget {
  final double maxHeight;
  const LastTransactions({required this.maxHeight, super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final history = ref.watch(myHistoryProvider);
    final needsToAcceptTos = ref
        .watch(tosProvider)
        .maybeWhen(
          data: (tos) => tos.acceptedTosVersion != tos.latestTosVersion,
          orElse: () => false,
        );
    return SizedBox(
      height: maxHeight,
      child: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 25),
            if (needsToAcceptTos)
              Padding(
                padding: const EdgeInsets.fromLTRB(30, 0, 30, 25),
                child: Column(
                  children: [
                    Text(
                      AppLocalizations.of(context)!.paiementTosNeeded,
                      style: const TextStyle(color: Color(0xff204550)),
                    ),
                    const SizedBox(height: 10),
                    Button.secondary(
                      text: AppLocalizations.of(context)!.paiementReadTos,
                      fontSize: 16,
                      onPressed: () => ref
                          .read(shouldDisplayTosDialogProvider.notifier)
                          .update(true),
                    ),
                  ],
                ),
              ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 30),
              alignment: Alignment.centerLeft,
              child: Text(
                AppLocalizations.of(context)!.paiementLastTransactions,
                style: const TextStyle(
                  color: Color(0xff204550),
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 15),
            AsyncChild(
              value: history,
              builder: (context, history) {
                final Map<String, List<History>> groupedByDay = {};
                final Map<String, DateTime> stringDate = {};
                for (var transaction in history.where(
                  (h) => h.status != TransactionStatus.pending,
                )) {
                  final date = transaction.creation;
                  final day = timeago.format(date, locale: 'fr_short');
                  if (groupedByDay[day] == null) {
                    groupedByDay[day] = [];
                    stringDate[day] = date;
                  }
                  groupedByDay[day]!.add(transaction);
                }
                if (groupedByDay.isEmpty) {
                  return Text(
                    AppLocalizations.of(context)!.paiementNoTransaction,
                  );
                }
                final sortedByDayKeys = stringDate.keys.toList()
                  ..sort((a, b) => stringDate[b]!.compareTo(stringDate[a]!));
                final sortedByDay = {
                  for (var key in sortedByDayKeys) key: groupedByDay[key],
                };
                return SingleChildScrollView(
                  physics: BouncingScrollPhysics(),
                  child: Column(
                    children: sortedByDay
                        .map((day, transactions) {
                          final dateOrderedTransactions = transactions!
                            ..sort((a, b) => b.creation.compareTo(a.creation));
                          return MapEntry(
                            day,
                            Column(
                              children: [
                                DayDivider(date: day),
                                for (var transaction in dateOrderedTransactions)
                                  TransactionCard(transaction: transaction),
                              ],
                            ),
                          );
                        })
                        .values
                        .toList(),
                  ),
                );
              },
              errorBuilder: (error, stack) => Center(
                child: Text(
                  AppLocalizations.of(context)!.paiementGetTransactionsError,
                  style: TextStyle(color: Colors.red),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
