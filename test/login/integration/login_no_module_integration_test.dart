import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/others/ui/no_module.dart';
import 'package:titan/router.dart';

import '../../shared/app_scaffold.dart';
import '../../shared/session_fixtures.dart';

/// The permissions often answer after the user: the feed used to open before
/// they told that the user is allowed no module.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('an account without modules is told so after signing in', (
    tester,
  ) async {
    when(() => scaffold.repository.permissionsGet()).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 600));
      return chopperListResponse<CorePermission>([]);
    });
    when(() => scaffold.repository.permissionsListGet()).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 600));
      return chopperListResponse<String>(['booking.access_booking']);
    });

    await openThenSignIn(tester, scaffold, askedPath: AppRouter.root);

    expect(find.byType(NoModulePage), findsOneWidget);
    await scaffold.unmountApp(tester);
  });
}
