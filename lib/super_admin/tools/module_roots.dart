import 'package:titan/generated/openapi.models.swagger.dart';

/// Module names that are not their module's route root.
///
/// `ModulesNotifier.loadModules` compares a grant against `Module.root`, so a
/// name missing from this table must already be the route root minus its
/// leading slash. `RaffleRouter.root` is `/tombola`, `SeedLibraryRouter.root`
/// is `/seed_library`, `EventRouter.root` is `/event` (its permission is
/// `access_calendar`), `VoteRouter.root` is `/vote` (its permission is
/// `access_campaign`), `PaymentRouter.root` is `/mypayment` (its permission is
/// `access_payment`) and `AdvertRouter.root` is `/advert` (its permission is
/// `access_adverts`).
const Map<String, String> moduleRouteRootOverrides = {
  'raffle': 'tombola',
  'seed-library': 'seed_library',
  'calendar': 'event',
  'campaign': 'vote',
  'payment': 'mypayment',
  'adverts': 'advert',
};

/// The route root (no leading slash) a module name grants.
String moduleRouteRoot(String module) =>
    moduleRouteRootOverrides[module] ?? module;

/// Hyperion names module access permissions `access_<module>`
/// (`access_amap`, `access_booking`, `access_feed`, ...). A substring test
/// (`contains('access')`) would also accept `accessibility`,
/// `no_access_revoked` and `bypass_access_control`, none of which grant a
/// module.
bool isModuleAccessPermission(String permissionName) =>
    permissionName.startsWith('access_') &&
    permissionName.length > 'access_'.length;

String? _moduleRootForAccessPermission(String permissionName) {
  if (!isModuleAccessPermission(permissionName)) return null;
  return moduleRouteRoot(permissionName.substring('access_'.length));
}

/// Maps permission names to the module route root they grant.
///
/// Catalog entries are `<prefix>.<permission>` (`booking.access_booking`).
/// A user's grants arrive as `CorePermission.permissionName`, the bare name
/// (`access_booking`), so both the full catalog name and the bare name are
/// recorded. A bare `access_<module>` catalog entry is accepted as well.
Map<String, String> buildPermissionToModuleRootMap(
  List<String> fullNameCatalog,
) {
  final map = <String, String>{};

  for (final fullName in fullNameCatalog) {
    final dotIndex = fullName.indexOf('.');
    if (dotIndex == -1) {
      final root = _moduleRootForAccessPermission(fullName);
      if (root != null) map[fullName] = root;
      continue;
    }
    final prefix = fullName.substring(0, dotIndex);
    final permissionName = fullName.substring(dotIndex + 1);
    final root =
        _moduleRootForAccessPermission(permissionName) ??
        moduleRouteRoot(prefix);
    map[fullName] = root;
    map[permissionName] = root;
  }

  return map;
}

bool userHasPermission(CoreUser user, CorePermission permission) {
  final userGroupIds = (user.groups ?? []).map((group) => group.id).toSet();
  if (permission.groups.any(userGroupIds.contains)) {
    return true;
  }
  return permission.accountTypes.contains(user.accountType);
}

List<String> computeUserModuleRoots({
  required CoreUser user,
  required List<CorePermission> permissions,
  required List<String> permissionCatalog,
}) {
  final permissionToModule = buildPermissionToModuleRootMap(permissionCatalog);
  final moduleRoots = <String>{};

  for (final permission in permissions) {
    if (!isModuleAccessPermission(permission.permissionName)) continue;
    if (!userHasPermission(user, permission)) continue;

    final backendRoot = permissionToModule[permission.permissionName];
    if (backendRoot == null) continue;

    moduleRoots.add(backendRoot);
  }

  return moduleRoots.toList()..sort();
}
