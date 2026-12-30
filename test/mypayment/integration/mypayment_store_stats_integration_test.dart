import 'package:flutter_test/flutter_test.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/mypayment/ui/components/transaction_card.dart';
import 'package:titan/mypayment/ui/pages/store_stats_page/interval_selector.dart';

import '../../shared/app_scaffold.dart';
import '../mypayment_fixtures.dart';

import 'package:mocktail/mocktail.dart';
import 'package:titan/tools/ui/layouts/refresher.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('store stats page renders the summary of the store history', (
    tester,
  ) async {
    stubStoreStats(
      scaffold,
      historyList: [history('h-1', HistoryDirection.debited, 250)],
    );

    await scaffold.pumpApp(
      tester,
      scaffold.makeContainer(user: CoreUser.empty().copyWith(id: 'user-1')),
      initialPath: '/mypayment/storeStats',
      pumpAndSettle: false,
    );
    await settle(tester, frames: 30);

    // The interval selector and the summary card render.
    expect(find.textContaining('ʍ'), findsWidgets);
  });

  testWidgets('store stats page renders with an empty history', (tester) async {
    stubStoreStats(scaffold);

    await scaffold.pumpApp(
      tester,
      scaffold.makeContainer(user: CoreUser.empty().copyWith(id: 'user-1')),
      initialPath: '/mypayment/storeStats',
      pumpAndSettle: false,
    );
    await settle(tester, frames: 30);

    // With no transaction the summary card collapses to a SizedBox; the
    // interval selector above it is what proves the page mounted.
    expect(find.byType(IntervalSelector), findsOneWidget);
  });

  testWidgets('pull to refresh reloads the store history over the interval', (
    tester,
  ) async {
    stubStoreStats(
      scaffold,
      historyList: [history('h-1', HistoryDirection.debited, 250)],
    );

    await scaffold.pumpApp(
      tester,
      scaffold.makeContainer(user: CoreUser.empty().copyWith(id: 'user-1')),
      initialPath: '/mypayment/storeStats',
      pumpAndSettle: false,
    );
    await settle(tester, frames: 30);

    clearInteractions(scaffold.repository);
    await tester.drag(find.byType(Refresher).first, const Offset(0, 400));
    await settle(tester, frames: 24);

    verify(
      () => scaffold.repository.mypaymentStoresStoreIdHistoryGet(
        storeId: 'store-1',
        startDate: any(named: 'startDate'),
        endDate: any(named: 'endDate'),
      ),
    ).called(1);
  });

  testWidgets('the last transaction scrolls above the navigation bar', (
    tester,
  ) async {
    scaffold.setWideSurface(tester);
    stubStoreStats(
      scaffold,
      historyList: [
        for (var i = 0; i < 20; i++)
          history('h-$i', HistoryDirection.credited, 100 + i),
      ],
    );
    await scaffold.pumpApp(
      tester,
      scaffold.makeContainer(user: CoreUser.empty().copyWith(id: 'user-1')),
      initialPath: '/mypayment/storeStats',
      pumpAndSettle: false,
    );
    await settle(tester, frames: 30);

    await tester.drag(find.byType(Refresher).first, const Offset(0, -5000));
    await settle(tester, frames: 60);

    // Where the bar stands when it is shown: a tap on the last transaction
    // offers to refund it, so the bar must not take it.
    expect(
      tester.getBottomLeft(find.byType(TransactionCard).last).dy,
      lessThanOrEqualTo(tester.view.physicalSize.height - 82),
    );
  });
}
