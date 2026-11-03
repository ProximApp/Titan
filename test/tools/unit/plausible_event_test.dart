import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:titan/tools/functions.dart';
import 'package:titan/tools/plausible/plausible.dart';

class MockDeviceInfoPlugin extends Mock implements DeviceInfoPlugin {}

class MockAndroidDeviceInfo extends Mock implements AndroidDeviceInfo {}

class MockIosDeviceInfo extends Mock implements IosDeviceInfo {}

class MockAndroidBuildVersion extends Mock implements AndroidBuildVersion {}

/// The device-info block in `event()` is testable through optional dependencies:
/// on a host VM `Platform` is neither Android nor iOS, so only the `none` arm
/// runs without them.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Plausible', () {
    test('the constructor strips exactly one trailing slash', () {
      expect(
        Plausible('https://plausible.io/', 'myem.fr').serverUrl,
        'https://plausible.io',
      );
      expect(
        Plausible('https://plausible.io', 'myem.fr').serverUrl,
        'https://plausible.io',
      );
    });

    // testWidgets, not test: the binding's fake HttpClient is what keeps
    // this request off the network.
    testWidgets('event posts a pageview and returns the status code', (
      tester,
    ) async {
      PackageInfo.setMockInitialValues(
        appName: 'MyEMApp',
        packageName: 'fr.myemapp.titan',
        version: '1.2.3',
        buildNumber: '42',
        buildSignature: '',
      );

      final plausible = Plausible('https://plausible.io', 'myem.fr');
      // The test binding answers every request with 400 instead of reaching
      // the network (the suite's standard fake HttpClient); what this pins
      // is that the request completes and its status propagates back to the
      // caller. On a host `Platform` is neither Android nor iOS, so this run
      // exercises the no-User-Agent arm; the other two are pinned by the
      // User-Agent group below, which is what the seam in plausible.dart is
      // for.
      final status = await plausible.event('feed');
      expect(status, 400);
    });

    testWidgets('event sends the Android User-Agent for a device build', (
      tester,
    ) async {
      PackageInfo.setMockInitialValues(
        appName: 'MyEMApp',
        packageName: 'fr.myemapp.titan',
        version: '1.2.3',
        buildNumber: '42',
        buildSignature: '',
      );
      final plugin = MockDeviceInfoPlugin();
      final android = MockAndroidDeviceInfo();
      final version = MockAndroidBuildVersion();
      when(() => version.release).thenReturn('14');
      when(() => version.sdkInt).thenReturn(34);
      when(() => android.version).thenReturn(version);
      when(() => android.model).thenReturn('Pixel 7');
      when(() => android.id).thenReturn('UQ1A.240205.004');
      when(() => plugin.androidInfo).thenAnswer((_) async => android);

      final plausible = Plausible('https://plausible.io', 'myem.fr');
      final status = await plausible.event(
        'feed',
        userAgentKindOverride: PlausibleUserAgent.android,
        deviceInfoPluginOverride: plugin,
      );

      expect(status, 400);
      verify(() => plugin.androidInfo).called(1);
    });
  });

  // `event()` used to build the header inline behind `Platform.isAndroid` /
  // `Platform.isIOS`, which no host run can enter — the reason these strings
  // were untested. The seam puts the choice and the formatting in reach.
  group('User-Agent', () {
    test('the Android string carries every field plausible reads', () {
      expect(
        androidUserAgent(
          appName: 'MyEMApp',
          version: '1.2.3',
          release: '14',
          sdkInt: 34,
          model: 'Pixel 7',
          id: 'UQ1A.240205.004',
        ),
        'MyEMApp/1.2.3 Android/14 (SDK 34; Pixel 7 Build/UQ1A.240205.004)',
      );
    });

    test('the iOS string carries the system version and model', () {
      expect(
        iosUserAgent(
          appName: 'MyEMApp',
          version: '1.2.3',
          systemVersion: '17.4',
          model: 'iPhone15,2',
        ),
        'MyEMApp/1.2.3 iOS/17.4 (iPhone15,2)',
      );
    });

    test('Android wins when both flags are set', () {
      expect(
        userAgentKindFor(isAndroid: true, isIOS: true),
        PlausibleUserAgent.android,
        reason:
            'only one branch may write the header — the old two `if`s let the '
            'second overwrite the first',
      );
    });

    test('a host that is neither sends no User-Agent at all', () {
      expect(
        userAgentKindFor(isAndroid: false, isIOS: false),
        PlausibleUserAgent.none,
        reason:
            'this is the arm every `flutter test` run and desktop build takes',
      );
    });

    test('the Android kind builds the header from device info', () async {
      final plugin = MockDeviceInfoPlugin();
      final android = MockAndroidDeviceInfo();
      final version = MockAndroidBuildVersion();
      when(() => version.release).thenReturn('14');
      when(() => version.sdkInt).thenReturn(34);
      when(() => android.version).thenReturn(version);
      when(() => android.model).thenReturn('Pixel 7');
      when(() => android.id).thenReturn('UQ1A.240205.004');
      when(() => plugin.androidInfo).thenAnswer((_) async => android);

      final userAgent = await userAgentForKind(
        PlausibleUserAgent.android,
        packageInfo: PackageInfo(
          appName: 'MyEMApp',
          packageName: 'fr.myemapp.titan',
          version: '1.2.3',
          buildNumber: '42',
        ),
        deviceInfoPlugin: plugin,
      );

      expect(
        userAgent,
        'MyEMApp/1.2.3 Android/14 (SDK 34; Pixel 7 Build/UQ1A.240205.004)',
      );
    });

    test('the iOS kind builds the header from device info', () async {
      final plugin = MockDeviceInfoPlugin();
      final ios = MockIosDeviceInfo();
      when(() => ios.systemVersion).thenReturn('17.4');
      when(() => ios.model).thenReturn('iPhone15,2');
      when(() => plugin.iosInfo).thenAnswer((_) async => ios);

      final userAgent = await userAgentForKind(
        PlausibleUserAgent.ios,
        packageInfo: PackageInfo(
          appName: 'MyEMApp',
          packageName: 'fr.myemapp.titan',
          version: '1.2.3',
          buildNumber: '42',
        ),
        deviceInfoPlugin: plugin,
      );

      expect(userAgent, 'MyEMApp/1.2.3 iOS/17.4 (iPhone15,2)');
    });

    test('the none kind sends no User-Agent header', () async {
      expect(await userAgentForKind(PlausibleUserAgent.none), isNull);
    });

    test(
      'the Android kind builds the header through the default plugins',
      () async {
        PackageInfo.setMockInitialValues(
          appName: 'MyEMApp',
          packageName: 'fr.myemapp.titan',
          version: '1.2.3',
          buildNumber: '42',
          buildSignature: '',
        );
        const channel = MethodChannel('dev.fluttercommunity.plus/device_info');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method != 'getDeviceInfo') return null;
          return <String, dynamic>{
            'version': <String, dynamic>{
              'baseOS': null,
              'codename': 'REL',
              'incremental': '',
              'previewSdkInt': null,
              'release': '14',
              'sdkInt': 34,
              'securityPatch': null,
            },
            'board': 'board',
            'bootloader': 'bootloader',
            'brand': 'brand',
            'device': 'device',
            'display': 'display',
            'fingerprint': 'fingerprint',
            'hardware': 'hardware',
            'host': 'host',
            'id': 'UQ1A.240205.004',
            'manufacturer': 'manufacturer',
            'model': 'Pixel 7',
            'product': 'product',
            'name': 'Pixel 7',
            'supported32BitAbis': <String>[],
            'supported64BitAbis': <String>[],
            'supportedAbis': <String>[],
            'tags': 'tags',
            'time': 0,
            'type': 'type',
            'isPhysicalDevice': true,
            'freeDiskSize': 0,
            'totalDiskSize': 0,
            'systemFeatures': <String>[],
            'isLowRamDevice': false,
            'physicalRamSize': 0,
            'availableRamSize': 0,
          };
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

        expect(
          await userAgentForKind(PlausibleUserAgent.android),
          'MyEMApp/1.2.3 Android/14 (SDK 34; Pixel 7 Build/UQ1A.240205.004)',
        );
      },
    );

    test(
      'the iOS kind builds the header through the default plugins',
      () async {
        PackageInfo.setMockInitialValues(
          appName: 'MyEMApp',
          packageName: 'fr.myemapp.titan',
          version: '1.2.3',
          buildNumber: '42',
          buildSignature: '',
        );
        const channel = MethodChannel('dev.fluttercommunity.plus/device_info');
        final messenger =
            TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
        messenger.setMockMethodCallHandler(channel, (call) async {
          if (call.method != 'getDeviceInfo') return null;
          return <String, dynamic>{
            'name': 'iPhone',
            'systemName': 'iOS',
            'systemVersion': '17.4',
            'model': 'iPhone15,2',
            'modelName': 'iPhone 15 Pro',
            'localizedModel': 'iPhone',
            'identifierForVendor': null,
            'freeDiskSize': 0,
            'totalDiskSize': 0,
            'isPhysicalDevice': true,
            'isiOSAppOnMac': false,
            'isiOSAppOnVision': false,
            'physicalRamSize': 0,
            'availableRamSize': 0,
            'utsname': <String, dynamic>{
              'sysname': 'Darwin',
              'nodename': 'node',
              'release': '23.0.0',
              'version': 'version',
              'machine': 'iPhone15,2',
            },
          };
        });
        addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

        expect(
          await userAgentForKind(PlausibleUserAgent.ios),
          'MyEMApp/1.2.3 iOS/17.4 (iPhone15,2)',
        );
      },
    );
  });

  test('getPlausible stays null without the PLAUSIBLE_HOST defines', () {
    // String.fromEnvironment is compile-time: `flutter test` passes no
    // PLAUSIBLE_HOST/PLAUSIBLE_DOMAIN, so the guard returns before any
    // instance is built — which is also how main.dart boots in CI.
    expect(getPlausible(), isNull);
  });
}
