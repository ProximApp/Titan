import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/admin/providers/is_admin_provider.dart';
import 'package:titan/super_admin/providers/permissions_list_provider.dart';
import 'package:titan/super_admin/tools/module_roots.dart';
import 'package:titan/user/providers/user_provider.dart';

/// Whether Hyperion grants the user a permission, by one of their groups or by
/// their account type. The admin group is granted all of them.
final hasPermissionProvider = Provider.family<bool, String>((
  ref,
  permissionName,
) {
  if (ref.watch(isAdminProvider)) return true;
  final permission = ref.watch(mappedPermissionsProvider)[permissionName];
  return permission != null &&
      userHasPermission(ref.watch(userProvider), permission);
});
