import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tickets/ui/pages/book_ticket_page.dart';
import 'package:titan/tools/ui/heroicons.dart';
import 'package:titan/tools/ui/styleguide/navbar.dart';

import '../../shared/app_scaffold.dart';

/// The booking page hides the navigation bar and shows it again once left.
/// Opened from the feed, as users do: the back action pops the page, which is
/// what runs its cleanup while the tree is being built.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  /// What is on screen, not the provider: its state was right even while the
  /// bar stayed hidden.
  bool isNavbarShown(WidgetTester tester) =>
      tester
          .widget<AnimatedSlide>(
            find.ancestor(
              of: find.byType(FloatingNavbar),
              matching: find.byType(AnimatedSlide),
            ),
          )
          .offset ==
      Offset.zero;

  testWidgets('going back to the feed brings the navigation bar back', (
    tester,
  ) async {
    scaffold.setWideSurface(tester);
    final now = DateTime.now();
    when(
      () => scaffold.repository.feedNewsGet(
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
        order: any(named: 'order'),
        startAfter: any(named: 'startAfter'),
        startBefore: any(named: 'startBefore'),
      ),
    ).thenAnswer(
      (_) async => chopperListResponse([
        News.empty().copyWith(
          id: 'n-1',
          title: 'Gala',
          module: 'tickets',
          moduleObjectId: 'evt-1',
          start: now.add(const Duration(days: 3)),
          end: now.add(const Duration(days: 4)),
          actionStart: now.subtract(const Duration(hours: 1)),
        ),
      ]),
    );
    when(() => scaffold.repository.ticketsEventsEventIdGet(eventId: 'evt-1'))
        .thenAnswer(
          (_) async =>
              chopperResponse(EventPublic.empty().copyWith(id: 'evt-1')),
        );
    when(() => scaffold.repository.mypaymentUsersMeTosGet())
        .thenAnswer((_) async => chopperResponse(TOSSignatureResponse.empty()));
    when(() => scaffold.repository.mypaymentUsersMeWalletGet())
        .thenAnswer((_) async => chopperResponse(Wallet.empty()));
    when(
      () => scaffold.repository.mypaymentUsersMeWalletDevicesWalletDeviceIdGet(
        walletDeviceId: any(named: 'walletDeviceId'),
      ),
    ).thenAnswer((_) async => chopperResponse(WalletDevice.empty()));

    await scaffold.pumpApp(
      tester,
      scaffold.makeContainer(user: CoreUser.empty().copyWith(id: 'user-1')),
      initialPath: FeedRouter.root,
      // The journey starts and ends there.
      allowedModules: const {'feed'},
      pumpAndSettle: false,
    );
    await settle(tester, frames: 20);
    expect(isNavbarShown(tester), isTrue);

    await tester.tap(find.text('Book'));
    await settle(tester, frames: 40);
    expect(find.byType(BookTicketPage), findsOneWidget);
    expect(isNavbarShown(tester), isFalse);

    await tester.tap(
      find.byWidgetPredicate(
        (widget) => widget is HeroIcon && widget.icon == HeroIcons.chevronLeft,
      ),
    );
    await settle(tester, frames: 40);

    expect(QR.currentPath, FeedRouter.root);
    expect(isNavbarShown(tester), isTrue);
    expect(tester.takeException(), isNull);
    await scaffold.unmountApp(tester);
  });
}
