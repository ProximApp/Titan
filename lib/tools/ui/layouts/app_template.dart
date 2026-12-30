import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/auth/providers/openid_provider.dart';
import 'package:titan/navigation/ui/navigation_template.dart';
import 'package:titan/version/providers/is_titan_up_to_date_provider.dart';

class AppTemplate extends HookConsumerWidget {
  final Widget child;
  const AppTemplate({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isLoggedIn = ref.watch(isLoggedInProvider);
    final check = ref.watch(isTitanUpToDateProvider);

    return check.maybeWhen(
      data: (value) {
        if (!value) {
          return child;
        }
        if (!isLoggedIn) {
          return child;
        }
        return NavigationTemplate(child: child);
      },
      orElse: () => child,
    );
  }
}
