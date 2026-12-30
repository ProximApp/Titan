import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/version/providers/is_titan_up_to_date_provider.dart';
import 'package:titan/version/providers/titan_version_provider.dart';
import 'package:titan/version/providers/version_verifier_provider.dart';

class _Verifier extends VersionVerifierNotifier {
  _Verifier(this.value);

  final AsyncValue<CoreInformation> value;

  @override
  AsyncValue<CoreInformation> build() => value;
}

class _TitanVersion extends TitanVersionNotifier {
  _TitanVersion(this.value);

  final FutureOr<int?> value;

  @override
  FutureOr<int?> build() => value;
}

void main() {
  const minimal223 = AsyncData(
    CoreInformation(
      ready: true,
      version: '6.5.0',
      minimalTitanVersionCode: 223,
    ),
  );

  ProviderContainer containerWith(
    AsyncValue<CoreInformation> information,
    FutureOr<int?> titanVersion,
  ) {
    final container = ProviderContainer(
      overrides: [
        versionVerifierProvider.overrideWith(() => _Verifier(information)),
        titanVersionProvider.overrideWith(() => _TitanVersion(titanVersion)),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  test('a recent version is accepted, an old one is not', () {
    expect(
      containerWith(minimal223, 223).read(isTitanUpToDateProvider).value,
      isTrue,
    );
    expect(
      containerWith(minimal223, 222).read(isTitanUpToDateProvider).value,
      isFalse,
    );
  });

  test('the answer waits for a slow version instead of refusing it', () async {
    final version = Completer<int?>();
    final container = containerWith(minimal223, version.future);

    expect(container.read(isTitanUpToDateProvider).isLoading, isTrue);
    expect(container.read(isTitanUpToDateProvider).hasValue, isFalse);

    version.complete(242);
    await container.read(titanVersionProvider.future);

    expect(container.read(isTitanUpToDateProvider).value, isTrue);
  });

  test('an unknown version is accepted', () {
    expect(
      containerWith(minimal223, null).read(isTitanUpToDateProvider).value,
      isTrue,
    );
  });

  test('an unreachable backend is reported without waiting', () {
    final container = containerWith(
      AsyncError(StateError('offline'), StackTrace.empty),
      Completer<int?>().future,
    );

    expect(container.read(isTitanUpToDateProvider).hasError, isTrue);
  });
}
