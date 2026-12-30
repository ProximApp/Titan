import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_platform_interface/firebase_core_platform_interface.dart';
import 'package:firebase_messaging_platform_interface/firebase_messaging_platform_interface.dart';
import 'package:local_auth_platform_interface/local_auth_platform_interface.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cryptography_plus/cryptography_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:toastification/toastification.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:titan/auth/providers/openid_provider.dart';
import 'package:titan/auth/repository/auth_repository.dart';
import 'package:titan/booking/providers/user_manager_list_provider.dart';
import 'package:titan/generated/openapi.models.swagger.dart' as models;
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/mypayment/providers/bank_account_holder_provider.dart';
import 'package:titan/tools/ui/layouts/refresher.dart';
import 'package:titan/mypayment/providers/invoice_list_provider.dart';
import 'package:titan/mypayment/providers/key_service_provider.dart';
import 'package:titan/mypayment/providers/my_stores_provider.dart';
import 'package:titan/mypayment/providers/selected_structure_provider.dart';
import 'package:titan/mypayment/providers/store_sellers_list_provider.dart';
import 'package:titan/mypayment/providers/structure_list_provider.dart';
import 'package:titan/admin/providers/all_group_list_provider.dart';
import 'package:titan/admin/providers/my_association_list_provider.dart';
import 'package:titan/loan/providers/user_loaner_list_provider.dart';
import 'package:titan/loan/providers/loaner_id_provider.dart';
import 'package:titan/mypayment/tools/key_service.dart';
import 'package:titan/navigation/providers/navbar_animation.dart';
import 'package:titan/tools/providers/rendered_path_provider.dart';
import 'package:titan/navigation/providers/should_setup_provider.dart';
import 'package:titan/purchases/providers/seller_list_provider.dart';
import 'package:titan/router.dart';
import 'package:titan/service/class/firebase_toke_expiration.dart';
import 'package:titan/service/providers/firebase_token_expiration_provider.dart';
import 'package:titan/service/providers/firebase_token_provider.dart';
import 'package:titan/super_admin/providers/permission_name_list_provider.dart';
import 'package:titan/tools/ui/layouts/app_template.dart';
import 'package:titan/super_admin/providers/permissions_list_provider.dart';
import 'package:titan/tools/logs/log.dart';
import 'package:titan/tools/logs/logger.dart';
import 'package:titan/tools/logs/logger_output.dart';
import 'package:titan/tools/repository/repository.dart';
import 'package:titan/user/providers/user_provider.dart';
import 'package:titan/version/providers/minimal_hyperion_version_provider.dart';
import 'package:titan/version/providers/titan_version_provider.dart';
import 'package:titan/version/providers/version_verifier_provider.dart';

import 'page_module_guard.dart';
import 'repository_test_support.dart';
import 'repository_stubs.dart' as repository_stubs;
import 'mock_openapi.dart';

export 'repository_test_support.dart'
    show chopperResponse, chopperListResponse, chopperResponseVoid;
export 'url_launcher_stub.dart';

/// The camera never runs under the test binding: every mobile_scanner
/// controller is driven by MobileScannerPlatform.instance, so replacing the
/// platform with this fake both boots any scanner surface (start returns a
/// granted-permission view state) and lets a test inject a scan result onto
/// the real barcode stream the app's ScannerState listens to.
///
/// The MobileScanner widget renders whatever buildCameraView() returns, so
/// a blank box stands in for the camera texture. Install with
/// `MobileScannerPlatform.instance = FakeMobileScannerPlatform()` (and
/// restore the previous instance in tearDown) BEFORE pumping the page.
/// The scan flow's 5s anti-double-scan gate compares DateTime.now()
/// (wall clock, unaffected by fake-async pumps) — clear
/// lastTimeScannedProvider instead of pumping time.
class FakeMobileScannerPlatform extends MobileScannerPlatform {
  FakeMobileScannerPlatform({this.permissionDenied = false});

  /// When true, `start()` answers the way the real platform does without a
  /// camera grant: a `permissionDenied` [MobileScannerException]. The
  /// controller then reports `hasCameraPermission == false`, which is what the
  /// scan page's own permission dialog waits for.
  final bool permissionDenied;

  final _barcodes = StreamController<BarcodeCapture?>.broadcast();
  int startCount = 0;
  int stopCount = 0;

  void emitScan(String rawValue) {
    _barcodes.add(BarcodeCapture(barcodes: [Barcode(rawValue: rawValue)]));
  }

  /// A frame the camera really emits: a `Barcode` whose value never decoded,
  /// so `rawValue` is null. The scanner must skip it, not dereference it.
  void emitUndecodedFrame() {
    _barcodes.add(BarcodeCapture(barcodes: [Barcode()]));
  }

  @override
  Stream<BarcodeCapture?> get barcodesStream => _barcodes.stream;

  @override
  Stream<TorchState> get torchStateStream => const Stream.empty();

  @override
  Stream<double> get zoomScaleStateStream => const Stream.empty();

  @override
  Future<MobileScannerViewAttributes> start(StartOptions options) async {
    startCount++;
    if (permissionDenied) {
      throw const MobileScannerException(
        errorCode: MobileScannerErrorCode.permissionDenied,
        errorDetails: MobileScannerErrorDetails(message: 'denied in test'),
      );
    }
    return MobileScannerViewAttributes(
      cameraDirection: CameraFacing.back,
      currentTorchMode: TorchState.unavailable,
      size: ui.Size(1280, 720),
      numberOfCameras: 2,
    );
  }

  @override
  Future<void> stop() async {
    stopCount++;
  }

  @override
  Future<void> pause() async {}

  @override
  Future<void> toggleTorch() async {}

  @override
  Future<void> updateScanWindow(ui.Rect? window) async {}

  @override
  Future<void> resetZoomScale() async {}

  @override
  Future<void> setZoomScale(double zoomScale) async {}

  @override
  Future<void> setFocusPoint(ui.Offset position) async {}

  @override
  Future<void> dispose() async {}

  @override
  Future<BarcodeCapture?> analyzeImage(
    String path, {
    List<BarcodeFormat> formats = const <BarcodeFormat>[],
  }) async => null;

  @override
  Widget buildCameraView() => const SizedBox.expand();

  @override
  Future<Set<CameraLensType>> getSupportedLenses({
    CameraFacing? facing,
  }) async => const {};

  @override
  Future<CameraLensType?> getBestCloseRangeScanningLens({
    CameraFacing facing = CameraFacing.back,
  }) async => null;
}

/// firebase_core's platform side. `Firebase.initializeApp()` and
/// `FirebaseMessaging.instance` both need a default app to exist —
/// Firebase.app() throws `[core/no-app]` otherwise, and no test has one,
/// because main() initializes Firebase outside any test's reach.
class FakeFirebaseCore extends FirebasePlatform {
  FirebaseAppPlatform? _app;

  @override
  Future<FirebaseAppPlatform> initializeApp({
    String? name,
    FirebaseOptions? options,
  }) async {
    final app = FirebaseAppPlatform(
      name ?? defaultFirebaseAppName,
      options ??
          const FirebaseOptions(
            apiKey: 'fake-api-key',
            appId: '1:1:fake:1',
            messagingSenderId: '0',
            projectId: 'fake-project',
          ),
    );
    _app = app;
    return app;
  }

  /// FirebaseMessaging.instance resolves the default app through here, so a
  /// fake that only implemented initializeApp would still throw `[core/no-app]`
  /// the moment anything touched Firebase.app().
  @override
  FirebaseAppPlatform app([String name = defaultFirebaseAppName]) {
    final app = _app;
    if (app == null || app.name != name) {
      throw StateError('No fake Firebase App "$name" has been created.');
    }
    return app;
  }

  @override
  List<FirebaseAppPlatform> get apps =>
      _app == null ? const [] : <FirebaseAppPlatform>[_app!];
}

/// firebase_messaging's platform side: answers the permission prompt and the
/// token request, and counts the token calls so a test can assert that the
/// token came from the platform and not from a provider override. Everything
/// else keeps the interface's UnimplementedError default.
/// local_auth's `authenticate()` is a method channel to the OS biometric
/// prompt, which does not exist in a test env. The pay and fund confirm
/// buttons call it on every submit, so the flows need a platform fake whose
/// answer a test can flip per case (denied / accepted).
class FakeLocalAuth extends LocalAuthPlatform {
  FakeLocalAuth(this.authenticateResult);

  /// What `authenticate()` resolves to. `false` is the "user cancelled"
  /// outcome the confirm buttons turn into an error toast.
  final bool authenticateResult;
  int authenticateCalls = 0;
  final List<String> reasons = [];

  @override
  Future<bool> authenticate({
    required String localizedReason,
    required Iterable<AuthMessages> authMessages,
    AuthenticationOptions options = const AuthenticationOptions(),
  }) async {
    authenticateCalls++;
    reasons.add(localizedReason);
    return authenticateResult;
  }

  @override
  Future<bool> deviceSupportsBiometrics() async => authenticateResult;

  @override
  Future<bool> isDeviceSupported() async => authenticateResult;
}

/// Installs [fake] as local_auth's platform for the current test.
void stubLocalAuth(FakeLocalAuth fake) {
  LocalAuthPlatform.instance = fake;
}

class FakeFirebaseMessaging extends FirebaseMessagingPlatform {
  FakeFirebaseMessaging(this.status);

  final AuthorizationStatus status;
  int tokenCalls = 0;
  int registerCalls = 0;

  @override
  Future<String?> getToken({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async {
    tokenCalls++;
    return 'fake-fcm-token';
  }

  /// `FirebaseMessaging.instance.register()` — what the background handler
  /// awaits now that `getToken()`'s unused value is gone.
  @override
  Future<void> register({
    String? vapidKey,
    String? serviceWorkerScriptPath,
  }) async {
    registerCalls++;
  }

  /// FirebaseMessaging's constructor goes through instanceFor →
  /// delegateFor().setInitialValues(), so a fake that only overrides the two
  /// methods under test still throws UnimplementedError on first use.
  @override
  FirebaseMessagingPlatform delegateFor({required FirebaseApp app}) => this;

  @override
  FirebaseMessagingPlatform setInitialValues({bool? isAutoInitEnabled}) => this;

  @override
  Future<NotificationSettings> requestPermission({
    bool alert = true,
    bool announcement = false,
    bool badge = true,
    bool carPlay = false,
    bool criticalAlert = false,
    bool provisional = false,
    bool sound = true,
    bool providesAppNotificationSettings = false,
  }) async => NotificationSettings(
    alert: AppleNotificationSetting.enabled,
    announcement: AppleNotificationSetting.enabled,
    authorizationStatus: status,
    badge: AppleNotificationSetting.enabled,
    carPlay: AppleNotificationSetting.notSupported,
    criticalAlert: AppleNotificationSetting.disabled,
    lockScreen: AppleNotificationSetting.enabled,
    notificationCenter: AppleNotificationSetting.enabled,
    providesAppNotificationSettings: providesAppNotificationSettings
        ? AppleNotificationSetting.enabled
        : AppleNotificationSetting.disabled,
    showPreviews: AppleShowPreviewSetting.whenAuthenticated,
    sound: AppleNotificationSetting.enabled,
    timeSensitive: AppleNotificationSetting.disabled,
  );
}

/// Installs the messaging fake and returns it. No teardown: the platform
/// instance is process-global, every file that needs it runs in its own
/// isolate, and there is no meaningful previous value to restore (reading it
/// would construct the MethodChannel implementation just to throw it away).
FakeFirebaseMessaging stubFirebaseMessaging(AuthorizationStatus status) {
  final fake = FakeFirebaseMessaging(status);
  FirebaseMessagingPlatform.instance = fake;
  return fake;
}

/// Mirrors the private channel of flutter_local_notifications' platform
/// implementations. Returns the live list of every call the plugin made
/// through it, in order (initialize / show / periodicallyShow / cancel /
/// createNotificationChannelGroup / pendingNotificationRequests /
/// getActiveNotifications), so a test can assert on the plugin's behaviour
/// without the platform. Lives here because the service wrapper, the
/// background FCM handler and the notification-settings tests all drive the
/// same channel.
const MethodChannel _localNotificationsChannel = MethodChannel(
  'dexterous.com/flutter/local_notifications',
);

List<MethodCall> stubLocalNotificationsChannel({
  List<Map<String, Object?>> pending = const [],
  List<Map<String, Object?>> active = const [],
}) {
  final calls = <MethodCall>[];
  TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(_localNotificationsChannel, (call) async {
        calls.add(call);
        switch (call.method) {
          case 'initialize':
            return true;
          case 'pendingNotificationRequests':
            return pending;
          case 'getActiveNotifications':
            return active;
          default:
            return null;
        }
      });
  addTearDown(
    () => TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_localNotificationsChannel, null),
  );
  return calls;
}

/// Pumps a fixed number of frames for pages with a permanently-active
/// animation that never settle (see pumpApp's pumpAndSettle: false).
Future<void> settle(WidgetTester tester, {int frames = 12}) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 60));
  }
}

/// Pulls a `Refresher` down far enough to arm its refresh control and waits
/// for the callback to finish.
///
/// [tester.drag] will not do: it moves the whole distance in one jump, the
/// sliver springs back before the Cupertino control reaches its arm threshold
/// and `onRefresh` never runs (which is why several pages used to claim their
/// refresh body was untestable). Moving in small steps with a real frame
/// between them arms it. Pass [finder] to pick a specific `Refresher` when a
/// page nests more than one.
Future<void> pullToRefresh(
  WidgetTester tester, {
  Finder? finder,
  int steps = 24,
  double step = 24,
}) async {
  final gesture = await tester.startGesture(
    tester.getCenter(finder ?? find.byType(Refresher).first),
  );
  for (var i = 0; i < steps; i++) {
    await gesture.moveBy(Offset(0, step));
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
}

/// Every string on screen, in tree order — for assertions whose point is that
/// SOMETHING said this (an error, a validator message, a refusal) rather than
/// which widget carried it. Naming the widget makes such a test fail when the
/// label merely MOVES (row → column, `Text` → `RichText`); reading the strings
/// keeps the test about the behaviour.
///
/// Pass the list as the `reason:` of a failing expectation so the failure
/// prints what the user actually saw.
List<String> visibleTexts(WidgetTester tester) => tester
    .widgetList<Text>(find.byType(Text))
    .map((text) => text.data)
    .whereType<String>()
    .toList();

/// Case-insensitive "the screen mentions [needle] somewhere".
bool anyVisibleTextContains(WidgetTester tester, String needle) =>
    visibleTexts(tester)
        .any((text) => text.toLowerCase().contains(needle.toLowerCase()));

/// Scrolls [label] into view, taps it, then pumps [frames] — the
/// scrollUntilVisible + ensureVisible + tap + bounded-pump dance every form
/// test repeats by hand.
///
/// It also fixes the failure mode that dance hides: a typo'd or not-yet-built
/// label made `tester.tap` throw a bare "no widget found", so the assertion
/// reported the finder instead of the screen. The reason below prints the
/// visible strings.
///
/// Taps the FIRST match on purpose: forms repeat labels (a category row and
/// its total row both say "25.0€"), and the first is the one a user reaches.
Future<void> tapText(
  WidgetTester tester,
  String label, {
  int frames = 12,
  bool scroll = true,
}) async {
  final finder = find.text(label);
  expect(
    finder,
    findsWidgets,
    reason: 'no "$label" on screen; visible text: ${visibleTexts(tester)}',
  );
  if (scroll) {
    await tester.scrollUntilVisible(
      finder.first,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(finder.first);
  }
  await tester.tap(finder.first);
  await settle(tester, frames: frames);
}

/// Mounts ANY widget under the app's real shell at ANY size — the general
/// one-off counterpart to `IntegrationScaffold.pumpWidgetApp`, for tests
/// whose whole body is "this widget, this viewport".
///
/// The shell is the same one `pumpWidgetApp` builds — `ToastificationWrapper`
/// → a plain `MaterialApp` with the real l10n delegates and [widget] as
/// `home` — with `UncontrolledProviderScope` added only when [container] is
/// given, so a widget that reads no providers mounts without one. No router,
/// no AppTemplate, no convention 1/10/11 bookkeeping.
///
/// * [surface] — physical pixels at DPR 1 (logical == pixels), restored in
///   tearDown. Defaults to the 360x640 phone the sweeps measure against.
/// * [appFonts] — loads the bundled faces and stubs network images to a 1x1
///   PNG; defaults to true so text is measured with the device's glyphs.
///   An overflow at [surface] is fatal, which is the point.
/// * [locale] — pins the strings the widget resolves. A file that mounts a
///   locale for the first time must prime BOTH arb libraries in `setUpAll`
///   first: the deferred `loadLibrary()` behind `AppLocalizations` only
///   ever completes for the first genuine load in a file (see
///   localization_round_trip_test.dart).
/// * [frames] — frames [settle] pumps after mounting.
Future<void> pumpWidgetAt(
  WidgetTester tester,
  Widget widget, {
  ProviderContainer? container,
  // `ui.Size`, not `Size`: openapi.swagger.dart exports the amap slot enum
  // with a `Size` constant that shadows dart:ui's in this file.
  ui.Size surface = const ui.Size(360, 640),
  bool appFonts = true,
  Locale? locale,
  int frames = 4,
}) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  if (appFonts) {
    await loadAppFonts();
    stubNetworkImages();
  }
  Widget tree = ToastificationWrapper(
    child: MaterialApp(
      theme: appFonts ? appTheme : null,
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: const [Locale('en', 'US'), Locale('fr', 'FR')],
      home: Scaffold(body: widget),
    ),
  );
  if (container != null) {
    tree = UncontrolledProviderScope(container: container, child: tree);
  }
  await tester.pumpWidget(tree);
  await settle(tester, frames: frames);
}

/// A 1x1 transparent PNG - the smallest thing `Image.network` can decode.
final _onePixelPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
  'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

/// A real, decodable SVG — flutter_svg PARSES its body, so an `.svg` URL
/// answered with PNG bytes dies with "Invalid SVG data" instead of drawing.
final _realSvgBytes = utf8.encode(
  '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="24">'
  '<rect width="24" height="24" fill="#204550"/></svg>',
);

HttpOverrides? _imageOverrides;

/// Serves [_onePixelPng] for every image request.
///
/// `flutter_test` answers every HTTP request with a 400, so a widget that
/// builds an `Image.network` unconditionally - `LinkCard` draws its module
/// logo straight from a URL, with no provider to stub - dies with
/// `NetworkImageLoadException` before it lays out, which would make "no
/// overflow" true for the wrong reason. An `.svg` URL gets the PNG too;
/// `flutter_svg` fails to parse it and draws its placeholder, which is what
/// a broken asset looks like anyway.
void stubNetworkImages() {
  if (_imageOverrides != null) return;
  _imageOverrides = HttpOverrides.global = _PixelImageOverrides();
}

/// `implements` + `noSuchMethod` rather than `extends`: only [getUrl] is ever
/// called, and Dart lets the rest of the interface be absent that way.
class _PixelImageOverrides extends HttpOverrides {
  @override
  HttpClient createHttpClient(SecurityContext? context) => _PixelImageClient();
}

class _PixelImageClient implements HttpClient {
  @override
  noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('the card sweep only issues getUrl');

  /// `NetworkImage._sharedHttpClient` reads both of these off the client
  /// before it ever makes a request.
  @override
  bool autoUncompress = true;

  @override
  int? maxConnectionsPerHost = 6;

  @override
  Future<HttpClientRequest> getUrl(Uri url) async => _PixelRequest(url);

  /// `package:http`'s `IOClient.send` — the path flutter_svg's
  /// `SvgNetworkLoader` reaches — calls `openUrl`, not `getUrl`.
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _PixelRequest(url);

  /// flutter_svg disposes the client it opened as soon as its single
  /// request completes; closing must answer, not throw.
  @override
  Future<HttpClient> close({bool force = false}) async => this;
}

class _PixelRequest implements HttpClientRequest {
  _PixelRequest(this._url);

  final Uri _url;

  @override
  noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('the card sweep only closes the request');

  // `package:http`'s `IOClient.send` configures the request it just opened
  // and pipes the (empty) body through it before closing.
  @override
  bool followRedirects = true;

  @override
  int maxRedirects = 5;

  @override
  int contentLength = -1;

  @override
  bool persistentConnection = true;

  @override
  final HttpHeaders headers = _PixelHeaders();

  @override
  Future<void> addStream(Stream<List<int>> stream) => stream.drain<void>();

  @override
  Future<HttpClientResponse> close() async => _PixelResponse(_url);
}

/// Accepts every write and iterates as empty: the only calls on either
/// request's headers are `set` (the caller's) and `forEach` (the response's),
/// and a one-pixel answer carries no headers of its own.
class _PixelHeaders implements HttpHeaders {
  @override
  noSuchMethod(Invocation invocation) => null;
}

/// Only `statusCode`, `contentLength` and the byte stream are ever read, and
/// `listen` is routed through [noSuchMethod] rather than declared: its
/// `void Function(StreamEvent<List<int>>)` parameter type is not available
/// to this SDK's `dart:async`, and `Stream.value(...).listen` is a drop-in
/// for it at runtime.
class _PixelResponse implements HttpClientResponse {
  _PixelResponse(this._url);

  final Uri _url;

  /// `.svg` URLs get real SVG bytes; every other URL gets the one-pixel PNG
  /// the image loaders swallow.
  List<int> get _bytes =>
      _url.path.toLowerCase().endsWith('.svg') ? _realSvgBytes : _onePixelPng;

  @override
  noSuchMethod(Invocation invocation) {
    if (invocation.memberName == #listen) {
      final stream = Stream<List<int>>.value(_bytes);
      return Function.apply(
        stream.listen,
        invocation.positionalArguments,
        Map.of(invocation.namedArguments),
      );
    }
    throw UnimplementedError('the image loader reads ${invocation.memberName}');
  }

  @override
  int get statusCode => 200;

  @override
  String get reasonPhrase => 'OK';

  @override
  int get contentLength => _bytes.length;

  /// The image loader checks this before decoding.
  @override
  HttpHeaders get headers => _PngHeaders(_url);

  // `package:http`'s `IOClient.send` reads these off the response when it
  // builds its own: a one-pixel 200 never redirects and never came from a
  // persistent connection.
  @override
  bool get isRedirect => false;

  @override
  List<RedirectInfo> get redirects => const [];

  @override
  bool get persistentConnection => false;

  /// `consolidateHttpClientResponseBytes` branches on this.
  @override
  HttpClientResponseCompressionState compressionState =
      HttpClientResponseCompressionState.notCompressed;
}

/// `HttpHeaders` is abstract on the VM, and the loader only ever reads
/// `contentType` off it.
class _PngHeaders implements HttpHeaders {
  _PngHeaders(this._url);

  final Uri _url;

  @override
  noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  ContentType get contentType => _url.path.toLowerCase().endsWith('.svg')
      ? ContentType('image', 'svg+xml')
      : ContentType('image', 'png');

  /// `package:http`'s `IOClient.send` iterates the response headers into its
  /// own map; a one-pixel answer carries none, so iterating nothing is the
  /// truthful implementation — and it must not throw, which is what the
  /// `super.noSuchMethod` above would do.
  @override
  void forEach(void Function(String name, List<String> values) action) {}
}

/// The app's own font families, loaded from `assets/google_fonts/`.
///
/// `flutter_test` draws every glyph as a square of the font size, so the
/// default test font measures every localized label one to two times wider
/// than a device does. That is why convention 20 exists: an overflow under
/// the harness font is not evidence of a layout bug. Registering the REAL
/// faces turns the harness into a device-width oracle, which is the only way
/// a "mount it at 360 and fail on overflow" sweep can be trusted.
///
/// Lato is the body family — `main.dart` sets
/// `GoogleFonts.latoTextTheme(Theme.of(context).textTheme)`. Roboto is
/// declared in pubspec only so the web engine stops downloading it from
/// fonts.gstatic.com before the first paint. ElMessiri and Silkscreen are
/// bundled for the handful of `GoogleFonts.*` call sites (flappybird, and
/// one home page).
///
/// Only the weights actually bundled are registered; anything heavier is
/// faux-bolded by Skia, exactly as on device, where the font manifest
/// declares the same single face.
const Map<String, List<String>> appFontFiles = {
  'Lato': ['Lato-Regular.ttf', 'Lato-Bold.ttf'],
  'Roboto': ['Roboto-Regular.ttf'],
  'El Messiri': ['ElMessiri-Regular.ttf', 'ElMessiri-Bold.ttf'],
  'Silkscreen': ['Silkscreen-Regular.ttf', 'Silkscreen-Bold.ttf'],
};

/// `ThemeData` matching the app's, with Lato as the body family instead of
/// the harness font. Only `textTheme` is touched: the cards under test style
/// their own `Text`s with sizes and colours, and those merge with (and
/// therefore inherit the family from) this.
ThemeData get appTheme => ThemeData(
  useMaterial3: false,
  textTheme: Typography.material2021().black.apply(fontFamily: 'Lato'),
);

bool _appFontsLoaded = false;

/// Swallows the `fontsChange` system message `loadFontFromList` posts after
/// every font load (ours and `google_fonts`' own). Its relayout callback can
/// arrive after the last pump and leave a pending frame at teardown.
void _silenceFontChangeMessages() {
  TestWidgetsFlutterBinding.ensureInitialized();
  SystemChannels.system.setMessageHandler((message) async => null);
}

/// Registers [appFontFiles] with the engine. Idempotent, and safe to call
/// from every test that needs it — `FontLoader` replaces a family wholesale.
Future<void> loadAppFonts() async {
  if (_appFontsLoaded) return;
  _appFontsLoaded = true;
  _silenceFontChangeMessages();
  for (final entry in appFontFiles.entries) {
    final loader = FontLoader(entry.key);
    for (final name in entry.value) {
      final bytes = File('assets/google_fonts/$name').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  }
}

/// A structure the given user manages: myStructuresProvider matches on
/// managerUser.id, not managerUserId.
/// The real KeyService reads the APP_ID_PREFIX dart-define at construction
/// and throws without it, and reads secure storage for every getter. The
/// payment pages only need getKeyId() (the FutureBuilder in DevicesPage
/// dereferences it), so a fake with a configurable key id keeps every test
/// command free of build-specific defines.
///
/// It also answers `getKeyPair()` and `signMessage()`, because the pay
/// flow's QR modal is built from a REAL Ed25519 signature
/// (`getQRCodeContent` signs the payload and base64s the bytes). Leaving
/// those unimplemented would make `QrCode`'s FutureBuilder render its error
/// branch, and the whole point of that test is the QR appearing. The keys
/// are pure Dart — cryptography_plus has no platform side — so a real
/// in-memory pair is both cheaper and more honest than a stubbed signature.
class FakeKeyService extends Fake implements KeyService {
  FakeKeyService([this.keyId]);

  /// A plain mutable field so a test can reach the branches that read the key
  /// a SECOND time after the first read already passed — the pay confirm
  /// button re-reads `getKeyId()` after the biometric and refuses the QR when
  /// it has gone.
  String? keyId;

  final _algorithm = Ed25519();
  SimpleKeyPair? _keyPair;

  @override
  Future<String?> getKeyId() async => keyId;

  /// Null when [keyId] is null, mirroring the real service's "no device
  /// registered" answer rather than handing back a key nothing points at.
  @override
  Future<SimpleKeyPair?> getKeyPair() async {
    if (keyId == null) return null;
    return _keyPair ??= await _algorithm.newKeyPair();
  }

  /// The messages this fake has signed, oldest first, as strings: the pay
  /// flow jsonEncodes its envelope BEFORE signing, so
  /// `jsonDecode(signedMessages.last)` recovers the exact payload a seller's
  /// scanner receives — assert what the other side reads (convention 29).
  final List<String> signedMessages = [];

  /// The pair the flow's own [getKeyPair] produced — null exactly when
  /// [getKeyId] is null. A test verifying a signature the flow ALREADY
  /// produced needs this pair; minting a fresh one would prove nothing.
  SimpleKeyPair? get keyPairForTest => _keyPair;

  /// The devices page's registration chain: generate → save pair → save id,
  /// and `clear()` when the revoked device IS this one. Kept in memory so a
  /// test can read the persisted id back through the public [keyId] field —
  /// "did the flow actually save what it registered" without secure storage.
  /// The pair is the same in-memory one [getKeyPair] lazily mints, so the
  /// fake never claims a key nothing points at.
  @override
  Future<SimpleKeyPair> generateKeyPair() async {
    return _keyPair = await _algorithm.newKeyPair();
  }

  @override
  Future saveKeyPair(SimpleKeyPair keyPair) async {
    _keyPair = keyPair;
  }

  @override
  Future saveKeyId(String keyId) async {
    this.keyId = keyId;
  }

  @override
  Future<bool> clear() async {
    keyId = null;
    _keyPair = null;
    return true;
  }

  @override
  Future<Signature> signMessage(SimpleKeyPair keyPair, List<int> message) {
    signedMessages.add(utf8.decode(message, allowMalformed: true));
    return _algorithm.sign(message, keyPair: keyPair);
  }
}

/// The real Logger kicks off an async init() that REPLACES loggerOutput
/// (PrintLoggerOutput on web, FileLoggerOutput on IO); under tests that would
/// wipe the injected fake after the first await. The stub skips init and
/// serves the injected output from the start.
class _StubLogger extends Logger {
  _StubLogger(LoggerOutput output) {
    loggerOutput = output;
  }

  @override
  Future<void> init() async {}
}

/// Records what the logger actually handed to its output, so a test can tell
/// a line that was WRITTEN from one the logger's threshold silently dropped:
/// both look like a logger that was never called. Pair it with
/// [IntegrationScaffold.stubLoggerOutput].
class CapturingLoggerOutput implements LoggerOutput {
  final List<Log> logs = [];
  final List<Log> notifications = [];

  @override
  Future<void> init() async {}

  @override
  void writeLog(Log log) {
    if (log.level == LogLevel.notification) {
      notifications.add(log);
      return;
    }
    logs.add(log);
  }

  @override
  List<Log> getLogs() => logs;

  @override
  List<Log> getNotificationLogs() => notifications;

  @override
  void clearLogs() => logs.clear();

  @override
  void clearNotificationLogs() => notifications.clear();
}

/// The real verifier calls the backend through the repository; the middleware
/// only needs the data branch to decide the app is up to date.
class FakeVersionVerifierNotifier extends VersionVerifierNotifier {
  FakeVersionVerifierNotifier([this.minimalTitanVersionCode = 1]);

  /// What the backend demands at minimum. The old fake hardcoded 1, which
  /// paired with [FakeTitanVersionNotifier]'s 999 to pin
  /// `minimalTitanVersionCode <= titanVersion` — and with it UpdatePage —
  /// shut (ledger #55).
  final int minimalTitanVersionCode;

  @override
  AsyncValue<CoreInformation> build() => AsyncValue.data(
    CoreInformation(
      ready: true,
      version: '1.0.0',
      minimalTitanVersionCode: minimalTitanVersionCode,
    ),
  );
}

/// The boot screen's LoadingPage answers to this notifier's `when`: on data it
/// routes to the update page, the login page, or the forwarded path, so a test
/// that wants to observe its spinner has to keep it unresolved.
class FakeHoldingVersionVerifierNotifier extends VersionVerifierNotifier {
  @override
  AsyncValue<CoreInformation> build() => AsyncValue<CoreInformation>.loading();
}

/// The state neither shipped fake could produce: the `error:` arm that
/// AuthenticatedMiddleware and LoadingPage both route to `/no_internet`
/// (ledger #55). [recoversOnRetry] decides what the FIRST `loadVersion()` —
/// the one NoInternetPage's retry triggers through
/// `IsConnectedProvider.isInternet()` — does to the state: the default
/// leaves it exactly as it found it, so the page's "still offline" branch
/// holds; `true` flips it to data so a test can watch the recovery.
class FakeFailingVersionVerifierNotifier extends VersionVerifierNotifier {
  FakeFailingVersionVerifierNotifier({
    required this.recoversOnRetry,
    this.minimalTitanVersionCode = 1,
  });

  final bool recoversOnRetry;
  final int minimalTitanVersionCode;

  @override
  AsyncValue<CoreInformation> build() => AsyncValue.error(
    StateError('version verification failed (failVersionVerifier)'),
    StackTrace.current,
  );

  @override
  Future<AsyncValue<CoreInformation>> loadVersion() async {
    if (recoversOnRetry) {
      state = AsyncValue.data(
        CoreInformation(
          ready: true,
          version: '1.0.0',
          minimalTitanVersionCode: minimalTitanVersionCode,
        ),
      );
      return state;
    }
    return state;
  }
}

/// The real notifier calls PackageInfo.fromPlatform(), which has no platform
/// channel in tests; the middleware only needs an int to compare against the
/// backend's minimal version.
class FakeTitanVersionNotifier extends TitanVersionNotifier {
  FakeTitanVersionNotifier([this.value = 999]);

  /// The client's own version. 999 keeps every version gate open; a test
  /// pinning the update branch passes 1 (ledger #55).
  final int value;

  @override
  int build() => value;
}

/// The Hyperion minimum without the real notifier's storage round-trip:
/// `build()` answers directly, so a read right after construction works.
class _FakeMinimalHyperionVersionNotifier
    extends MinimalHyperionVersionNotifier {
  _FakeMinimalHyperionVersionNotifier(this.value);

  final String value;

  @override
  String build() => value;
}

/// The real provider derives the session from the OIDC token storage, which
/// does not exist in the test environment; the flow under test needs a user
/// that is already signed in.
/// The real notifier calls getTokenFromStorage() on build, which hits the
/// repository; the signed-out login page only needs the loading state to be
/// resolved so no unstubbed repo call fires.
class FakeOpenIdTokenNotifier extends OpenIdTokenProvider {
  @override
  AsyncValue<models.TokenResponse> build() =>
      AsyncValue.error('no token in tests', StackTrace.empty);
}

/// [authTokenProvider] pinned to a VALID session — the signed-in half of the
/// sign-out flow. Every other fake in this file either errors (signed out) or
/// pins `isLoggedInProvider` directly, and neither can show a session ENDING:
/// the point of that test is that the real derivation flips from true to
/// false when `deleteToken()` runs. Inheriting from the real notifier is what
/// keeps `deleteToken`, `refreshAccessToken` and the state transitions under
/// test instead of mocked away.
class FakeDataOpenIdTokenNotifier extends OpenIdTokenProvider {
  FakeDataOpenIdTokenNotifier(this.token);

  final models.TokenResponse token;

  @override
  AsyncValue<models.TokenResponse> build() => AsyncValue.data(token);
}

/// The real notifier fetches the user from the backend; the module catalog
/// only needs the user record to compute the granted module roots.
class FakeAsyncUserNotifier extends UserNotifier {
  FakeAsyncUserNotifier(this.user);

  final CoreUser user;

  @override
  AsyncValue<CoreUser> build() => AsyncValue.data(user);
}

/// asyncUserProvider in its error state — the arm LoadingPage answers with
/// `QR.to(LoginRouter.root)`. The real notifier only lands there through an
/// unstubbed usersMeGet, and no shipped fake could hold it there.
class FailingAsyncUserNotifier extends UserNotifier {
  @override
  AsyncValue<CoreUser> build() =>
      AsyncValue.error('user unavailable in tests', StackTrace.empty);
}

/// The real notifiers fetch the permission catalog; the module catalog only
/// needs the loading state resolved.
class FakePermissionsNamesListNotifier extends PermissionsNamesListNotifier {
  FakePermissionsNamesListNotifier([this.names = const []]);

  /// The permission names the catalog lists (`<module>.access_<module>`); the
  /// map is keyed by both the full name and the bare `access_<module>` grant.
  final List<String> names;

  @override
  AsyncValue<List<String>> build() => AsyncValue.data(names);
}

class FakePermissionsNotifier extends PermissionsNotifier {
  FakePermissionsNotifier([this.permissions = const []]);

  /// The grants the backend returns for this user.
  final List<CorePermission> permissions;

  @override
  AsyncValue<List<CorePermission>> build() => AsyncValue.data(permissions);
}

/// The real notifier reads the shared preferences cache; the notification
/// setup only needs a never-expiring record to skip re-registering tokens.
class FakeFirebaseTokenExpirationNotifier
    extends FirebaseTokenExpirationNotifier {
  @override
  FirebaseTokenExpiration build() => FirebaseTokenExpiration(
    'me',
    DateTime.now().add(const Duration(days: 30)),
  );
}

/// Pre-seeds the associations the signed-in user is a member of: the advert
/// admin gate (isUserAMemberOfAnAssociationProvider), the advert
/// AssociationBar and AdminAdvertCard derive from this list without backend
/// calls (the real notifier fires associationsMeGet).
class FakeMyAssociationListNotifier extends MyAssociationListNotifier {
  FakeMyAssociationListNotifier(this.associations);

  final List<Association> associations;

  @override
  AsyncValue<List<Association>> build() => AsyncValue.data(associations);
}

/// Pre-seeds the structures the user manages: isStructureAdminProvider and
/// the structure-stores page derive from this list without backend calls.
class FakeStructureListNotifier extends StructureListNotifier {
  FakeStructureListNotifier(this.structures);

  final List<Structure> structures;

  @override
  AsyncValue<List<Structure>> build() => AsyncValue.data(structures);
}

/// Pre-seeds the bank account holder structure: the invoices-admin
/// AdminMiddleware gate reads it asynchronously at redirect time.
class FakeBankAccountHolderNotifier extends BankAccountHolderNotifier {
  FakeBankAccountHolderNotifier(this.holder);

  final Structure holder;

  @override
  AsyncValue<Structure> build() => AsyncValue.data(holder);
}

/// Pre-seeds the structure the admin is currently working on (the structure
/// stores and structure invoices pages render its name and filter on it).
class FakeSelectedStructureNotifier extends SelectedStructureNotifier {
  FakeSelectedStructureNotifier(this.structure);

  final Structure structure;

  @override
  Structure build() => structure;
}

/// Pre-seeds the invoice list so a test decides what the page renders.
/// The invoices pages now fetch on mount, so this is about content rather
/// than about the page ever leaving its loading branch.
class FakeInvoiceListNotifier extends InvoiceListNotifier {
  FakeInvoiceListNotifier(this.invoices);

  final List<Invoice> invoices;

  @override
  AsyncValue<List<Invoice>> build() => AsyncValue.data(invoices);
}

/// Pre-seeds the manager list for the signed-in user: isManagerProvider —
/// the booking manager-route gate — watches it asynchronously, so a deep
/// link would be bounced before the repository answer lands.
/// Pre-seeds the stores the user sells for: the tickets admin gate derives
/// canManageTicketEventsProvider from this list without backend calls.
class FakeMyStoresNotifier extends MyStoresNotifier {
  FakeMyStoresNotifier(this.stores);

  final List<models.UserStore> stores;

  @override
  AsyncValue<List<models.UserStore>> build() => AsyncValue.data(stores);
}

/// Pre-seeds the sellers of one store (the family member of the tickets
/// admin gate): Seller.canManageEvents decides whether AdminMiddleware
/// lets the user into the tickets admin routes.
class FakeStoreSellerListNotifier extends StoreSellerListNotifier {
  FakeStoreSellerListNotifier(super.storeId, this.sellers);

  final List<Seller> sellers;

  @override
  AsyncValue<List<Seller>> build() => AsyncValue.data(sellers);
}

/// Pre-seeds the sellers the user scans for: isPurchasesAdminProvider (the
/// purchases scan-route gate) watches sellerListProvider asynchronously —
/// pre-seeding makes the AdminMiddleware verdict deterministic instead of
/// racing cdrSellersGet, and the scan page renders these chips directly.
class FakePurchasesSellerListNotifier extends SellerListNotifier {
  FakePurchasesSellerListNotifier(this.sellers);

  final List<SellerComplete> sellers;

  @override
  AsyncValue<List<SellerComplete>> build() => AsyncValue.data(sellers);
}

/// The real provider defaults to true, which triggers the notification setup
/// (Firebase, local notifications) for signed-in users; none of that exists
/// in the test environment.
class FakeShouldSetupNotifier extends ShouldSetupProvider {
  @override
  bool build() => false;
}

/// The boot states integration files kept re-deriving from four booleans.
///
/// Each preset is EXACTLY the flag combination the corresponding test used to
/// spell out by hand, with the same meaning; `makeContainer(scenario: ...)`
/// folds them in before the explicit parameters, so a preset can still be
/// adjusted per test. Naming the state is the point: a reader (and a failure
/// message) gets "this is the offline case" instead of a list of trues, and a
/// new test starts from a state rather than from four guesses.
enum BootScenario {
  /// Everything resolves: version gate open, session signed in.
  signedIn,

  /// `asyncUserProvider` errors → the boot screen routes to /login.
  signedOut,

  /// `versionVerifierProvider` errors → /no_internet, and the retry stays
  /// offline (NoInternetPage's "still offline" branch).
  noInternet,

  /// Same error, but the first retry recovers → the "back online" branch.
  noInternetRecovers,

  /// The client is older than the backend's minimum → UpdatePage.
  updateRequired,

  /// The version answer never lands → LoadingPage keeps its spinner.
  holdingVersion,
}

/// What a [BootScenario] adds on top of the explicit parameters: the seven
/// values the boot overrides below actually read.
typedef _BootFlags = ({
  bool hold,
  bool fail,
  bool recovers,
  bool failUser,
  bool seedUser,
  int titan,
  int minimal,
});

/// Folds [scenario] into the explicit flags. Anything the scenario does not
/// name keeps what the caller passed, which is why an explicit parameter and a
/// preset can be combined (`scenario: noInternet` + a seeded user).
_BootFlags _resolveBoot(
  BootScenario? scenario, {
  required bool hold,
  required bool fail,
  required bool recovers,
  required bool failUser,
  required bool seedUser,
  required int titan,
  required int minimal,
}) {
  switch (scenario) {
    case null:
    case BootScenario.signedIn:
      break;
    case BootScenario.signedOut:
      failUser = true;
    case BootScenario.noInternet:
      fail = true;
      recovers = false;
    case BootScenario.noInternetRecovers:
      fail = true;
      recovers = true;
    case BootScenario.updateRequired:
      titan = 1;
      minimal = 1000;
    case BootScenario.holdingVersion:
      hold = true;
  }
  return (
    hold: hold,
    fail: fail,
    recovers: recovers,
    failUser: failUser,
    seedUser: seedUser,
    titan: titan,
    minimal: minimal,
  );
}

/// Boots the full real route table through the real Qlevar delegate: real
/// middlewares, real deferred page loading, real l10n and the real
/// NavigationTemplate — only the network edge and the session bootstrap are
/// mocked. Shared by every main-page integration test.
class IntegrationScaffold {
  /// Set by [stubLoggerOutput] before [makeContainer]; when present the
  /// container wires loggerProvider to a logger reading from it instead of
  /// opening the on-disk log file.
  LoggerOutput? _loggerOutput;
  final MockOpenapi repository = MockOpenapi();

  /// The standard shell-file preamble: reset the router, mock shared prefs,
  /// and stub the two endpoints the boot redirect chain touches ('/' always
  /// forwards to /feed before the page under test is processed). Call from
  /// `setUp`, with the scaffold as the file's `late` field — every shell
  /// file previously repeated these five lines by hand.
  void shellSetUp() {
    TestWidgetsFlutterBinding.ensureInitialized();
    _silenceFontChangeMessages();
    QR.reset();
    // Same wiring as lib/main.dart: the rendered-path tracker has to seed
    // itself from the freshly reset router before the shell navigates.
    startRenderedPathTracking();
    SharedPreferences.setMockInitialValues({});
    stubInformation();
    stubFeed();
  }

  /// Stubs the admin main page's background loads. Admin sub-page shells
  /// mount the admin main page underneath (route-tree parent), and its
  /// module cards fan out across the catalog endpoints — all five were
  /// copy-pasted into every admin sub-page test file.
  void stubAdminMainPage() => repository_stubs.stubAdminMainPage(repository);

  /// [userId] overrides the JWT-derived session id consumed by pages that
  /// fetch user-scoped data (raffle tickets, amap cash and orders).
  ///
  /// [seedAsyncUser] also pins asyncUserProvider to [user]. Pages that SAVE
  /// through it (EditProfile) call the real UserNotifier otherwise: its
  /// build fires usersMeGet against the mock and never resolves to data, and
  /// SingleNotifierAPI silently refuses the update while loading. Opt-in
  /// because resolving the async user on frame 1 shifts when every page
  /// watching it rebuilds — several older shells depend on the loading
  /// window (amap's known-quirk filtering).
  ///
  /// [myStructures], [bankAccountHolder] and [selectedStructure] pre-seed the
  /// mypayment admin state: AdminMiddleware gates on providers that resolve
  /// asynchronously from the repository, so a deep link would be bounced
  /// before the data lands. Fake notifiers make the gate deterministic.
  ProviderContainer makeContainer({
    CoreUser? user,
    String? userId,
    List<Structure> myStructures = const [],
    Structure? bankAccountHolder,
    Structure? selectedStructure,
    List<Invoice> invoices = const [],
    List<Association> myAssociations = const [],
    List<Manager> myManagerRoles = const [],
    bool seedAsyncUser = false,

    /// Puts `asyncUserProvider` in its `error:` state — the arm LoadingPage
    /// answers by routing to `/login`, which the real notifier only reaches
    /// through an unstubbed usersMeGet.
    bool failAsyncUser = false,
    List<models.UserStore> myStores = const [],
    Map<String, List<Seller>> storeSellers = const {},
    List<CoreGroupSimple> groups = const [],
    List<SellerComplete> purchasesSellers = const [],
    List<Loaner> myLoaners = const [],
    String? selectedLoanerId,
    List<dynamic> providerOverrides = const [],

    /// Riverpod 3 retries a failing provider by default, which keeps its
    /// `.future` pending instead of letting the widget see the throw. Pass a
    /// policy here (`(count, error) => null`) to opt out for the tests that
    /// need the failure to reach the widget.
    Duration? Function(int retryCount, Object error)? retry,

    /// Opt-in for the ONE test surface the harness normally gates shut:
    /// NavigationTemplate only calls setUpNotification for a non-empty user
    /// while shouldSetupProvider is true, and both Firebase providers hit
    /// platform channels that do not exist in tests. A test that passes this
    /// owns the FirebaseMessagingPlatform/FirebasePlatform fakes itself.
    bool runNotificationSetup = false,

    /// Holds the version verifier in its loading state, so a page that routes
    /// on its answer (the boot screen's LoadingPage) stays put instead of
    /// resolving and redirecting away on the first frame. Riverpod 3 exports
    /// no Override type, so overrides are swapped by flag, not by list.
    bool holdVersionVerifier = false,

    /// What `KeyService.getKeyId()` resolves to. Null (the default) is the
    /// "no device registered" answer, which is what most tests want: it keeps
    /// the mypayment pay/fund confirm buttons on their error branch instead of
    /// reaching the platform. Pass a value to let the pay flow get past the
    /// account card's device gate.
    String? deviceKeyId,

    /// Puts `versionVerifierProvider` in its `error:` state — the arm
    /// AuthenticatedMiddleware and LoadingPage both route to `/no_internet`,
    /// which neither shipped fake could reach (ledger #55).
    bool failVersionVerifier = false,

    /// With [failVersionVerifier]: whether the first retry's `loadVersion()`
    /// recovers to data. The default leaves the state as it found it, which
    /// is NoInternetPage's "still offline, stay put" branch.
    bool versionVerifierRecoversOnRetry = false,

    /// The two sides of `minimalTitanVersionCode <= titanVersion` — the
    /// comparison UpdatePage branches on. Defaults (1 <= 999) keep every
    /// version gate open; ledger #55's tests pass 1 and 1000 to open the
    /// update branch.
    int titanVersion = 999,
    int minimalTitanVersionCode = 1,

    /// Read back off `minimalHyperionVersionProvider`; null leaves the real
    /// storage-loading notifier alone.
    String? minimalHyperionVersion,

    /// The permission chain's two halves: the names the catalog lists
    /// (`permissionsNamesListProvider`) and the grants the backend returns
    /// (`permissionsProvider`). Null leaves the repository-backed providers
    /// alone, which is what every test that does not care about gating wants.
    List<CorePermission>? permissions,
    List<String>? permissionCatalog,

    /// A named boot state (see [BootScenario]), folded in BEFORE the explicit
    /// parameters above so a preset can still be refined per test. Prefer it
    /// over assembling the booleans by hand: the state is what the test is
    /// about.
    BootScenario? scenario,
  }) {
    final boot = _resolveBoot(
      scenario,
      hold: holdVersionVerifier,
      fail: failVersionVerifier,
      recovers: versionVerifierRecoversOnRetry,
      failUser: failAsyncUser,
      seedUser: seedAsyncUser,
      titan: titanVersion,
      minimal: minimalTitanVersionCode,
    );
    return ProviderContainer(
      retry: retry,
      overrides: [
        if (_loggerOutput != null)
          loggerProvider.overrideWith((ref) => _StubLogger(_loggerOutput!)),
        repositoryProvider.overrideWithValue(repository),
        versionVerifierProvider.overrideWith(
          () => boot.hold
              ? FakeHoldingVersionVerifierNotifier()
              : boot.fail
              ? FakeFailingVersionVerifierNotifier(
                  recoversOnRetry: boot.recovers,
                  minimalTitanVersionCode: boot.minimal,
                )
              : FakeVersionVerifierNotifier(boot.minimal),
        ),
        titanVersionProvider.overrideWith(
          () => FakeTitanVersionNotifier(boot.titan),
        ),
        if (minimalHyperionVersion != null)
          minimalHyperionVersionProvider.overrideWith(
            () => _FakeMinimalHyperionVersionNotifier(minimalHyperionVersion),
          ),
        isLoggedInProvider.overrideWithBuild((_, _) => true),
        userProvider.overrideWithValue(user ?? CoreUser.empty()),
        if (boot.failUser)
          asyncUserProvider.overrideWith(() => FailingAsyncUserNotifier())
        else if (boot.seedUser && user != null)
          asyncUserProvider.overrideWith(() => FakeAsyncUserNotifier(user)),
        keyServiceProvider.overrideWith((ref) => FakeKeyService(deviceKeyId)),
        if (myAssociations.isNotEmpty)
          asyncMyAssociationListProvider.overrideWith(
            () => FakeMyAssociationListNotifier(myAssociations),
          ),
        userManagerListProvider.overrideWithBuild(
          (_, _) => AsyncValue.data(myManagerRoles),
        ),
        if (myLoaners.isNotEmpty)
          userLoanerListProvider.overrideWithBuild(
            (_, _) => AsyncValue.data(myLoaners),
          ),
        if (selectedLoanerId != null)
          loanerIdProvider.overrideWithBuild((_, _) => selectedLoanerId),
        if (myStructures.isNotEmpty)
          structureListProvider.overrideWith(
            () => FakeStructureListNotifier(myStructures),
          ),
        if (bankAccountHolder != null)
          bankAccountHolderProvider.overrideWith(
            () => FakeBankAccountHolderNotifier(bankAccountHolder),
          ),
        if (selectedStructure != null)
          selectedStructureProvider.overrideWith(
            () => FakeSelectedStructureNotifier(selectedStructure),
          ),
        invoiceListProvider.overrideWith(
          () => FakeInvoiceListNotifier(invoices),
        ),
        if (userId != null)
          idProvider.overrideWith((ref) => Future<String>.value(userId)),
        // NavigationTemplate runs the notification setup for any non-empty
        // user when shouldSetup is true; both Firebase providers hit platform
        // channels that do not exist in tests, so the gate stays shut unless
        // the test opts in with runNotificationSetup: true.
        firebaseTokenProvider.overrideWithValue(Future<void>.value()),
        if (!runNotificationSetup)
          shouldSetupProvider.overrideWith(FakeShouldSetupNotifier.new),
        // The tickets admin gate (canManageTicketEventsProvider) reads
        // canManageEvents on myStoresProvider; pre-seeding makes the gate deterministic instead of racing the
        // middleware's redirectGuard against repository answers.
        if (myStores.isNotEmpty)
          myStoresProvider.overrideWith(
            () => FakeMyStoresNotifier([
              // Like the backend, a store carries the rights of the user's
              // own seller row.
              for (final store in myStores)
                store.copyWith(
                  canManageEvents:
                      store.canManageEvents ||
                      (storeSellers[store.id] ?? []).any(
                        (seller) =>
                            seller.userId == (user?.id ?? userId) &&
                            seller.canManageEvents,
                      ),
                ),
            ]),
          ),
        ...storeSellers.entries.map(
          (entry) => sellerStoreProvider(entry.key).overrideWith(
            () => FakeStoreSellerListNotifier(entry.key, entry.value),
          ),
        ),
        // Pages resolve group names from the group list with bare
        // firstWhere calls; pre-seeding the derived provider makes those
        // lookups deterministic instead of racing groupsGet.
        if (groups.isNotEmpty) allGroupList.overrideWithValue(groups),
        if (purchasesSellers.isNotEmpty)
          sellerListProvider.overrideWith(
            () => FakePurchasesSellerListNotifier(purchasesSellers),
          ),
        // An EMPTY catalog means "not known yet": the real notifier must
        // stay in its loading state — the cold-start state the middleware
        // must never read as "no modules" (the loading guard in
        // no_module_redirect_integration_test).
        if (permissionCatalog != null && permissionCatalog.isNotEmpty)
          permissionsNamesListProvider.overrideWith(
            () => FakePermissionsNamesListNotifier(permissionCatalog),
          ),
        // Providing the catalog also stands in for the backend's grant
        // answer: without it the repository-backed notifier lands in its
        // error state and the roots list is never the `AsyncData([])` the
        // /no_module redirect requires.
        if (permissions != null || permissionCatalog != null)
          permissionsProvider.overrideWith(
            () => FakePermissionsNotifier(permissions ?? const []),
          ),
        ...providerOverrides,
      ],
    );
  }

  /// Same as [makeContainer] but for the signed-out session the login page
  /// renders under: no navbar user, no stored token, resolved permission
  /// state so AppSignIn's data-wait logic never blocks on a repo call.
  /// [authRepository] replaces the default repository-backed one — pass a
  /// real AuthRepository wired to [repository] to exercise the actual
  /// sign-in flow (Riverpod 3 does not export its Override type, so
  /// [providerOverrides] is untyped, exactly like [makeContainer]'s).
  /// [providerOverrides] go last, so a test can pin the one provider its
  /// signed-out page branches on (the login screen's loading check, say)
  /// without rebuilding the rest of the boot state by hand.
  ProviderContainer makeLoggedOutContainer({
    AuthRepository? authRepository,
    List<dynamic> providerOverrides = const [],
  }) {
    return ProviderContainer(
      overrides: [
        if (_loggerOutput != null)
          loggerProvider.overrideWith((ref) => _StubLogger(_loggerOutput!)),
        repositoryProvider.overrideWithValue(repository),
        versionVerifierProvider.overrideWith(FakeVersionVerifierNotifier.new),
        titanVersionProvider.overrideWith(FakeTitanVersionNotifier.new),
        isLoggedInProvider.overrideWithBuild((_, _) => false),
        authTokenProvider.overrideWith(FakeOpenIdTokenNotifier.new),
        if (authRepository != null)
          authRepositoryProvider.overrideWithValue(authRepository),
        userProvider.overrideWithValue(CoreUser.empty()),
        asyncUserProvider.overrideWith(
          () => FakeAsyncUserNotifier(CoreUser.empty()),
        ),
        permissionsNamesListProvider.overrideWith(
          FakePermissionsNamesListNotifier.new,
        ),
        permissionsProvider.overrideWith(FakePermissionsNotifier.new),
        firebaseTokenProvider.overrideWithValue(Future<void>.value()),
        shouldSetupProvider.overrideWith(FakeShouldSetupNotifier.new),
        ...providerOverrides,
      ],
    );
  }

  /// Container for the real sign-in flow: like [makeLoggedOutContainer] but
  /// WITHOUT the isLoggedIn fake — the real IsLoggedInProvider derives the
  /// session from the token state (error → signed out at boot, data → signed
  /// in after the flow), so middlewares see the transition the login
  /// produces instead of a pinned false.
  ///
  /// [signedInToken] starts that same derivation from an already-valid
  /// session instead of the error state, which is the only way to watch it
  /// end: the flow under test is the transition true → false, not either
  /// half of it.
  ProviderContainer makeSignInFlowContainer({
    required AuthRepository authRepository,
    models.TokenResponse? signedInToken,
  }) {
    return ProviderContainer(
      overrides: [
        if (_loggerOutput != null)
          loggerProvider.overrideWith((ref) => _StubLogger(_loggerOutput!)),
        repositoryProvider.overrideWithValue(repository),
        versionVerifierProvider.overrideWith(FakeVersionVerifierNotifier.new),
        titanVersionProvider.overrideWith(FakeTitanVersionNotifier.new),
        authTokenProvider.overrideWith(
          signedInToken == null
              ? FakeOpenIdTokenNotifier.new
              : () => FakeDataOpenIdTokenNotifier(signedInToken),
        ),
        authRepositoryProvider.overrideWithValue(authRepository),
        userProvider.overrideWithValue(CoreUser.empty()),
        asyncUserProvider.overrideWith(
          () => FakeAsyncUserNotifier(CoreUser.empty()),
        ),
        permissionsNamesListProvider.overrideWith(
          FakePermissionsNamesListNotifier.new,
        ),
        permissionsProvider.overrideWith(FakePermissionsNotifier.new),
        firebaseTokenProvider.overrideWithValue(Future<void>.value()),
        shouldSetupProvider.overrideWith(FakeShouldSetupNotifier.new),
      ],
    );
  }

  /// Same as [makeContainer] but resolves the module catalog chain (user,
  /// permissions, permission names) without backend calls. Pages backed by
  /// modulesProvider — the all-modules page, the navbar — need this.
  ProviderContainer makeContainerWithModules({CoreUser? user}) {
    return ProviderContainer(
      overrides: [
        if (_loggerOutput != null)
          loggerProvider.overrideWith((ref) => _StubLogger(_loggerOutput!)),
        repositoryProvider.overrideWithValue(repository),
        versionVerifierProvider.overrideWith(FakeVersionVerifierNotifier.new),
        titanVersionProvider.overrideWith(FakeTitanVersionNotifier.new),
        isLoggedInProvider.overrideWithBuild((_, _) => true),
        userProvider.overrideWithValue(user ?? CoreUser.empty()),
        asyncUserProvider.overrideWith(
          () => FakeAsyncUserNotifier(user ?? CoreUser.empty()),
        ),
        permissionsNamesListProvider.overrideWith(
          FakePermissionsNamesListNotifier.new,
        ),
        permissionsProvider.overrideWith(FakePermissionsNotifier.new),
        // NavigationTemplate runs the notification setup for signed-in users
        // on non-web platforms; both Firebase providers hit platform
        // channels that do not exist in tests.
        firebaseTokenProvider.overrideWithValue(Future<void>.value()),
        firebaseTokenExpirationProvider.overrideWith(
          () => FakeFirebaseTokenExpirationNotifier(),
        ),
        shouldSetupProvider.overrideWith(FakeShouldSetupNotifier.new),
      ],
    );
  }

  /// The WIDGET-test shell (`test/<module>/widget/`): the real
  /// ProviderScope, the real l10n delegates and the real toast wrapper, but
  /// NO router and no AppTemplate — for mounting one widget (a card, a row,
  /// a chip) instead of a whole page. Cards are where the fixed-width
  /// layout bugs live (ledgers #4/#38), and a card mounts in milliseconds
  /// where a page needs a navigation journey plus the one-deep-link-per-file
  /// rules of conventions 1/10.
  ///
  /// [surface] defaults to a 360x640 phone, deliberately far narrower than
  /// the integration shell's 1920x1080: a card that only fits on a desktop
  /// is the bug, and nothing filters overflows here.
  Future<void> pumpWidgetApp(
    WidgetTester tester,
    Widget child,
    ProviderContainer container, {
    // `ui.Size`, not `Size`: openapi.swagger.dart exports the amap slot enum
    // with a `Size` constant that shadows dart:ui's in this file.
    ui.Size surface = const ui.Size(360, 640),
    bool appFonts = false,

    /// Pins the locale the widget resolves its strings in — the localization
    /// round-trip mounts the same card under `en` and `fr` through this.
    /// Null keeps the platform default.
    Locale? locale,
  }) => pumpWidgetAt(
    tester,
    child,
    container: container,
    surface: surface,
    appFonts: appFonts,
    locale: locale,
  );

  Future<void> pumpApp(
    WidgetTester tester,
    ProviderContainer container, {
    String initialPath = AppRouter.root,
    bool pumpAndSettle = true,

    /// The modules this test EXPECTS to end up on beyond its own — a gate
    /// bounce, a redirect, a page under `lib/others`. Each needs its reason
    /// in a comment beside it (convention 30); a third module still fails.
    Set<String> allowedModules = const {},
  }) async {
    // The real app wires the navbar animation controller in main.dart;
    // NavigationTemplate unwraps it with `animation!` and only shows the
    // navbar when the animation is completed, so a finished controller has
    // to be in place before any page renders.
    final animationNotifier = container.read(navbarAnimationProvider.notifier);
    final navbarController = AnimationController(
      vsync: const TestVSync(),
      duration: const Duration(milliseconds: 200),
      value: 1.0,
    );
    addTearDown(navbarController.dispose);
    animationNotifier.setController(navbarController);
    // The middleware flips this on the first real redirect; the navbar is
    // only rendered for users it considers signed in. It is intentionally
    // NOT forwarded to a path: forward(path) would make every later
    // redirectGuard bounce the router back to that first path.

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        // Mirrors lib/main.dart's ToastificationWrapper: toasts fired with
        // a dead context (confirm flows that pop first) fall back to this
        // global overlay.
        child: ToastificationWrapper(
          child: MaterialApp.router(
            localizationsDelegates: const [
              AppLocalizations.delegate,
              ...GlobalMaterialLocalizations.delegates,
            ],
            supportedLocales: const [Locale('en', 'US'), Locale('fr', 'FR')],
            // The real app wraps every routed page in AppTemplate through this
            // builder; without it the NavigationTemplate (navbar, quit dialog)
            // never mounts.
            builder: (context, child) =>
                child == null ? const SizedBox() : AppTemplate(child: child),
            routeInformationParser: const QRouteInformationParser(),
            routerDelegate: QRouterDelegate(
              container.read(appRouterProvider).routes,
              initPath: initialPath,
            ),
          ),
        ),
      ),
    );
    if (pumpAndSettle) {
      await tester.pumpAndSettle();
    } else {
      // Pages with a permanently-active animation (a loader over a provider
      // that never resolves, a repeating timer) never settle; pump a fixed
      // number of frames instead so the test still observes rendered state.
      await settle(tester, frames: 12);
    }

    // Convention 30: ask the tree whether the page on screen is the page
    // this test asked for. It runs AFTER the settle (deferred routes are not
    // in the tree before it) and stays inert when the stack shows no test
    // module at all.
    final moduleUnderTest = currentTestModule();
    if (moduleUnderTest != null) {
      assertNoForeignModulePages(
        tester,
        moduleUnderTest: moduleUnderTest,
        allowedModules: allowedModules,
        requestedPath: initialPath,
      );
    }
  }

  /// The app targets desktop web widths; the default 800×600 test surface
  /// overflows wide rows on pages that render card lists. Call at the start
  /// of a testWidgets to opt into a desktop-sized viewport (1920×1080
  /// logical at DPR 1).
  void setWideSurface(WidgetTester tester) {
    tester.view.physicalSize = const ui.Size(1920, 1080);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
  }

  /// Stubs the connectivity probe the session bootstrap watches.
  void stubInformation() {
    _silenceFontChangeMessages();
    repository_stubs.stubInformation(repository);
  }

  /// Stubs the feed endpoints the boot redirect chain touches: '/' forwards
  /// to /feed through AuthenticatedMiddleware before the page under test is
  /// processed, so every initial-path test needs these in place.
  void stubFeed() => repository_stubs.stubFeed(repository);

  /// Stubs the profile picture (a 404 reads as "no bytes" and falls back to
  /// the placeholder asset instead of crashing).
  void stubProfilePicture() => repository_stubs.stubProfilePicture(repository);

  /// Registers an in-memory clipboard. Without a handler the Clipboard
  /// platform channel's reply never arrives inside the test zone: setData's
  /// .then callback never runs (no toast) and awaiting getData hangs the
  /// test body forever — FakeAsync cannot time out a pending future.
  void stubClipboard(WidgetTester tester) {
    String? text;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        switch (call.method) {
          case 'Clipboard.setData':
            text = (call.arguments as Map)['text'] as String?;
            return null;
          case 'Clipboard.getData':
            return text == null ? null : <String, dynamic>{'text': text};
          default:
            return null;
        }
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
  }

  /// Stubs the logger with a fake output so the log page renders from an
  /// in-memory list instead of opening the on-disk log file (IO paths do not
  /// exist under the test binding). Call it BEFORE makeContainer():
  /// overrides are applied at construction time.
  void stubLoggerOutput(LoggerOutput output) {
    _loggerOutput = output;
  }

  /// ---- Modal drivers ----
  ///
  /// Bottom-sheet modals are real `showModalBottomSheet` routes on the root
  /// navigator. They animate through a fixed-duration curve, so `settle()`
  /// alone cannot cross the transition; these helpers pump the modal open,
  /// run a step, and pump it closed. Use them instead of hand-rolled pump
  /// sequences so the modal lifecycle (navbar hide/show, frame pumping) is
  /// handled in one place.

  /// Taps [finder] and pumps the bottom sheet that the tap opens, until it
  /// stops animating. The modal renders on the ROOT navigator, so assertions
  /// afterwards use plain finders.
  Future<void> openModal(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump(); // start the modal route push
    await tester.pumpAndSettle(); // finish the slide-in animation
  }

  /// Pumps the currently open bottom sheet closed (taps nothing; use
  /// [tapInModal] or Navigator.pop first when the flow closes itself).
  Future<void> closeModal(WidgetTester tester) async {
    final navigator = tester.state<NavigatorState>(
      find.byType(Navigator).first,
    );
    navigator.pop();
    await tester.pump(); // start the modal route pop
    await tester.pumpAndSettle(); // finish the slide-out animation
  }

  /// Taps a widget INSIDE the currently open bottom sheet. `find.text` etc.
  /// search the whole tree anyway; this just pumps the resulting modal
  /// transitions (nested sheets, self-closing flows).
  Future<void> tapInModal(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump();
    await tester.pumpAndSettle();
  }

  /// True while a bottom-sheet modal route is on the root navigator.
  bool isModalOpen(WidgetTester tester) => tester
      .widgetList<ModalBarrier>(find.byType(ModalBarrier))
      .where((barrier) => barrier.dismissible)
      .isNotEmpty;

  /// ---- Form/tap helpers ----
  ///
  /// Reusable sequences every form page needs: scrolling a target into the
  /// real viewport, releasing field focus before tapping a submit button,
  /// and draining the shared toast timer.

  /// Brings [finder] into the actual viewport. scrollUntilVisible only
  /// guarantees the widget is BUILT (a ListView builds into its cache
  /// extent ahead of the viewport), which can leave it below the fold.
  /// The FloatingNavbar also overlays the bottom ~90px of the shell, so a
  /// bottom-aligned target is occluded: pass [bottomBand] to lift targets
  /// clear of it before the caller taps.
  Future<void> ensureOnScreen(
    WidgetTester tester,
    Finder finder, {
    double bottomBand = 0,
  }) async {
    await tester.scrollUntilVisible(
      finder,
      400,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(finder);
    if (bottomBand > 0) {
      final viewHeight =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      var overlap = tester.getRect(finder).bottom - (viewHeight - bottomBand);
      while (overlap > 0) {
        await tester.drag(
          find.byType(Scrollable).first,
          Offset(0, -overlap - 10),
        );
        await settle(tester, frames: 4);
        overlap = tester.getRect(finder).bottom - (viewHeight - bottomBand);
      }
    }
    await settle(tester, frames: 2);
  }

  /// Releases the field focus so the next tap reaches the button instead
  /// of a page-level unfocus GestureDetector (convention 12).
  Future<void> unfocus(WidgetTester tester) async {
    tester.binding.focusManager.primaryFocus?.unfocus();
    await tester.pump();
  }

  /// Drains the shared toast timer (`displayToast` auto-closes after
  /// 2500ms + a 400ms animation): without this the pending timer fails the
  /// test at teardown.
  Future<void> drainToast(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 3));
    await tester.pump();
  }

  /// Unmounts the tree inside the test body and pumps once.
  ///
  /// Riverpod's ProviderScheduler defers autoDispose work to a zero-duration
  /// Timer. When an autoDisposed provider loses its last listener while the
  /// tree is being torn down, that Timer is armed AFTER the test's last pump,
  /// and flutter_test's "A Timer is still pending even after the widget tree
  /// was disposed" assertion fires. Unmounting here gives the scheduler a
  /// frame to run in. Needed by tests that leave a provider permanently
  /// loading (a hanging repository call), which is exactly the shape of the
  /// pages with a Loader on screen.
  Future<void> unmountApp(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }
}
