import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/auth/providers/openid_provider.dart';
import 'package:titan/login/router.dart';
import 'package:titan/router.dart';
import 'package:titan/super_admin/providers/module_root_list_provider.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';
import 'package:titan/tools/ui/widgets/loader.dart';
import 'package:titan/user/providers/user_provider.dart';
import 'package:titan/version/providers/is_titan_up_to_date_provider.dart';
import 'package:qlevar_router/qlevar_router.dart';

class LoadingPage extends ConsumerWidget {
  const LoadingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoggedIn = ref.watch(isLoggedInProvider);
    final check = ref.watch(isTitanUpToDateProvider);
    final pathForwarding = ref.read(pathForwardingProvider);
    check.when(
      data: (value) {
        if (!value) {
          QR.to(AppRouter.update);
          return;
        }
        if (!isLoggedIn) {
          QR.to(LoginRouter.root);
        }
        final user = ref.watch(asyncUserProvider);
        user.when(
          data: (data) {
            // Without a page asked for, users allowed no module have their own
            if (pathForwarding.path == AppRouter.root &&
                ref.watch(moduleRootListProvider).isLoading) {
              return;
            }
            QR.to(pathForwarding.path);
          },
          error: (error, s) {
            QR.to(LoginRouter.root);
          },
          loading: () {},
        );
      },
      loading: () {},
      error: (error, stack) => QR.to(AppRouter.noInternet),
    );
    return const Scaffold(
      backgroundColor: ColorConstants.background,
      body: Loader(),
    );
  }
}
