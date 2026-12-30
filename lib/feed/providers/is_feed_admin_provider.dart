import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/super_admin/providers/has_permission_provider.dart';

final isFeedAdminProvider = Provider<bool>(
  (ref) => ref.watch(hasPermissionProvider("manage_feed")),
);
