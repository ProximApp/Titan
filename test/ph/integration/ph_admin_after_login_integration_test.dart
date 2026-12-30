import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/auth/repository/auth_repository.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/login/router.dart';
import 'package:titan/navigation/providers/should_setup_provider.dart';
import 'package:titan/tools/repository/repository.dart';
import 'package:titan/version/providers/titan_version_provider.dart';
import 'package:titan/version/providers/version_verifier_provider.dart';
import 'package:titan/ph/router.dart';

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

/// The ph routes had no session guard: the admin page was judged without a user,
/// and always closed when opened from a link.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('the admin page asks for a session, then opens', (tester) async {
    final auth = _MockAuthRepository();
    when(auth.getTokenFromStorage)
        .thenAnswer((_) async => throw Exception('No token'));
    when(auth.getTokenFromRequest).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 300));
      return _session;
    });
    when(() => scaffold.repository.usersMeGet()).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return chopperResponse(
        CoreUser.empty().copyWith(
          id: 'user-1',
          groups: [
            const CoreGroupSimple(
              id: '4ec5ae77-f955-4309-96a5-19cc3c8be71c',
              name: 'admin_ph',
            ),
          ],
        ),
      );
    });
    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(scaffold.repository),
        authRepositoryProvider.overrideWithValue(auth),
        titanVersionProvider.overrideWith(FakeTitanVersionNotifier.new),
        versionVerifierProvider.overrideWith(FakeVersionVerifierNotifier.new),
        // The notifications need platform channels.
        shouldSetupProvider.overrideWith(FakeShouldSetupNotifier.new),
      ],
    );
    addTearDown(container.dispose);

    await scaffold.pumpApp(
      tester,
      container,
      initialPath: PhRouter.root + PhRouter.admin,
      // Signed out, the user is sent to the login page first, then waits.
      allowedModules: const {'login', 'others'},
      pumpAndSettle: false,
    );
    await settle(tester, frames: 40);
    expect(QR.currentPath, LoginRouter.root);

    await tester.tap(find.text('Sign in'));
    await settle(tester, frames: 80);

    expect(QR.currentPath, PhRouter.root + PhRouter.admin);
    await scaffold.unmountApp(tester);
  });
}
