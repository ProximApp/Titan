import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/version/providers/titan_version_provider.dart';

/// `PackageInfo` keeps the first value it reads: these reads never succeed,
/// and stay apart from the tests that provide one.
void main() {
  const channel = MethodChannel('dev.fluttercommunity.plus/package_info');

  void answerWith(WidgetTester tester, Future<Object?> Function() answer) {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (_) => answer(),
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        channel,
        null,
      ),
    );
  }

  testWidgets('the version is unknown when it cannot be read', (tester) async {
    answerWith(tester, () async => throw PlatformException(code: 'offline'));
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(titanVersionProvider);
    await tester.pump();

    expect(container.read(titanVersionProvider), const AsyncData<int?>(null));
  });

  testWidgets('the version is unknown when the read never ends', (
    tester,
  ) async {
    answerWith(tester, () => Completer<Object?>().future);
    final container = ProviderContainer();
    addTearDown(container.dispose);

    container.read(titanVersionProvider);
    await tester.pump(const Duration(seconds: 4));
    expect(container.read(titanVersionProvider).isLoading, isTrue);

    await tester.pump(const Duration(seconds: 2));
    expect(container.read(titanVersionProvider), const AsyncData<int?>(null));
  });
}
