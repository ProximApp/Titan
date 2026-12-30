import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/version/providers/titan_version_provider.dart';
import 'package:titan/version/providers/version_verifier_provider.dart';

/// Whether the backend still accepts this version of the app: loading until
/// both versions are known, in error when the backend cannot be reached.
///
/// A version that could not be read is not known to be too old, and the update
/// page has no way out: the user is let through.
final isTitanUpToDateProvider = Provider<AsyncValue<bool>>((ref) {
  final titanVersion = ref.watch(titanVersionProvider);
  final information = ref.watch(versionVerifierProvider);
  return information.when(
    data: (information) {
      if (titanVersion.isLoading) return const AsyncLoading();
      final version = titanVersion.value;
      return AsyncData(
        version == null || information.minimalTitanVersionCode <= version,
      );
    },
    error: AsyncError.new,
    loading: AsyncLoading.new,
  );
});
