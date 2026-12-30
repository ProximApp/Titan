import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/others/ui/loading_page.dart';
import 'package:titan/router.dart';
import 'package:titan/settings/router.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';
import 'package:titan/version/providers/titan_version_provider.dart';

import '../../shared/app_scaffold.dart';
import '../../shared/session_fixtures.dart';

class _SlowTitanVersion extends TitanVersionNotifier {
  _SlowTitanVersion(this.version);

  final Future<int?> version;

  @override
  FutureOr<int?> build() => version;
}

/// The backend often answers before the version of the app is read. The app
/// was then called too old, and stayed on a page without any way out.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('the boot screen waits for the version, then opens the app', (
    tester,
  ) async {
    final auth = MockAuthRepository();
    when(auth.getTokenFromStorage).thenAnswer((_) async => validSession);
    when(() => scaffold.repository.usersMeGet()).thenAnswer(
      (_) async => chopperResponse(CoreUser.empty().copyWith(id: 'user-1')),
    );
    final version = Completer<int?>();
    final container = makeRealSessionContainer(
      scaffold,
      auth,
      titanVersion: () => _SlowTitanVersion(version.future),
    );
    container
        .read(pathForwardingProvider.notifier)
        .forward(SettingsRouter.root);

    await scaffold.pumpApp(
      tester,
      container,
      initialPath: AppRouter.loading,
      // The page the boot screen opens.
      allowedModules: const {'others', 'settings'},
      pumpAndSettle: false,
    );
    await settle(tester, frames: 12);
    expect(find.byType(LoadingPage), findsOneWidget);

    version.complete(999);
    await settle(tester, frames: 40);

    expect(QR.currentPath, SettingsRouter.root);
    await scaffold.unmountApp(tester);
  });
}
