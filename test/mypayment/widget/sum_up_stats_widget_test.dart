import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/mypayment/providers/my_history_provider.dart';
import 'package:titan/mypayment/ui/pages/stats_page/month_bar.dart';
import 'package:titan/mypayment/ui/pages/stats_page/sum_up_card.dart';
import 'package:titan/mypayment/ui/pages/stats_page/sum_up_chart.dart';
import 'package:titan/tools/providers/locale_notifier.dart';
import 'package:titan/tools/repository/repository.dart';

import '../../shared/app_scaffold.dart';
import '../mypayment_fixtures.dart';

import 'package:titan/mypayment/ui/pages/stats_page/description_shape.dart';

/// Widget-level coverage for the stats-page summary: `SumUpCard` (the
/// pinned bubble with its one-line title) and `SumUpChart` (the monthly
/// received/spent split fed by the wallet history).
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  /// Bounded pumps: the pie chart animates, so pumpAndSettle would hang.
  Future<void> pumpFrames(WidgetTester tester) async {
    await settle(tester, frames: 12);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump(const Duration(seconds: 1));
  }

  History history({
    required TransactionStatus status,
    required HistoryType type,
    required DateTime creation,
    required int total,
    HistoryDirection direction = HistoryDirection.credited,
    String name = 'Caisse',
  }) => History.empty().copyWith(
    id: 'h-$total-$name',
    status: status,
    type: type,
    direction: direction,
    creation: creation,
    total: total,
    otherWalletName: name,
  );

  ProviderContainer containerWith(List<History> histories) {
    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(scaffold.repository),
        myHistoryProvider.overrideWith(() => FakeHistoryNotifier(histories)),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  testWidgets('SumUpCard renders and keeps a long title on one line', (
    tester,
  ) async {
    final container = containerWith(const []);
    await scaffold.pumpWidgetApp(
      tester,
      const Row(
        children: [
          SumUpCard(
            title: 'Buvette',
            amount: '12.34 ʍ',
            color: Colors.teal,
            darkColor: Colors.black,
            shadowColor: Colors.black26,
          ),
          SumUpCard(
            title: 'An association title that is far too long to ever fit',
            amount: '0.00 ʍ',
            color: Colors.teal,
            darkColor: Colors.black,
            shadowColor: Colors.black26,
          ),
        ],
      ),
      container,
    );

    expect(find.text('Buvette'), findsOneWidget);
    expect(find.text('12.34 ʍ'), findsOneWidget);
    expect(find.textContaining('far too long'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the chart splits the confirmed month into received and spent', (
    tester,
  ) async {
    final now = DateTime.now();
    final container = containerWith([
      // Received: a direct top-up plus a requested transfer.
      history(
        status: TransactionStatus.confirmed,
        type: HistoryType.directTransfer,
        creation: now,
        total: 1500,
        name: 'ignored',
      ),
      history(
        status: TransactionStatus.refunded,
        type: HistoryType.requestTransfer,
        creation: now,
        total: 500,
        name: 'Sam',
      ),
      // Spent in the current month.
      history(
        status: TransactionStatus.confirmed,
        type: HistoryType.directTransaction,
        direction: HistoryDirection.debited,
        creation: now,
        total: 1234,
        name: 'Buvette',
      ),
      // Another month: filtered out of both totals.
      history(
        status: TransactionStatus.confirmed,
        type: HistoryType.directTransaction,
        direction: HistoryDirection.debited,
        creation: DateTime(now.year - 1, now.month, now.day),
        total: 9999,
        name: 'Old',
      ),
    ]);

    await scaffold.pumpWidgetApp(
      tester,
      SumUpChart(currentMonth: DateTime(now.year, now.month)),
      container,
    );
    await pumpFrames(tester);

    final formatter = NumberFormat.currency(
      locale: container.read(localeProvider).toString(),
      symbol: 'ʍ',
    );
    expect(find.text('Received'), findsOneWidget);
    expect(find.text('Spent'), findsOneWidget);
    expect(find.text(formatter.format(20.0)), findsOneWidget);
    expect(find.text(formatter.format(12.34)), findsOneWidget);
    // The current page holds the received pie chart.
    expect(find.byType(PieChart), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a refund is received, and the title is what is left', (
    tester,
  ) async {
    final now = DateTime.now();
    final container = containerWith([
      history(
        status: TransactionStatus.refunded,
        type: HistoryType.requestTransaction,
        direction: HistoryDirection.debited,
        creation: now,
        total: 1000,
      ),
      history(
        status: TransactionStatus.confirmed,
        type: HistoryType.refund,
        creation: now,
        total: 400,
      ),
    ]);
    final month = DateTime(now.year, now.month);

    await scaffold.pumpWidgetApp(
      tester,
      Column(
        children: [
          MonthBar(currentMonth: month),
          SumUpChart(currentMonth: month),
        ],
      ),
      container,
    );
    await pumpFrames(tester);

    final formatter = NumberFormat.currency(
      locale: container.read(localeProvider).toString(),
      symbol: 'ʍ',
    );
    expect(find.text(formatter.format(4)), findsOneWidget);
    expect(find.text(formatter.format(10)), findsOneWidget);
    expect(find.textContaining(formatter.format(-6)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  /// The page shown, whose two charts are the received then the spent side.
  double? shownPage(WidgetTester tester) =>
      tester.widget<PageView>(find.byType(PageView)).controller!.page;

  testWidgets('a month without income opens on the spendings', (tester) async {
    final now = DateTime.now();
    final purchase = history(
      status: TransactionStatus.confirmed,
      type: HistoryType.directTransaction,
      direction: HistoryDirection.debited,
      creation: now,
      total: 1234,
    );
    final topUp = history(
      status: TransactionStatus.confirmed,
      type: HistoryType.directTransfer,
      creation: now,
      total: 500,
    );
    final container = containerWith(const []);
    final notifier = container.read(myHistoryProvider.notifier);
    notifier.state = const AsyncValue.loading();
    await scaffold.pumpWidgetApp(
      tester,
      SumUpChart(currentMonth: DateTime(now.year, now.month)),
      container,
    );

    notifier.state = AsyncValue.data([purchase]);
    await pumpFrames(tester);
    expect(shownPage(tester), 1);

    // A refresh does not change the page being read.
    notifier.state = AsyncValue.data([purchase, topUp]);
    await pumpFrames(tester);
    expect(shownPage(tester), 1);
  });

  testWidgets('a month with an income opens on it', (tester) async {
    final now = DateTime.now();
    final container = containerWith([
      history(
        status: TransactionStatus.confirmed,
        type: HistoryType.directTransfer,
        creation: now,
        total: 500,
      ),
    ]);
    await scaffold.pumpWidgetApp(
      tester,
      SumUpChart(currentMonth: DateTime(now.year, now.month)),
      container,
    );
    await pumpFrames(tester);

    expect(shownPage(tester), 0);
  });

  testWidgets('an empty month shows the no-transaction message', (
    tester,
  ) async {
    final container = containerWith(const []);
    final now = DateTime.now();

    await scaffold.pumpWidgetApp(
      tester,
      SumUpChart(currentMonth: DateTime(now.year, now.month)),
      container,
    );
    await pumpFrames(tester);

    expect(find.text('No transactions for this month'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('the message border draws a bubble with and without padding', () {
    const padded = MessageBorder();
    const unpadded = MessageBorder(usePadding: false);
    const rect = Rect.fromLTWH(0, 0, 200, 80);

    expect(padded.dimensions, const EdgeInsets.only(bottom: 20));
    expect(unpadded.dimensions, EdgeInsets.zero);

    expect(padded.getInnerPath(rect).getBounds(), rect);
    final outer = padded.getOuterPath(rect);
    expect(outer.getBounds().isEmpty, isFalse);
    expect(outer.getBounds().bottom, greaterThan(rect.height - 20));
    expect(padded.scale(2), same(padded));
  });
}
