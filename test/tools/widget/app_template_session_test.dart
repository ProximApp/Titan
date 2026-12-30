import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:titan/auth/providers/openid_provider.dart';
import 'package:titan/navigation/ui/navigation_template.dart';
import 'package:titan/tools/ui/layouts/app_template.dart';

import '../../shared/app_scaffold.dart';

class _Page extends StatefulWidget {
  const _Page(this.onPlaced);

  final VoidCallback onPlaced;

  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  // What makes a router process its route, whether created or only moved
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.onPlaced();
  }

  @override
  Widget build(BuildContext context) => const Text('page');
}

/// The session arrives while a page asked for by a link is opening. A router
/// created again or moved at this moment opens its first page again, over the
/// one of the link.
void main() {
  testWidgets('the router keeps its place when the session arrives', (
    tester,
  ) async {
    final scaffold = IntegrationScaffold()..shellSetUp();
    final container = scaffold.makeLoggedOutContainer();
    addTearDown(container.dispose);
    var placed = 0;

    await scaffold.pumpWidgetApp(
      tester,
      AppTemplate(child: _Page(() => placed++)),
      container,
    );
    bool isNavigationShown() => tester
        .widget<NavigationTemplate>(find.byType(NavigationTemplate))
        .isShown;
    expect(isNavigationShown(), isFalse);

    container.read(isLoggedInProvider.notifier).state = true;
    await settle(tester, frames: 4);

    expect(isNavigationShown(), isTrue);
    expect(find.text('page'), findsOneWidget);
    expect(placed, 1);
  });
}
