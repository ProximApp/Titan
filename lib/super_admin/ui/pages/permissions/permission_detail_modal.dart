import 'package:collection/collection.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/generated/openapi.enums.swagger.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/super_admin/providers/permissions_list_provider.dart';
import 'package:titan/super_admin/tools/function.dart';
import 'package:titan/super_admin/ui/pages/permissions/permission_row.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/tools/ui/styleguide/bottom_modal_template.dart';

class PermissionDetailModal extends HookConsumerWidget {
  final String permissionName;
  final List<String> accountTypes;
  final List<CoreGroupSimple> groups;

  const PermissionDetailModal({
    super.key,
    required this.permissionName,
    required this.accountTypes,
    required this.groups,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final screenHeight = MediaQuery.of(context).size.height;
    final modalMaxHeight = screenHeight * 0.85;
    final bodyHeight = (modalMaxHeight - 190)
        .clamp(220.0, screenHeight * 0.65)
        .toDouble();
    final actionPermissionName = permissionName.contains('.')
        ? permissionName.split('.').last
        : permissionName;
    final permissions = ref.watch(mappedPermissionsProvider);
    final permissionsNotifier = ref.read(permissionsProvider.notifier);
    final permission =
        permissions[permissionName] ?? permissions[actionPermissionName];

    Future<void> runPermissionUpdate(Future<bool> Function() action) async {
      final success = await action();
      if (!success && context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(l10n.adminError)));
      }
    }

    final authorizedAccountTypes = permission?.accountTypes ?? [];
    final authorizedGroupIds = permission?.groups ?? [];

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: modalMaxHeight),
      child: BottomModalTemplate(
        title: capitalizePermissionName(permissionName),
        child: SizedBox(
          height: bodyHeight,
          child: Scrollbar(
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SectionHeader(title: l10n.adminAccountTypes),
                  ...accountTypes.map((accountType) {
                    final isAuthorized = authorizedAccountTypes
                        .map((item) => item.name)
                        .contains(snakeToCamelCase(accountType));
                    // A label the enum does not cover (a renamed account
                    // type, a locale-specific string) has no row to render:
                    // the bare `firstWhere` threw `Bad state: No element`
                    // and took the whole modal down.
                    final accountTypeValue = AccountType.values
                        .firstWhereOrNull(
                          (type) =>
                              type.name.contains(snakeToCamelCase(accountType)),
                        );
                    if (accountTypeValue == null) {
                      return const SizedBox.shrink();
                    }
                    final model = CoreAccountTypePermission(
                      permissionName: actionPermissionName,
                      accountType: accountTypeValue,
                    );
                    return PermissionRow(
                      label: accountType,
                      isAuthorized: isAuthorized,
                      onAuthorize: () async {
                        if (permission == null) {
                          return;
                        }
                        final updatedAccountTypes = [
                          ...permission.accountTypes,
                          model.accountType,
                        ];
                        await runPermissionUpdate(
                          () => permissionsNotifier.addAccountTypePermission(
                            permission.copyWith(
                              accountTypes: updatedAccountTypes,
                            ),
                            model,
                          ),
                        );
                      },
                      onUnauthorize: () async {
                        if (permission == null) {
                          return;
                        }
                        final updatedAccountTypes = permission.accountTypes
                            .where(
                              (a) => !a.name.contains(
                                snakeToCamelCase(accountType),
                              ),
                            )
                            .toList();
                        await runPermissionUpdate(
                          () => permissionsNotifier.deleteAccountTypePermission(
                            permission.copyWith(
                              accountTypes: updatedAccountTypes,
                            ),
                            model,
                          ),
                        );
                      },
                    );
                  }),
                  const SizedBox(height: 16),
                  _SectionHeader(title: l10n.adminGroups),
                  ...groups.map((group) {
                    final isAuthorized = authorizedGroupIds.contains(group.id);
                    final model = CoreGroupPermission(
                      permissionName: actionPermissionName,
                      groupId: group.id,
                    );
                    return PermissionRow(
                      label: group.name,
                      isAuthorized: isAuthorized,
                      onAuthorize: () async {
                        if (permission == null) {
                          return;
                        }
                        final updatedGroups = [...permission.groups, group.id];
                        await runPermissionUpdate(
                          () => permissionsNotifier.addGroupPermission(
                            permission.copyWith(groups: updatedGroups),
                            model,
                          ),
                        );
                      },
                      onUnauthorize: () async {
                        if (permission == null) {
                          return;
                        }
                        final updatedGroups = permission.groups
                            .where((g) => g != group.id)
                            .toList();
                        await runPermissionUpdate(
                          () => permissionsNotifier.deleteGroupPermission(
                            permission.copyWith(groups: updatedGroups),
                            model,
                          ),
                        );
                      },
                    );
                  }),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: ColorConstants.tertiary,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Container(height: 1, color: ColorConstants.onBackground),
          ),
        ],
      ),
    );
  }
}
