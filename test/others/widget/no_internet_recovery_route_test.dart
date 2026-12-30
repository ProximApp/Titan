import 'package:flutter_test/flutter_test.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/home/router.dart';
import 'package:titan/home/ui/home.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/others/ui/no_internet_page.dart';
import 'package:titan/router.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';

import '../../shared/app_scaffold.dart';

/// The one arm of NoInternetPage that needs a router: the retry button asks the
/// verifier again, and when the answer finally arrives it goes through
/// `/loading`.
///
/// `no_internet_page_widget_test.dart` covers the page itself and the "still
/// offline" half of that button by mounting it routerless; this file gives it a
/// real route table and the `noInternetRecovers` scenario, whose first retry
/// succeeds, and lands on the page the user first asked for.
///
/// Convention 19: one deep link per file.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('a retry that reconnects opens the page first asked for', (
    tester,
  ) async {
    final container = scaffold.makeContainer(
      scenario: BootScenario.noInternetRecovers,
      user: CoreUser.empty().copyWith(id: 'user-1'),
      seedAsyncUser: true,
    );
    addTearDown(container.dispose);
    container.read(pathForwardingProvider.notifier).forward(HomeRouter.root);

    await scaffold.pumpApp(
      tester,
      container,
      initialPath: AppRouter.noInternet,
      pumpAndSettle: false,
    );
    await settle(tester, frames: 12);

    expect(find.byType(NoInternetPage), findsOneWidget);
    final l10n = AppLocalizations.of(
      tester.element(find.byType(NoInternetPage)),
    )!;

    await tester.tap(find.text(l10n.othersRetry));
    // Home is behind a deferred library: poll for the page rather than guess.
    for (var i = 0; i < 25 && find.byType(HomePage).evaluate().isEmpty; i++) {
      await settle(tester, frames: 4);
    }

    // The end of the transition
    await settle(tester, frames: 30);

    expect(QR.currentPath, HomeRouter.root);
    expect(find.byType(HomePage), findsOneWidget);
    expect(find.byType(NoInternetPage), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
