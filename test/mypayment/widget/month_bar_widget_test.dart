import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:titan/generated/openapi.enums.swagger.dart' as enums;
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/mypayment/providers/my_history_provider.dart';
import 'package:titan/mypayment/ui/pages/stats_page/month_bar.dart';
import 'package:titan/tools/providers/locale_notifier.dart';

import '../../shared/app_scaffold.dart';
import '../mypayment_fixtures.dart';

/// The stats page's month header: it folds the month's confirmed history into
/// one signed total, credits minus debits, plus the state where the history has
/// not resolved yet.
void main() {
  late IntegrationScaffold scaffold;
  final month = DateTime(2026, 10, 1);

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  History history({
    required String id,
    enums.HistoryType type = enums.HistoryType.requestTransfer,
    enums.HistoryDirection direction = enums.HistoryDirection.credited,
    enums.TransactionStatus status = enums.TransactionStatus.confirmed,
    int total = 1000,
    DateTime? creation,
  }) => History.empty().copyWith(
    id: id,
    type: type,
    status: status,
    direction: direction,
    total: total,
    creation: creation ?? DateTime(2026, 10, 5),
  );

  ProviderContainer containerWithHistory(List<History> histories) {
    final container = ProviderContainer(
      overrides: [
        myHistoryProvider.overrideWith(() => FakeHistoryNotifier(histories)),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  testWidgets('a positive month prints a signed total', (tester) async {
    final container = containerWithHistory([history(id: 'h1', total: 300)]);

    await scaffold.pumpWidgetApp(
      tester,
      MonthBar(currentMonth: month),
      container,
      locale: const Locale('en', 'US'),
      appFonts: true,
    );

    // The header carries the month's name in the app's own locale (the
    // provider's, not the widget test's) and the plus sign the total earns.
    final monthLabel = DateFormat.yMMMM(
      container.read(localeProvider).toString(),
    ).format(month);
    expect(find.textContaining(monthLabel), findsOneWidget);
    expect(find.textContaining('+'), findsOneWidget);
    expect(find.textContaining('ʍ'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a refund gives back a part of the spending', (tester) async {
    final container = containerWithHistory([
      history(
        id: 'h1',
        type: enums.HistoryType.directTransaction,
        direction: enums.HistoryDirection.debited,
        total: 500,
      ),
      // A refunded purchase keeps its own line, and the money that came back
      // is another one, which the API sends without a `refund`.
      history(
        id: 'h2',
        type: enums.HistoryType.requestTransaction,
        direction: enums.HistoryDirection.debited,
        status: enums.TransactionStatus.refunded,
        total: 1000,
      ),
      history(id: 'h3', type: enums.HistoryType.refund, total: 200),
      // Ignored: neither confirmed nor refunded.
      history(id: 'h4', status: enums.TransactionStatus.pending, total: 99999),
      // Ignored: another month.
      history(id: 'h5', creation: DateTime(2026, 9, 5), total: 99999),
    ]);

    await scaffold.pumpWidgetApp(
      tester,
      MonthBar(currentMonth: month),
      container,
      locale: const Locale('en', 'US'),
      appFonts: true,
    );

    final formatter = NumberFormat.currency(
      locale: container.read(localeProvider).toString(),
      symbol: 'ʍ',
    );
    expect(find.textContaining(formatter.format(-13)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an unresolved history totals zero', (tester) async {
    // No override: the real notifier starts loading and its backend call is
    // left unstubbed, so the header takes the orElse arm.
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);

    await scaffold.pumpWidgetApp(
      tester,
      MonthBar(currentMonth: month),
      container,
      locale: const Locale('en', 'US'),
      appFonts: true,
    );

    expect(find.textContaining('ʍ'), findsOneWidget);
    expect(find.textContaining('+'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
