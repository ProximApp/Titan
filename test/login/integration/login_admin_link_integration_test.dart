import 'package:flutter_test/flutter_test.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/vote/router.dart';

import '../../shared/app_scaffold.dart';
import '../../shared/session_fixtures.dart';

/// An admin page asked for while signed out: the groups of the user, which
/// open it, are only loaded after signing in.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('an admin page opens after signing in', (tester) async {
    await openThenSignIn(
      tester,
      scaffold,
      askedPath: VoteRouter.root + VoteRouter.admin,
      groups: const [
        CoreGroupSimple(
          id: '2ca57402-605b-4389-a471-f2fea7b27db5',
          name: 'admin_vote',
        ),
      ],
    );

    expect(QR.currentPath, VoteRouter.root + VoteRouter.admin);
    await scaffold.unmountApp(tester);
  });
}
