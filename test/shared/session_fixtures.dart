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

import 'app_scaffold.dart';

class MockAuthRepository extends Mock implements AuthRepository {}

/// The session of `user-1`, valid until 2100.
final validSession = TokenResponse(
  accessToken: [
    {'alg': 'none'},
    {'sub': 'user-1', 'exp': 4102444800},
    {},
  ].map((part) => base64Url.encode(utf8.encode(jsonEncode(part)))).join('.'),
  refreshToken: 'refresh',
);

/// A container where the session and the user are the real ones: nothing pins
/// the user signed in, only the backend and the token storage are stubbed.
ProviderContainer makeRealSessionContainer(
  IntegrationScaffold scaffold,
  AuthRepository auth, {
  VersionVerifierNotifier Function() versionVerifier =
      FakeVersionVerifierNotifier.new,
  TitanVersionNotifier Function() titanVersion = FakeTitanVersionNotifier.new,
}) {
  final container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(scaffold.repository),
      authRepositoryProvider.overrideWithValue(auth),
      titanVersionProvider.overrideWith(titanVersion),
      versionVerifierProvider.overrideWith(versionVerifier),
      // The notifications need platform channels.
      shouldSetupProvider.overrideWith(FakeShouldSetupNotifier.new),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

/// Opens [askedPath] signed out, then signs in from the login page, with
/// requests slow enough for the pages in between to show up.
Future<void> openThenSignIn(
  WidgetTester tester,
  IntegrationScaffold scaffold, {
  required String askedPath,
  List<CoreGroupSimple> groups = const [],
}) async {
  final auth = MockAuthRepository();
  when(auth.getTokenFromStorage)
      .thenAnswer((_) async => throw Exception('No token'));
  when(auth.getTokenFromRequest).thenAnswer((_) async {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return validSession;
  });
  when(() => scaffold.repository.usersMeGet()).thenAnswer((_) async {
    await Future<void>.delayed(const Duration(milliseconds: 200));
    return chopperResponse(
      CoreUser.empty().copyWith(id: 'user-1', groups: groups),
    );
  });

  await scaffold.pumpApp(
    tester,
    makeRealSessionContainer(scaffold, auth),
    initialPath: askedPath,
    // Signed out, the user is sent to the login page first, then waits.
    allowedModules: const {'login', 'others'},
    pumpAndSettle: false,
  );
  await settle(tester, frames: 40);
  expect(QR.currentPath, LoginRouter.root);

  await tester.tap(find.text('Sign in'));
  await settle(tester, frames: 80);
}
