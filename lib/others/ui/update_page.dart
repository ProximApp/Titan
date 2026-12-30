import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:titan/tools/reload_app/reload_app.dart';
import 'package:titan/tools/ui/styleguide/button.dart';
import 'package:titan/tools/ui/heroicons.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/version/providers/titan_version_provider.dart';
import 'package:titan/l10n/app_localizations.dart';

class UpdatePage extends HookConsumerWidget {
  /// The web page gets its update by loading again, and not from a store.
  final bool isWeb;
  final VoidCallback onReload;

  const UpdatePage({super.key, this.isWeb = kIsWeb, this.onReload = reloadApp});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final titanVersion = ref.watch(titanVersionProvider).value ?? "";
    return Scaffold(
      backgroundColor: ColorConstants.background,
      body: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 30),
        child: Column(
          children: [
            const Spacer(flex: 2),
            const HeroIcon(HeroIcons.bellAlert, size: 100),
            const SizedBox(height: 50),
            Center(
              child: Text(
                isWeb
                    ? AppLocalizations.of(context)!.othersTooOldWebVersion
                    : AppLocalizations.of(context)!.othersTooOldVersion,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 20),
              ),
            ),
            if (isWeb) ...[
              const SizedBox(height: 30),
              Button(
                text: AppLocalizations.of(context)!.othersReload,
                onPressed: onReload,
              ),
            ],
            const Spacer(flex: 3),
            Text(
              "${AppLocalizations.of(context)!.othersVersion} $titanVersion",
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: Colors.black,
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }
}
