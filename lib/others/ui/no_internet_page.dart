import 'package:material_ui/material_ui.dart';
import 'package:titan/tools/functions.dart';
import 'package:titan/tools/ui/heroicons.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/auth/providers/is_connected_provider.dart';
import 'package:titan/auth/providers/openid_provider.dart';
import 'package:titan/router.dart';
import 'package:titan/tools/constants.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/l10n/app_localizations.dart';

class NoInternetPage extends HookConsumerWidget {
  const NoInternetPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isConnectedNotifier = ref.watch(isConnectedProvider.notifier);
    return Scaffold(
      body: Container(
        color: ColorConstants.background,
        padding: const EdgeInsets.all(30),
        height: MediaQuery.of(context).size.height * 0.90,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const HeroIcon(HeroIcons.signalSlash, size: 150),
              const SizedBox(height: 20),
              Center(
                child: Text(
                  AppLocalizations.of(context)!
                      .othersUnableToConnectToServer(getTitanHost()),
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 20),
                ),
              ),
              const SizedBox(height: 20),
              Center(
                child: Text(
                  AppLocalizations.of(context)!.othersCheckInternetConnection,
                ),
              ),
              const SizedBox(height: 40),
              GestureDetector(
                onTap: () async {
                  await isConnectedNotifier.isInternet();
                  if (!context.mounted || !ref.read(isConnectedProvider)) {
                    return;
                  }
                  // The session could not be renewed during the outage either
                  if (!ref.read(isLoggedInProvider)) {
                    final isSettled = await ref
                        .read(authTokenProvider.notifier)
                        .restoreSession();
                    if (!isSettled) return;
                  }
                  // The navigation bar appears with the session, which builds
                  // the navigator again on this page: leave it afterwards
                  await WidgetsBinding.instance.endOfFrame;
                  // Waits for the user, then opens the page first asked for
                  QR.to(AppRouter.loading);
                },
                child: Container(
                  padding: const EdgeInsets.only(top: 12, bottom: 15),
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        ColorConstants.gradient1,
                        ColorConstants.gradient2,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: ColorConstants.gradient1.withValues(alpha: 0.2),
                        blurRadius: 10,
                        offset: const Offset(0, 5),
                      ),
                    ],
                    borderRadius: BorderRadius.circular(15),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      const HeroIcon(
                        HeroIcons.arrowPath,
                        size: 35,
                        color: Colors.white,
                      ),
                      Text(
                        AppLocalizations.of(context)!.othersRetry,
                        style: const TextStyle(
                          fontSize: 25,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
