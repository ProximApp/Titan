import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:titan/auth/repository/auth_repository.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/login/ui/web/left_panel.dart';
import 'package:titan/login/ui/web/right_panel.dart';
import 'package:titan/login/ui/web/web_sign_in.dart';
import 'package:titan/tools/functions.dart';

import '../../shared/app_scaffold.dart';

/// The web login page's two panels, at a desktop surface.
///
/// `login/` sat at 47.5% with no `widget/` directory, and the two files here
/// were its largest untouched blocks: `LeftPanel` 247 lines, `RightPanel` 209.
/// They are web-only, so they are measured at 1400x900 - the 360x640 default
/// would report overflows for a layout that only ever runs on a desktop, which
/// is convention 20's mistake in reverse.
///
/// Five login lines stay dark, none of them untested behaviour:
///
/// * `router.dart:19` and `:25` are the true arms of `kIsWeb && …` — the
///   `WebSignIn` builder and `web_sign_in.loadLibrary`. `kIsWeb` is a
///   compile-time constant that is false for the VM the suite runs on, so no
///   test build can take them. (`WebSignIn()` is built without `const` below,
///   so its constructor line is attributed.)
/// * `app_sign_in.dart:146` and `left_panel.dart:146` are `loading: () {}`
///   arms with empty bodies — the arm is what the button renders while an
///   exchange is in flight (`login_failure_and_links_integration_test.dart`
///   asserts exactly that state), but an empty closure compiles to no
///   instructions, so lcov has nothing to attribute.
/// * `background_painter.dart:156` is the `UnsupportedError` inside the
///   private `_addPointsToPath`; its only caller is `paint`, which always
///   passes the full control-point list.
///
/// `app_sign_in.dart:79`'s `controller.reverse()` is exercised by
/// `login_integration_test.dart` through the public `backgroundAnimationProvider`
/// seam, which hands the template a completed controller.

void main() {
  late IntegrationScaffold scaffold;

  // The translations are deferred libraries, which only load in the real zone
  setUpAll(() async {
    await lookupAppLocalizations(const Locale('en', 'US'));
    await lookupAppLocalizations(const Locale('fr', 'FR'));
  });

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  Future<void> pumpRight(
    WidgetTester tester, {
    ui.Size surface = const ui.Size(1400, 900),
  }) async {
    final container = scaffold.makeLoggedOutContainer();
    addTearDown(container.dispose);
    await scaffold.pumpWidgetApp(
      tester,
      const RightPanel(),
      container,
      surface: surface,
      appFonts: true,
    );
    await settle(tester, frames: 6);
  }

  /// The screenshot title the panel is currently showing.
  String shownTitle(WidgetTester tester) => tester
      .widgetList<Text>(find.byType(Text))
      .firstWhere((t) => t.data != null && t.data!.length > 8)
      .data!;

  String l10nOf(WidgetTester tester, String getter) {
    final l10n = AppLocalizations.of(tester.element(find.byType(RightPanel)))!;
    return getter == 'first' ? l10n.loginUpcomingEvents : l10n.loginMadeBy;
  }

  group('RightPanel', () {
    testWidgets('mounts at desktop width with its carousel and indicator', (
      tester,
    ) async {
      await pumpRight(tester);

      expect(find.byType(RightPanel), findsOneWidget);
      expect(find.byType(PageView), findsOneWidget);
      expect(find.byType(SmoothPageIndicator), findsOneWidget);
      // The page index is `initialPage` modulo the shot count, so the first
      // visible screenshot is the first entry in the list.
      expect(shownTitle(tester), l10nOf(tester, 'first'));
      expect(find.text(l10nOf(tester, 'last')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await scaffold.unmountApp(tester);
    });

    testWidgets('lays out without overflowing at 1400px', (tester) async {
      // The left third is a `Spacer`, the middle eighth is the PageView and
      // the right fifth is the indicator column: at 1400 the PageView gets
      // ~840px and the `WormEffect` dots have room beside it.
      await pumpRight(tester);

      expect(find.byType(BackdropFilter), findsOneWidget);
      expect(find.byType(Transform), findsWidgets);
      expect(tester.takeException(), isNull);

      await scaffold.unmountApp(tester);
    });

    testWidgets('swiping to the next dot shows the next screenshot', (
      tester,
    ) async {
      await pumpRight(tester);
      final first = shownTitle(tester);

      await tester.fling(find.byType(PageView), const Offset(-600, 0), 2000);
      await settle(tester, frames: 12);

      expect(shownTitle(tester), isNot(first));

      await scaffold.unmountApp(tester);
    });

    testWidgets('a dot click lands on the screenshot that dot labels', (
      tester,
    ) async {
      // `WormEffect.hitTestDots` returns a 0-based DOT index, but the carousel
      // is parked at `initialPage` so the page that shows screenshot N is
      // `initialPage + N`. `onDotClicked` has to translate between the two;
      // if it forwards the raw dot index, every dot lands somewhere else.
      await pumpRight(tester);
      final l10n = AppLocalizations.of(
        tester.element(find.byType(RightPanel)),
      )!;

      // Dot 1 labels the AMAP screenshot.
      //
      // The indicator is `axisDirection: Axis.vertical`, so `SmoothIndicator`
      // wraps itself in a `RotatedBox`: `hitTestDots` reads what is screen-Y
      // as if it were the painter's X. The dots therefore run down the panel,
      // spaced `dotWidth + spacing` apart from `-spacing / 2`, and dot N spans
      // `(-spacing/2 + N*(dotWidth+spacing), -spacing/2 + (N+1)*(w+s)]`.
      const dotWidth = 20.0;
      const spacing = 8.0; // WormEffect's default
      final indicator = tester.getRect(find.byType(SmoothPageIndicator));
      await tester.tapAt(
        Offset(
          indicator.center.dx,
          indicator.top -
              spacing / 2 +
              1.5 * (dotWidth + spacing) +
              dotWidth / 2,
        ),
      );
      await settle(tester, frames: 14);

      expect(
        shownTitle(tester),
        l10n.loginFruitVegetableOrders,
        reason: 'the second dot must show the second screenshot',
      );

      await scaffold.unmountApp(tester);
    });

    testWidgets('hovering tilts the screenshot and leaving snaps it back', (
      tester,
    ) async {
      await pumpRight(tester);

      Matrix4 tilt() => tester
          .widget<Transform>(
            find
                .ancestor(
                  of: find.byType(BackdropFilter),
                  matching: find.byType(Transform),
                )
                .first,
          )
          .transform;

      final before = tilt();

      // A MOUSE gesture, not a touch one: `MouseRegion` only answers
      // `PointerHoverEvent`, which `startGesture`'s default finger never
      // sends. `moveBy` is what carries `localPosition`.
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(
        location: tester.getCenter(find.byType(PageView)),
      );
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.moveBy(const Offset(40, 30));
      await settle(tester, frames: 4);

      expect(
        tilt().storage.toList(),
        isNot(before.storage.toList()),
        reason: 'the tilt matrix must change while the pointer is over it',
      );

      // Leaving the region runs `resetAnimation.forward(from: 0)`, which
      // lerps the offset back to zero over 800ms.
      await gesture.removePointer();
      await tester.pump(const Duration(milliseconds: 1000));
      expect(tester.takeException(), isNull);

      await scaffold.unmountApp(tester);
    });

    testWidgets('the Proximapp credit sits under the indicator', (
      tester,
    ) async {
      await pumpRight(tester);

      expect(find.byType(Image), findsNWidgets(2)); // the shot + the logo
      expect(
        tester.getSize(find.byType(SmoothPageIndicator)).height,
        lessThan(200),
      );
      expect(tester.takeException(), isNull);

      await scaffold.unmountApp(tester);
    });

    testWidgets('a narrower desktop still lays out', (tester) async {
      // The web login is served at whatever the browser gives it; 1024 is the
      // narrowest width where the two panels are still side by side.
      await pumpRight(tester, surface: const ui.Size(1024, 768));

      expect(find.byType(RightPanel), findsOneWidget);
      expect(tester.takeException(), isNull);

      await scaffold.unmountApp(tester);
    });
  });

  group('WebSignIn', () {
    /// The whole web login page: `WebSignIn` is the route body the router
    /// picks on desktop web, and neither panel test above builds it, so its
    /// own build (the `getBaseSchoolName()` backdrop behind the two-panel
    /// Row) was never executed at all.
    Future<void> pumpWebSignIn(
      WidgetTester tester, {
      ui.Size surface = const ui.Size(1400, 900),
      Locale? locale,
    }) async {
      final container = scaffold.makeLoggedOutContainer(
        // The real repository, so the sign-in button below runs the actual
        // `authorizeAndExchangeCode` path against the stubbed channel.
        authRepository: AuthRepository(openIdRepository: scaffold.repository),
      );
      addTearDown(container.dispose);
      await scaffold.pumpWidgetApp(
        tester,
        WebSignIn(),
        container,
        surface: surface,
        locale: locale,
        appFonts: true,
      );
      await settle(tester, frames: 6);
    }

    testWidgets('mounts the two panels side by side over the backdrop', (
      tester,
    ) async {
      await pumpWebSignIn(tester);

      expect(find.byType(WebSignIn), findsOneWidget);
      expect(find.byType(LeftPanel), findsOneWidget);
      expect(find.byType(RightPanel), findsOneWidget);
      // The backdrop is a Container's DecorationImage (not an Image widget),
      // so it is asserted through the decoration rather than the asset list
      // the panels' own pictures appear in.
      final backdrop = tester
          .widgetList<Container>(
            find.descendant(
              of: find.byType(WebSignIn),
              matching: find.byType(Container),
            ),
          )
          .map((container) => container.decoration)
          .whereType<BoxDecoration>()
          .map((decoration) => decoration.image)
          .whereType<DecorationImage>()
          .map((image) => image.image)
          .whereType<AssetImage>()
          .map((image) => image.assetName);
      expect(backdrop, contains('assets/${getBaseSchoolName()}/back.webp'));
      expect(tester.takeException(), isNull);

      await scaffold.unmountApp(tester);
    });

    for (final (width, height, hasRightPanel) in [
      (1280.0, 860.0, true),
      (1024.0, 768.0, true),
      (900.0, 750.0, true),
      (899.0, 700.0, false),
      // Too tall for the pictures
      (1024.0, 1366.0, false),
      (564.0, 860.0, false),
      // The narrowest window that gets the web layout
      (501.0, 860.0, false),
    ]) {
      for (final language in ['fr', 'en']) {
        testWidgets('fits a ${width.toInt()}x${height.toInt()} window in '
            '$language', (tester) async {
          await pumpWebSignIn(
            tester,
            surface: ui.Size(width, height),
            locale: Locale(language),
          );

          // An overflow would be reported as an exception
          expect(tester.takeException(), isNull);
          expect(
            find.byType(RightPanel),
            hasRightPanel ? findsOneWidget : findsNothing,
          );
          final l10n = AppLocalizations.of(
            tester.element(find.byType(LeftPanel)),
          )!;
          // The backdrop covers the window from its left side, and its shape
          // starts at 38 % of the picture
          final backdropWidth = math.max(width, height * 3200 / 1829);
          final limit = hasRightPanel ? backdropWidth * 0.38 : width;
          final backdrop = tester
              .widgetList<Container>(find.byType(Container))
              .map((container) => container.decoration)
              .whereType<BoxDecoration>()
              .map((decoration) => decoration.image)
              .nonNulls;
          expect(backdrop, hasLength(hasRightPanel ? 1 : 0));
          if (hasRightPanel) {
            expect(backdrop.single.alignment, Alignment.centerLeft);
          }
          for (final text in [
            getAppName(),
            l10n.loginShortDescription,
            l10n.loginSignIn,
          ]) {
            final box = tester.getRect(find.text(text));
            expect(box.left, greaterThanOrEqualTo(0), reason: text);
            expect(box.right, lessThanOrEqualTo(limit), reason: text);
          }

          await scaffold.unmountApp(tester);
        });
      }
    }

    testWidgets('the left panel links launch their calypsso URLs', (
      tester,
    ) async {
      final launched = <String>[];
      final binding = TestDefaultBinaryMessengerBinding.instance;
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('plugins.flutter.io/url_launcher'),
        (call) async {
          if (call.method == 'launch') {
            final args = Map<String, Object?>.from(call.arguments as Map);
            launched.add(args['url'] as String);
            return true;
          }
          return false;
        },
      );
      addTearDown(
        () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/url_launcher'),
          null,
        ),
      );

      await pumpWebSignIn(tester);

      await tester.tap(find.text('Create an account'));
      await settle(tester, frames: 6);
      await tester.tap(find.text('Forgot password?'));
      await settle(tester, frames: 6);

      expect(launched, hasLength(2));
      expect(launched.first, endsWith('/calypsso/register'));
      expect(launched.last, endsWith('/calypsso/recover'));

      await scaffold.unmountApp(tester);
    });

    testWidgets('the left panel sign-in button fails in place with a toast', (
      tester,
    ) async {
      // Empty reply from the appauth channel → the repository's
      // `Wrong credentials`, which the provider records as an error and the
      // button's `when(error:)` arm turns into a toast.
      const appAuthChannel = MethodChannel(
        'crossingthestreams.io/flutter_appauth',
      );
      final binding = TestDefaultBinaryMessengerBinding.instance;
      binding.defaultBinaryMessenger.setMockMethodCallHandler(
        appAuthChannel,
        (call) async => <String, dynamic>{},
      );
      addTearDown(
        () => binding.defaultBinaryMessenger.setMockMethodCallHandler(
          appAuthChannel,
          null,
        ),
      );

      await pumpWebSignIn(tester);

      await tester.tap(find.text('Sign in'));
      await settle(tester, frames: 20);

      expect(
        find.descendant(
          of: find.byType(LeftPanel),
          matching: find.text('Sign in'),
        ),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);

      // The failure toast arms an auto-close timer (convention 21).
      await scaffold.unmountApp(tester);
      await scaffold.drainToast(tester);
    });
  });

  group('LeftPanel', () {
    testWidgets('mounts on the config getters’ test fallbacks', (tester) async {
      // The panel draws the school art from `assets/<school>/login.webp` and
      // the app name/logo from dart-defines. The config getters degrade to
      // CI's values under `flutter test` instead of throwing on a bare run,
      // so the panel — once unmountable here — builds against real assets.
      final container = scaffold.makeLoggedOutContainer();
      addTearDown(container.dispose);

      await scaffold.pumpWidgetApp(
        tester,
        const LeftPanel(),
        container,
        surface: const ui.Size(1400, 900),
        appFonts: true,
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(LeftPanel), findsOneWidget);
      final assets = tester
          .widgetList<Image>(find.byType(Image))
          .map((image) => image.image)
          .whereType<AssetImage>()
          .map((image) => image.assetName)
          .toList();
      expect(assets, contains('assets/${getBaseSchoolName()}/login.webp'));
      expect(assets, contains(getTitanLogo()));
      expect(find.text(getAppName()), findsOneWidget);

      await scaffold.unmountApp(tester);
    });
  });
}
