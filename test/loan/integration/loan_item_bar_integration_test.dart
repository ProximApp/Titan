import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/loan/providers/caution_provider.dart';
import 'package:titan/loan/providers/edit_selected_items_provider.dart';
import 'package:titan/loan/providers/end_provider.dart';
import 'package:titan/loan/providers/loaner_id_provider.dart';
import 'package:titan/loan/providers/loan_provider.dart';
import 'package:titan/loan/providers/start_provider.dart';
import 'package:titan/loan/router.dart';
import 'package:titan/tools/ui/heroicons.dart';

import '../../shared/app_scaffold.dart';
import '../loan_fixtures.dart';

/// ItemBar — the add-edit-loan page's item selection strip (96 uncovered
/// lines): the per-loaner item map, the quantity steppers and their
/// end-date/caution side effects. The map is pre-populated on a deep link
/// (the admin page mounts underneath and seeds it) and re-seeded by the
/// search bar's onChanged. The steppers call setEndFromSelected, which
/// used to throw inside DateFormat.parse on the empty default start
///
/// loan_admin_integration_test covers the admin shell render — nothing
/// overlaps. The steppers' plus icon is the only one on the page.
///
/// `item_bar.dart:192-193` stay dark: that `else` clears the end date and the
/// caution when nothing is selected, but it sits in the plus handler AFTER
/// `selectedItemsNotifier.set(index, currentValue + 1)`, and `selected` is
/// computed from that same map — the increment it just made guarantees a
/// non-zero entry, so `selected.isNotEmpty` is true on every path through the
/// handler. Driving the stepper (these tests do) is the closest a mount gets;
/// the branch would need an index `set` that silently refuses to land.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  Future<void> pumpAddEditLoan(
    WidgetTester tester,
    ProviderContainer container,
  ) async {
    scaffold.setWideSurface(tester);
    await scaffold.pumpApp(
      tester,
      container,
      initialPath:
          '${LoanRouter.root}${LoanRouter.admin}${LoanRouter.addEditLoan}',
      pumpAndSettle: false,
    );
    await settle(tester, frames: 20);
  }

  /// Types into the page's search bar, whose onChanged populates the
  /// per-loaner item map the ItemBar renders.
  Future<void> searchItems(WidgetTester tester, String query) async {
    await tester.enterText(find.byType(TextField).first, query);
    await settle(tester, frames: 6);
  }

  testWidgets('the item bar appears after a search and the steppers drive '
      'end date and caution', (tester) async {
    final loaner1 = loanerFixture(
      id: 'loaner-1',
      name: 'Asso Matériel',
      groupManagerId: 'grp-1',
    );
    final tente = itemFixture(
      id: 'item-1',
      name: 'Tente 2 places',
      totalQuantity: 4,
      loanedQuantity: 1,
      suggestedCaution: 3000,
      suggestedLendingDuration: 3,
    );
    final container = scaffold.makeContainer(myLoaners: [loaner1]);
    addTearDown(container.dispose);
    when(() => scaffold.repository.loansUsersMeLoanersGet())
        .thenAnswer((_) async => chopperListResponse([loaner1]));
    when(
      () => scaffold.repository.loansLoanersLoanerIdItemsGet(
        loanerId: 'loaner-1',
      ),
    ).thenAnswer((_) async => chopperListResponse([tente]));

    await pumpAddEditLoan(tester, container);

    // Fresh deep link: the admin page mounts UNDERNEATH (add-edit is its
    // child) and its on-going-loan strip seeds the per-loaner item map on
    // load — so the bar arrives already populated with the real endpoint
    // data (availability is total - loaned; the caution renders raw, int
    // treated as euros — same family as the amap bug #13).
    expect(find.textContaining('Tente 2 places'), findsOneWidget);
    expect(find.textContaining('3 Available'), findsOneWidget);
    expect(find.textContaining('3000.00 €'), findsOneWidget);

    await searchItems(tester, 'Tente');

    // The search's onChanged re-seeds the map with the filtered list; the
    // card is still there.
    expect(find.textContaining('Tente 2 places'), findsOneWidget);
    expect(find.textContaining('3 Available'), findsOneWidget);
    expect(find.textContaining('3000.00 €'), findsOneWidget);

    // Plus once: quantity 1, the end stays EMPTY (no start date picked
    // yet — the guard of ledger #34 turns the old crash into a no-op) and
    // the caution still totals 1 × 3000 €.
    await tester.tap(
      find.byWidgetPredicate((w) => w is HeroIcon && w.icon == HeroIcons.plus),
    );
    await settle(tester, frames: 6);
    expect(container.read(editSelectedListProvider), [1]);
    expect(container.read(endProvider), '');
    expect(container.read(cautionProvider).text, '3000.00 €');
    expect(find.textContaining('1 selected item'), findsOneWidget);

    // Picking a start date afterwards computes the end from the current
    // selection (start + the shortest suggested duration, 3 days).
    container.read(startProvider.notifier).setStart('1/15/2026');
    container.read(endProvider.notifier).setEndFromSelected('1/15/2026', [
      tente,
    ], 'en_US');
    expect(container.read(endProvider), '1/18/2026');

    // Minus back to zero: the empty-selection branch clears both fields.
    await tester.tap(
      find.byWidgetPredicate((w) => w is HeroIcon && w.icon == HeroIcons.minus),
    );
    await settle(tester, frames: 6);
    expect(container.read(editSelectedListProvider), [0]);
    expect(container.read(endProvider), '');
    expect(container.read(cautionProvider).text, '');
  });

  testWidgets('the plus stepper is capped at the available quantity', (
    tester,
  ) async {
    final loaner1 = loanerFixture(
      id: 'loaner-1',
      name: 'Asso Matériel',
      groupManagerId: 'grp-1',
    );
    final scarce = itemFixture(
      id: 'item-1',
      name: 'Perceuse',
      totalQuantity: 3,
      loanedQuantity: 2,
      suggestedCaution: 3000,
      suggestedLendingDuration: 3,
    );
    final container = scaffold.makeContainer(myLoaners: [loaner1]);
    addTearDown(container.dispose);
    when(() => scaffold.repository.loansUsersMeLoanersGet())
        .thenAnswer((_) async => chopperListResponse([loaner1]));
    when(
      () => scaffold.repository.loansLoanersLoanerIdItemsGet(
        loanerId: 'loaner-1',
      ),
    ).thenAnswer((_) async => chopperListResponse([scarce]));

    await pumpAddEditLoan(tester, container);
    await searchItems(tester, 'Perceuse');

    final plus = find.byWidgetPredicate(
      (w) => w is HeroIcon && w.icon == HeroIcons.plus,
    );
    // Available is 1 (3 total - 2 loaned): the first tap selects it, the
    // second is ignored at the cap. The end stays empty
    await tester.tap(plus);
    await settle(tester, frames: 6);
    expect(container.read(editSelectedListProvider), [1]);
    await tester.tap(plus);
    await settle(tester, frames: 6);
    expect(container.read(editSelectedListProvider), [1]);
    expect(container.read(endProvider), '');
  });

  testWidgets('a loaner without items shows the empty bar through both '
      'branches', (tester) async {
    final loaner1 = loanerFixture(
      id: 'loaner-1',
      name: 'Asso Matériel',
      groupManagerId: 'grp-1',
    );
    final emptyLoaner = loanerFixture(
      id: 'loaner-2',
      name: 'Sonothèque',
      groupManagerId: 'grp-1',
    );
    final container = scaffold.makeContainer(myLoaners: [loaner1, emptyLoaner]);
    addTearDown(container.dispose);
    when(() => scaffold.repository.loansUsersMeLoanersGet())
        .thenAnswer((_) async => chopperListResponse([loaner1, emptyLoaner]));
    when(
      () => scaffold.repository.loansLoanersLoanerIdItemsGet(
        loanerId: 'loaner-1',
      ),
    ).thenAnswer(
      (_) async => chopperListResponse([
        itemFixture(
          id: 'item-1',
          name: 'Tente 2 places',
          totalQuantity: 4,
          loanedQuantity: 1,
          suggestedCaution: 3000,
          suggestedLendingDuration: 3,
        ),
      ]),
    );
    when(
      () => scaffold.repository.loansLoanersLoanerIdItemsGet(
        loanerId: 'loaner-2',
      ),
    ).thenAnswer((_) async => chopperListResponse(<Item>[]));

    await pumpAddEditLoan(tester, container);
    // The default loaner (loaner-1) has items once searched.
    await searchItems(tester, 'Tente');
    expect(find.text('No items'), findsNothing);

    // Switch to the empty loaner: the bar map has a null entry for it —
    // the null branch of the placeholder.
    container.read(loanerIdProvider.notifier).setId('loaner-2');
    await settle(tester, frames: 10);
    expect(find.text('No items'), findsOneWidget);

    // Searching on the empty loaner sets an EMPTY data list — the isEmpty
    // branch of the placeholder.
    await searchItems(tester, 'Tente');
    expect(find.text('No items'), findsOneWidget);
    expect(find.textContaining('Tente 2 places'), findsNothing);
  });

  testWidgets('edit mode pre-selects the loaned quantities', (tester) async {
    final loaner1 = loanerFixture(
      id: 'loaner-1',
      name: 'Asso Matériel',
      groupManagerId: 'grp-1',
    );
    final tente = itemFixture(
      id: 'item-1',
      name: 'Tente 2 places',
      totalQuantity: 4,
      loanedQuantity: 1,
      suggestedCaution: 3000,
      suggestedLendingDuration: 3,
    );
    final container = scaffold.makeContainer(myLoaners: [loaner1]);
    addTearDown(container.dispose);
    when(() => scaffold.repository.loansUsersMeLoanersGet())
        .thenAnswer((_) async => chopperListResponse([loaner1]));
    when(
      () => scaffold.repository.loansLoanersLoanerIdItemsGet(
        loanerId: 'loaner-1',
      ),
    ).thenAnswer((_) async => chopperListResponse([tente]));
    // The state the loan list pushes before navigating in edit mode: the
    // loan carries its itemsQty, which EditSelectedListProvider folds into
    // the initial stepper values.
    container
        .read(loanProvider.notifier)
        .setLoan(
          Loan.empty().copyWith(
            id: 'loan-1',
            borrowerId: 'user-1',
            loanerId: 'loaner-1',
            caution: '3000.00 €',
            itemsQty: [
              ItemQuantity(
                quantity: 1,
                itemSimple: ItemSimple(
                  id: 'item-1',
                  name: 'Tente 2 places',
                  loanerId: 'loaner-1',
                ),
              ),
            ],
          ),
        );

    await pumpAddEditLoan(tester, container);
    // Edit-mode header.
    expect(find.text('Edit the loan'), findsOneWidget);
    // The page re-applies the stored caution on every build.
    expect(container.read(cautionProvider).text, '3000.00 €');

    await searchItems(tester, 'Tente');

    // The stepper starts at the loaned quantity and the card is marked
    // selected (black border).
    expect(find.text('1'), findsOneWidget);
    expect(find.textContaining('1 selected item'), findsOneWidget);
  });
}
