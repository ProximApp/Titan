import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/generated/openapi.enums.swagger.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/navigation/ui/scroll_to_hide_navbar.dart';
import 'package:titan/mypayment/providers/my_wallet_provider.dart';
import 'package:titan/mypayment/providers/payment_requests_provider.dart';
import 'package:titan/mypayment/providers/tos_provider.dart';
import 'package:titan/mypayment/providers/is_payment_admin.dart';
import 'package:titan/mypayment/providers/my_history_provider.dart';
import 'package:titan/mypayment/providers/my_stores_provider.dart';
import 'package:titan/mypayment/providers/register_provider.dart';
import 'package:titan/mypayment/providers/should_display_tos_dialog.dart';
import 'package:titan/mypayment/tools/functions.dart' as mypayment_functions;
import 'package:titan/mypayment/ui/components/show_request_modal.dart';
import 'package:titan/mypayment/ui/pages/main_page/account_card/account_card.dart';
import 'package:titan/mypayment/ui/pages/main_page/tos_dialog.dart';
import 'package:titan/mypayment/ui/pages/main_page/account_card/last_transactions.dart';
import 'package:titan/mypayment/ui/pages/main_page/flip_card.dart';
import 'package:titan/mypayment/ui/pages/main_page/seller_card/store_card.dart';
import 'package:titan/mypayment/ui/pages/main_page/seller_card/store_list.dart';
import 'package:titan/mypayment/ui/mypayment.dart';
import 'package:titan/tools/functions.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:titan/tools/ui/layouts/refresher.dart';

class PaymentMainPage extends HookConsumerWidget {
  const PaymentMainPage({super.key});

  static final Set<String> _handledKeys = {};
  static final Set<String> _shownPendingRequestIds = {};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    resetHandledKeys() {
      _handledKeys.clear();
    }

    final shouldDisplayTosDialog = ref.watch(shouldDisplayTosDialogProvider);
    final shouldDisplayTosDialogNotifier = ref.read(
      shouldDisplayTosDialogProvider.notifier,
    );
    final tos = ref.watch(tosProvider);
    final tosNotifier = ref.read(tosProvider.notifier);
    final registerNotifier = ref.read(registerProvider.notifier);
    final mySellers = ref.watch(myStoresProvider);
    final mySellersNotifier = ref.read(myStoresProvider.notifier);
    final myHistoryNotifier = ref.read(myHistoryProvider.notifier);
    final myWalletNotifier = ref.read(myWalletProvider.notifier);
    final isAdmin = ref.watch(isStructureAdminProvider);
    final flipped = useState(true);
    final paymentRequests = ref.watch(paymentRequestsProvider);
    final paymentRequestsNotifier = ref.read(paymentRequestsProvider.notifier);

    ref.listen(pathForwardingProvider, (previous, next) async {
      final params = next.queryParameters;
      if (params != null &&
          params["code"] == "succeeded" &&
          !_handledKeys.contains("code")) {
        _handledKeys.add("code");
        WidgetsBinding.instance.addPostFrameCallback((_) {
          displayToast(
            context,
            TypeMsg.msg,
            AppLocalizations.of(context)!.paiementSuccededTransaction,
          );
        });
      }
      await mySellersNotifier.getMyStores();
      await myHistoryNotifier.getHistory();
      await myWalletNotifier.getMyWallet();
    });

    final controller = useAnimationController(
      duration: const Duration(milliseconds: 500),
      initialValue: 0,
    );

    toggle() {
      flipped.value = !flipped.value;
      if (flipped.value) {
        controller.reverse();
        ref.invalidate(myWalletProvider);
        ref.invalidate(myHistoryProvider);
      } else {
        controller.forward();
      }
    }

    // The requests are shown one after the other: answering one updates the
    // list while its sheet is still open.
    final isRequestShown = useRef(false);
    final closedRequests = useState(0);
    Future<void> onShowRequestModal(Request$ request) async {
      try {
        await showRequestModal(
          context: context,
          ref: ref,
          request: request,
          onSuccess: () async {
            await myHistoryNotifier.getHistory();
            await myWalletNotifier.getMyWallet();
          },
        );
      } finally {
        isRequestShown.value = false;
        if (context.mounted) closedRequests.value++;
      }
    }

    useEffect(() {
      paymentRequestsNotifier.getRequests();
      return null;
    }, []);

    useEffect(() {
      paymentRequests.whenData((requests) {
        // Forget requests that are no longer pending so the modal can show
        // again if a new one arrives (but keep showing it only once each).
        _shownPendingRequestIds.removeWhere((id) {
          final request = requests.where((r) => r.id == id).firstOrNull;
          return request == null ||
              request.status != RequestStatus.proposed ||
              mypayment_functions.isRequestExpired(request);
        });
        final nextPending = requests
            .where(
              (r) =>
                  r.status == RequestStatus.proposed &&
                  !mypayment_functions.isRequestExpired(r) &&
                  !_shownPendingRequestIds.contains(r.id),
            )
            .toList();
        if (nextPending.isNotEmpty && !isRequestShown.value) {
          isRequestShown.value = true;
          _shownPendingRequestIds.add(nextPending.first.id);
          WidgetsBinding.instance.addPostFrameCallback((_) {
            onShowRequestModal(nextPending.first);
          });
        }
      });
      return null;
    }, [paymentRequests, closedRequests.value]);

    final tosFailed = tos.hasError;
    useEffect(() {
      if (!tosFailed) return null;
      Future.microtask(() async {
        final value = await registerNotifier.register();
        if (value) {
          // The wallet only exists from now on: its first reads failed too.
          await Future.wait([
            tosNotifier.getTOS(),
            myWalletNotifier.getMyWallet(),
            myHistoryNotifier.getHistory(),
          ]);
        }
      });
      return null;
    }, [tosFailed]);

    return PaymentTemplate(
      child: shouldDisplayTosDialog
          ? ScrollToHideNavbar(
              controller: ScrollController(),
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: const EdgeInsets.only(bottom: 60),
                child: TOSDialogBox(
                  descriptions: tos.maybeWhen(
                    orElse: () => '',
                    data: (tos) => tos.tosContent,
                  ),
                  title: AppLocalizations.of(context)!.paiementNewCGU,
                  onYes: () async {
                    final terms = tos.value;
                    if (terms == null) return;
                    // Signing also closes the dialog, which follows the terms.
                    final value = await tosNotifier.signTOS(
                      terms.copyWith(
                        acceptedTosVersion: terms.latestTosVersion,
                      ),
                    );
                    if (value) {
                      await mySellersNotifier.getMyStores();
                      await myHistoryNotifier.getHistory();
                      await myWalletNotifier.getMyWallet();
                      return;
                    }
                    if (context.mounted) {
                      displayToast(
                        context,
                        TypeMsg.error,
                        AppLocalizations.of(context)!.paiementTosNotAccepted,
                      );
                    }
                    // An outdated version would be refused again and again.
                    await tosNotifier.refreshTOS();
                  },
                  onNo: () {
                    shouldDisplayTosDialogNotifier.update(false);
                  },
                ),
              ),
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                return Refresher(
                  controller: ScrollController(),
                  onRefresh: () async {
                    await mySellersNotifier.getMyStores();
                    await myHistoryNotifier.getHistory();
                    await myWalletNotifier.getMyWallet();
                    await tosNotifier.getTOS();
                  },
                  child: Column(
                    children: [
                      const SizedBox(height: 10),
                      AsyncChild(
                        value: mySellers,
                        builder: (context, mySellers) {
                          if (mySellers.isEmpty && !isAdmin) {
                            return SizedBox(
                              height: 250,
                              width: MediaQuery.of(context).size.width,
                              child: AccountCard(
                                toggle: null,
                                resetHandledKeys: resetHandledKeys,
                              ),
                            );
                          }
                          return SizedBox(
                            height: 250,
                            width: MediaQuery.of(context).size.width,
                            child: FlipCard(
                              back: StoreCard(toggle: toggle),
                              front: AccountCard(
                                toggle: toggle,
                                resetHandledKeys: resetHandledKeys,
                              ),
                              controller: controller,
                            ),
                          );
                        },
                      ),
                      AnimatedBuilder(
                        animation: controller,
                        builder: (context, child) {
                          return Stack(
                            children: [
                              Visibility(
                                visible: controller.value.abs() < 1,
                                child: AnimatedOpacity(
                                  duration: const Duration(milliseconds: 300),
                                  opacity: 1 - controller.value.abs(),
                                  child: LastTransactions(
                                    maxHeight: constraints.maxHeight - 260,
                                  ),
                                ),
                              ),
                              Visibility(
                                visible: controller.value.abs() > 0,
                                child: AnimatedOpacity(
                                  duration: const Duration(milliseconds: 300),
                                  opacity: controller.value.abs(),
                                  child: StoreList(
                                    maxHeight: constraints.maxHeight - 260,
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
