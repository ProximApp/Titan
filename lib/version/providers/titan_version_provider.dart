import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// The build number of the app, or null when it cannot be read. On the web, it
/// is downloaded with `version.json`.
class TitanVersionNotifier extends AsyncNotifier<int?> {
  @override
  FutureOr<int?> build() => _loadVersion();

  Future<int?> _loadVersion() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform().timeout(
        const Duration(seconds: 5),
      );
      return int.tryParse(packageInfo.buildNumber);
    } catch (_) {
      return null;
    }
  }
}

final titanVersionProvider = AsyncNotifierProvider<TitanVersionNotifier, int?>(
  TitanVersionNotifier.new,
);
