import 'package:flutter_test/flutter_test.dart';
import 'package:titan/generated/openapi.swagger.dart';

import '../../shared/app_scaffold.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'deep link to /tickets/results for a non seller is bounced away',
    (tester) async {
      final container = scaffold.makeContainer(
        user: CoreUser.empty().copyWith(id: 'me'),
        seedAsyncUser: true,
      );
      addTearDown(container.dispose);

      await scaffold.pumpApp(
        tester,
        container,
        initialPath: '/tickets/results',
        // AdminMiddleware forwards non-sellers to the feed, so the bounce IS
        // this file's subject (convention 30).
        allowedModules: const {'feed'},
        pumpAndSettle: false,
      );
      await settle(tester, frames: 12);

      // AdminMiddleware forwards non-sellers to the feed page.
      expect(find.text('No news available'), findsOneWidget);
      expect(find.text('Calendar'), findsOneWidget);
    },
  );
}
