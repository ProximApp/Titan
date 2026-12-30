import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/auth/repository/auth_repository.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/login/router.dart';
import 'package:titan/others/ui/no_internet_page.dart';
import 'package:titan/router.dart';
import 'package:titan/navigation/providers/should_setup_provider.dart';
import 'package:titan/settings/router.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';
import 'package:titan/tools/repository/repository.dart';
import 'package:titan/version/providers/titan_version_provider.dart';
import 'package:titan/version/providers/version_verifier_provider.dart';

import '../../shared/app_scaffold.dart';

class _MockAuthRepository extends Mock implements AuthRepository {}

final _session = TokenResponse(
  accessToken: [
    {'alg': 'none'},
    {'sub': 'user-1', 'exp': 4102444800},
    {},
  ].map((part) => base64Url.encode(utf8.encode(jsonEncode(part)))).join('.'),
  refreshToken: 'refresh',
);

/// The app was opened during an outage, so the stored session could not be
/// renewed either: the retry has to bring both the backend and the session
/// back. The session is the real one here, nothing pins the user signed in.
void main() {
  late IntegrationScaffold scaffold;
  late _MockAuthRepository auth;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
    auth = _MockAuthRepository();
    when(() => scaffold.repository.usersMeGet()).thenAnswer(
      (_) async => chopperResponse(CoreUser.empty().copyWith(id: 'user-1')),
    );
  });

  Future<ProviderContainer> pumpOffline(
    WidgetTester tester, {
    String? askedPath,
  }) async {
    when(auth.getTokenFromStorage)
        .thenAnswer((_) async => throw Exception('No response'));
    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(scaffold.repository),
        authRepositoryProvider.overrideWithValue(auth),
        titanVersionProvider.overrideWith(FakeTitanVersionNotifier.new),
        // The notifications need platform channels.
        shouldSetupProvider.overrideWith(FakeShouldSetupNotifier.new),
        versionVerifierProvider.overrideWith(
          () => FakeFailingVersionVerifierNotifier(recoversOnRetry: true),
        ),
      ],
    );
    addTearDown(container.dispose);
    if (askedPath != null) {
      container.read(pathForwardingProvider.notifier).forward(askedPath);
    }
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: AppRouter.noInternet,
      // The pages the retry may land on.
      allowedModules: const {'others', 'login', 'feed', 'settings'},
      pumpAndSettle: false,
    );
    await settle(tester, frames: 12);
    expect(find.byType(NoInternetPage), findsOneWidget);
    return container;
  }

  Future<void> retry(WidgetTester tester) async {
    final l10n = AppLocalizations.of(
      tester.element(find.byType(NoInternetPage)),
    )!;
    await tester.tap(find.text(l10n.othersRetry));
    await settle(tester, frames: 40);
  }

  testWidgets('the stored session and the page asked for are restored', (
    tester,
  ) async {
    await pumpOffline(tester, askedPath: SettingsRouter.root);
    when(auth.getTokenFromStorage).thenAnswer((_) async => _session);

    await retry(tester);

    expect(QR.currentPath, SettingsRouter.root);
    await scaffold.unmountApp(tester);
  });

  testWidgets('without a page asked for, the feed opens', (tester) async {
    await pumpOffline(tester);
    when(auth.getTokenFromStorage).thenAnswer((_) async => _session);

    await retry(tester);

    expect(QR.currentPath, FeedRouter.root);
    await scaffold.unmountApp(tester);
  });

  testWidgets('a session still stored after a failure can be retried', (
    tester,
  ) async {
    await pumpOffline(tester);
    when(auth.hasStoredToken).thenAnswer((_) async => true);

    await retry(tester);
    expect(QR.currentPath, AppRouter.noInternet);

    when(auth.getTokenFromStorage).thenAnswer((_) async => _session);
    await retry(tester);
    expect(QR.currentPath, FeedRouter.root);
    await scaffold.unmountApp(tester);
  });

  testWidgets('a refused session leads to the login page', (tester) async {
    await pumpOffline(tester);
    when(auth.hasStoredToken).thenAnswer((_) async => false);

    await retry(tester);

    expect(QR.currentPath, LoginRouter.root);
    await scaffold.unmountApp(tester);
  });
}
