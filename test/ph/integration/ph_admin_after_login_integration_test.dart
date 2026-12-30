import 'package:flutter_test/flutter_test.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/ph/router.dart';

import '../../shared/app_scaffold.dart';
import '../../shared/session_fixtures.dart';

/// The ph routes had no session guard: the admin page was judged without a
/// user, and always closed when opened from a link.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('the admin page asks for a session, then opens', (tester) async {
    await openThenSignIn(
      tester,
      scaffold,
      askedPath: PhRouter.root + PhRouter.admin,
      groups: const [
        CoreGroupSimple(
          id: '4ec5ae77-f955-4309-96a5-19cc3c8be71c',
          name: 'admin_ph',
        ),
      ],
    );

    expect(QR.currentPath, PhRouter.root + PhRouter.admin);
    await scaffold.unmountApp(tester);
  });
}
