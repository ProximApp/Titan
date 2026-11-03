import 'package:auto_size_text/auto_size_text.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/navigation/class/module.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';
import 'package:titan/tools/providers/rendered_path_provider.dart';
import 'package:titan/tools/ui/styleguide/navbar.dart';

import '../../shared/app_scaffold.dart';

Module _module(String root, String name) =>
    Module(getName: (_) => name, getDescription: (_) => '', root: root);

/// The floating navbar had no test at all: the path-driven routeIndex
/// effect (including its out-of-range clamp), the slide animation and every
/// text color/weight branch, the tap arms and the pointer-down
/// showTemporarily call all ran only by hand.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('the navbar follows forwarded paths and answers both tap arms', (
    tester,
  ) async {
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);

    // A path that matches the middle item, set before the first build so
    // the path effect picks it up on mount.
    container.read(pathForwardingProvider.notifier).forward('/vote');

    final taps = <String>[];
    await pumpWidgetAt(
      tester,
      FloatingNavbar(
        items: [
          FloatingNavbarItem(
            module: _module('/feed', 'Feed'),
            onTap: () => taps.add('/feed'),
          ),
          FloatingNavbarItem(
            module: _module('/vote', 'Vote'),
            onTap: () => taps.add('/vote'),
          ),
          FloatingNavbarItem(
            module: _module('/settings', 'Settings'),
            onTap: () => taps.add('/settings'),
          ),
        ],
      ),
      container: container,
      surface: const Size(480, 800),
      frames: 8,
    );

    // The mount effects settled on the forwarded path's index.
    expect(find.text('Vote'), findsOneWidget);

    // Let the initial slide animation run its 300ms so the AnimatedBuilder
    // renders mid-progress and finished frames (both progress halves of the
    // color/weight ternaries).
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 250));
    await settle(tester, frames: 4);

    // Tapping a DIFFERENT item swaps the selection, runs the slide effect
    // and calls the callback on the post-frame.
    await tester.tap(find.text('Feed'));
    await tester.pump(); // the tap lands…
    await tester.pump(const Duration(milliseconds: 150)); // …mid-slide

    // A second tap lands while that slide is still running: the handler
    // stops the controller before restarting from the new position.
    await tester.tap(find.text('Vote'));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 250));
    await settle(tester, frames: 4);
    expect(taps, ['/feed', '/vote']);

    // Tapping the SELECTED item again takes the else arm: same-frame call.
    await tester.tap(find.text('Vote'));
    await tester.pump();
    await settle(tester, frames: 4);
    expect(taps, ['/feed', '/vote', '/vote']);

    // A forwarded path outside the items clamps to the last slot and
    // re-runs the path effect with a fresh animation.
    container.read(pathForwardingProvider.notifier).forward('/unknown');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    await tester.pump(const Duration(milliseconds: 250));
    await settle(tester, frames: 4);
    expect(taps, ['/feed', '/vote', '/vote']);

    // One last tap starts a slide, then the widget is swapped away MID-
    // animation: the dispose effect's stop() is only reachable this way.
    await tester.tap(find.text('Feed'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pumpWidget(const SizedBox());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('the navbar prefers the rendered path over the forwarded path', (
    tester,
  ) async {
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);
    addTearDown(() => renderedPathListenable.value = '');

    // Forwarded path is stale (the "Others" page), but the router is showing
    // the feed: the feed entry must be selected on the first frame, not the
    // last one.
    container.read(pathForwardingProvider.notifier).forward('/others');
    renderedPathListenable.value = '/feed';

    await pumpWidgetAt(
      tester,
      FloatingNavbar(
        items: [
          FloatingNavbarItem(module: _module('/feed', 'Feed')),
          FloatingNavbarItem(module: _module('/vote', 'Vote')),
          FloatingNavbarItem(module: _module('/others', 'Others')),
        ],
      ),
      container: container,
      surface: const Size(480, 800),
      frames: 8,
    );

    Color? colorOf(String label) => tester
        .widget<AutoSizeText>(
          find.byWidgetPredicate((w) => w is AutoSizeText && w.data == label),
        )
        .style
        ?.color;
    expect(colorOf('Feed'), ColorConstants.main);
    expect(colorOf('Others'), ColorConstants.background);

    // Opening another module updates the rendered path; the selection follows
    // it even though the forwarded path stays on /others.
    renderedPathListenable.value = '/vote';
    await settle(tester, frames: 8);
    expect(colorOf('Vote'), ColorConstants.main);
    expect(colorOf('Feed'), ColorConstants.background);
  });
}
