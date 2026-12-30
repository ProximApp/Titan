import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:titan/tools/ui/heroicons.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/navigation/providers/navbar_visibility_provider.dart';
import 'package:titan/mypayment/providers/can_pay_provider.dart';
import 'package:titan/mypayment/providers/my_wallet_provider.dart';
import 'package:titan/mypayment/tools/can_pay.dart' show CanPayError;
import 'package:titan/navigation/ui/scroll_to_hide_navbar.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tickets/adapters/category.dart';
import 'package:titan/tickets/providers/checkout_provider.dart';
import 'package:titan/tickets/providers/ticket_event_provider.dart';
import 'package:titan/tickets/providers/user_tickets_provider.dart';
import 'package:titan/tickets/router.dart';
import 'package:titan/tickets/ui/components/sold_out_badge.dart';
import 'package:titan/tickets/ui/tickets_module.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/tools/functions.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/tools/web-window-callback/web_window_with_callback.dart';
import 'package:url_launcher/url_launcher.dart';

/// Signature of the popup launcher the booking page hands the HelloAsso
/// payment URL to.
///
/// The shim is a conditional import: off the browser it resolves to
/// `else.dart`, whose only statement is a throw. So `helloAssoCallback` — the
/// entire web booking arm, success and refused alike — could never run in a
/// VM test. These two providers are the seam those tests override; production
/// keeps `kIsWeb` and the real shim.
typedef BookWebWindowOpener = void Function(
  String windowUrl,
  String windowName, {
  required void Function() completerFutureCallback,
  required Future<void> Function(String) loginCallback,
  void Function()? popupBlockedCallback,
});

/// Whether the browser flow is in play. Defaults to [kIsWeb]; the override
/// exists so the VM test run can reach the web booking arm — the site redirect
/// URL and the HelloAsso popup — which `kIsWeb` makes unreachable there.
final bookingIsWebProvider = Provider<bool>((ref) => kIsWeb);

/// Opens the HelloAsso payment popup. Defaults to the real shim.
final bookingWebWindowOpenerProvider = Provider<BookWebWindowOpener>(
  (ref) => webWindowWithCallback,
);

class BookTicketPage extends HookConsumerWidget {
  const BookTicketPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pathForwarding = ref.watch(pathForwardingProvider);
    final ticketEventId = pathForwarding.queryParameters?['ticketEventId'];
    final l10n = AppLocalizations.of(context)!;
    if (ticketEventId == null || ticketEventId.isEmpty) {
      return TicketTemplate(
        child: Center(
          child: Text(
            l10n.ticketsNotFound,
            style: TextStyle(color: ColorConstants.tertiary),
          ),
        ),
      );
    }

    final ticketEventAsync = ref.watch(
      publicTicketEventByIdProvider(ticketEventId),
    );

    return TicketTemplate(
      child: AsyncChild<EventPublic>(
        value: ticketEventAsync,
        builder: (context, ticketEvent) =>
            _TicketEventContent(ticketEvent: ticketEvent),
      ),
    );
  }
}

class _TicketEventContent extends HookConsumerWidget {
  const _TicketEventContent({required this.ticketEvent});

  final EventPublic ticketEvent;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final timeFormat = DateFormat.Hm('fr');

    final selectedCategory = useState<CategoryPublic?>(null);
    final selectedSession = useState<SessionPublic?>(null);
    final selectedPaymentProvider = useState<String?>('helloasso');
    final answersMap = useState<Map<String, dynamic>>({});
    final checkoutState = ref.watch(checkoutProvider);
    final walletAsync = ref.watch(myWalletProvider);
    final canPayAsync = ref.watch(canPayProvider);
    final isWebPlatform = ref.watch(bookingIsWebProvider);
    final openWindowShim = ref.watch(bookingWebWindowOpenerProvider);
    final l10n = AppLocalizations.of(context)!;

    // Hide navbar when page loads
    useEffect(() {
      final navbarNotifier = ref.read(navbarVisibilityProvider.notifier);
      // Use a microtask to avoid modifying provider during build
      Future.microtask(() {
        navbarNotifier.hide();
      });
      return () {
        // Show navbar again when leaving the page
        navbarNotifier.show();
      };
    }, []);

    // Pre-calculate valid categories and sessions
    final validCategories = ticketEvent.categories
        .where((c) => c.name.trim().isNotEmpty && !c.disabled)
        .toList();
    final validSessions = ticketEvent.sessions
        .where((s) => s.name.trim().isNotEmpty && !s.disabled)
        .toList();
    final isEventSoldOut = ticketEvent.soldOut;

    // Helper to get payment method from provider value
    RequestType getPaymentMethod(String? provider) {
      return provider == 'helloasso'
          ? RequestType.transferRequest
          : RequestType.transactionRequest;
    }

    // Helper to get redirect URL
    String getRedirectUrl() {
      return isWebPlatform
          ? "${getTitanURL()}tickets"
          : "${getTitanURLScheme()}://tickets";
    }

    // A field that was filled then cleared is no answer: sending it would have
    // the backend charge for the question.
    bool isAnswered(QuestionPublic question) {
      final answer = answersMap.value[question.id];
      return answer != null && !(answer is String && answer.trim().isEmpty);
    }

    final answeredQuestions = ticketEvent.questions.where(isAnswered).toList();
    final hasUnreadableAnswer = answersMap.value.values.contains(
      _unreadableAnswer,
    );

    // Helper to build answers list from answersMap
    List<AnswerCreate> buildAnswersList() {
      return answeredQuestions
          .map(
            (q) =>
                AnswerCreate(questionId: q.id, answer: answersMap.value[q.id]),
          )
          .toList();
    }

    // Check if all required questions are answered
    bool areAllRequiredQuestionsAnswered() =>
        ticketEvent.questions.where((q) => q.required).every(isAnswered);

    // Helper to get the effective category ID (handles auto-selection)
    String getEffectiveCategoryId() {
      if (selectedCategory.value != null) {
        return selectedCategory.value!.id;
      }
      if (validCategories.length == 1) {
        return validCategories.first.id;
      }
      return '';
    }

    // Helper to get the effective session ID (handles auto-selection)
    String getEffectiveSessionId() {
      if (selectedSession.value != null) {
        return selectedSession.value!.id;
      }
      if (validSessions.length == 1) {
        return validSessions.first.id;
      }
      return '';
    }

    // Update checkout when category or session changes
    final checkout = useState<Checkout>(
      Checkout(
        categoryId: getEffectiveCategoryId(),
        sessionId: getEffectiveSessionId(),
        answers: [],
        mypaymentRequestMethod: getPaymentMethod(selectedPaymentProvider.value),
        mypaymentTransferRedirectUrl: getRedirectUrl(),
      ),
    );

    // Sync checkout with selection changes
    useEffect(
      () {
        checkout.value = Checkout(
          categoryId: getEffectiveCategoryId(),
          sessionId: getEffectiveSessionId(),
          answers: buildAnswersList(),
          mypaymentRequestMethod: getPaymentMethod(
            selectedPaymentProvider.value,
          ),
          mypaymentTransferRedirectUrl: getRedirectUrl(),
        );
        return null;
      },
      [
        selectedCategory.value,
        selectedSession.value,
        selectedPaymentProvider.value,
        answersMap.value,
        validCategories,
        validSessions,
      ],
    );

    // Helper functions for payment
    Future<void> tryLaunchUrl(String url) async {
      if (!await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      )) {
        throw Exception(l10n.paiementCantLaunchURL);
      }
    }

    void helloAssoCallback(String paymentUrl) async {
      openWindowShim(
        paymentUrl,
        "HelloAsso",
        completerFutureCallback: () {
          // Clear checkout and redirect to /tickets when popup is closed
          ref.read(checkoutProvider.notifier).reset();
          QR.to('/tickets');
        },
        popupBlockedCallback: () => displayToast(
          context,
          TypeMsg.error,
          l10n.paiementPleaseAcceptPopup,
        ),
        loginCallback: (String data) async {
          final receivedUri = Uri.parse(data);
          final code = receivedUri.queryParameters["code"];
          if (code == "succeeded") {
            displayToast(context, TypeMsg.msg, l10n.ticketsBookSuccess);
          } else {
            displayToast(
              context,
              TypeMsg.error,
              l10n.paiementRefusedTransaction,
            );
          }
        },
      );
    }

    // Handle success/error states
    useEffect(() {
      if (checkoutState.isSuccess && checkoutState.checkout != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          // Show navbar before navigating to payment or success page
          ref.read(navbarVisibilityProvider.notifier).show();
          final checkout = checkoutState.checkout!;
          if (checkout.paymentUrl != null && checkout.paymentUrl!.isNotEmpty) {
            // CAS HELLOASSO - URL externe à ouvrir
            ref.read(checkoutProvider.notifier).reset();
            if (isWebPlatform) {
              // The page stays put while the HelloAsso popup is open. Its
              // callbacks answer the payment LATER — after a navigation the
              // page would already be gone, and both `displayToast`'s
              // localization lookup and its overlay lookup need a live
              // context, so a completed payment reported nothing at all (it
              // threw instead). The popup's completer navigates to /tickets
              // once it closes.
              helloAssoCallback(checkout.paymentUrl!);
            } else {
              QR.to(TicketsRouter.root);
              try {
                await tryLaunchUrl(checkout.paymentUrl!);
              } catch (e) {
                if (context.mounted) {
                  displayToast(context, TypeMsg.error, e.toString());
                }
              }
            }
          } else if (checkout.price > 0) {
            // CAS MYEMPAY - prix > 0 mais pas d'URL, rediriger vers mypayment
            ref.read(checkoutProvider.notifier).reset();
            ref.read(pathForwardingProvider.notifier).forward('/mypayment');
            QR.to('/mypayment');
          } else {
            // CAS GRATUIT - rediriger vers la page des tickets avec message de succès
            ref.read(checkoutProvider.notifier).reset();
            // Refresh the user's tickets so the newly booked free ticket shows
            // up immediately after the redirect.
            ref.read(userTicketsProvider.notifier).loadUserTickets();
            if (context.mounted) {
              displayToast(context, TypeMsg.msg, l10n.ticketsBookSuccess);
            }
            QR.to(TicketsRouter.root);
          }
        });
      } else if (checkoutState.error != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            // Map translation keys to localized messages
            String errorMessage;
            switch (checkoutState.error) {
              case 'ticketsSessionSoldOut':
                errorMessage = l10n.ticketsSessionSoldOut;
                break;
              default:
                errorMessage = checkoutState.error!;
            }
            displayToast(context, TypeMsg.error, errorMessage);
          }
          // Reset after showing error
          ref.read(checkoutProvider.notifier).reset();
        });
      }
      return null;
    }, [checkoutState.isSuccess, checkoutState.error]);

    // Auto-select category or session if there's only one
    useEffect(() {
      if (validCategories.length == 1 && selectedCategory.value == null) {
        selectedCategory.value = validCategories.first;
      }
      if (validSessions.length == 1 && selectedSession.value == null) {
        selectedSession.value = validSessions.first;
      }
      // Also update checkout immediately when auto-selection happens
      if ((validCategories.length == 1 || validSessions.length == 1) &&
          (selectedCategory.value == null || selectedSession.value == null)) {
        checkout.value = Checkout(
          categoryId:
              selectedCategory.value?.id ??
              (validCategories.length == 1 ? validCategories.first.id : ''),
          sessionId:
              selectedSession.value?.id ??
              (validSessions.length == 1 ? validSessions.first.id : ''),
          answers: buildAnswersList(),
          mypaymentRequestMethod: getPaymentMethod(
            selectedPaymentProvider.value,
          ),
          mypaymentTransferRedirectUrl: getRedirectUrl(),
        );
      }
      return null;
    }, [validCategories, validSessions]);

    final scrollController = useScrollController();

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: ScrollToHideNavbar(
        controller: scrollController,
        child: SingleChildScrollView(
          controller: scrollController,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.ticketsBookTicket,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  color: ColorConstants.title,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 16),
              Card(
                elevation: 0,
                color: ColorConstants.background2.withValues(alpha: 0.06),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: ColorConstants.mainBorder.withValues(alpha: 0.3),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          HeroIcon(
                            HeroIcons.ticket,
                            size: 20,
                            color: ColorConstants.main,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              ticketEvent.name,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(color: ColorConstants.onTertiary),
                            ),
                          ),
                          if (isEventSoldOut) ...[
                            const SizedBox(width: 8),
                            const SoldOutBadge(),
                          ],
                        ],
                      ),
                      if (isEventSoldOut) ...[
                        const SizedBox(height: 12),
                        Text(
                          l10n.ticketsEventSoldOut,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: ColorConstants.error),
                        ),
                      ],
                      if (validCategories.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text(
                          l10n.ticketsCategoryLabel,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: ColorConstants.secondary),
                        ),
                        const SizedBox(height: 8),
                        ...validCategories.map((category) {
                          final isSelected =
                              selectedCategory.value?.id == category.id;
                          final isCategorySoldOut =
                              category.soldOut || isEventSoldOut;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              onTap: isCategorySoldOut
                                  ? null
                                  : () => selectedCategory.value = category,
                              borderRadius: BorderRadius.circular(8),
                              child: Opacity(
                                opacity: isCategorySoldOut ? 0.5 : 1,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? ColorConstants.main.withValues(
                                            alpha: 0.1,
                                          )
                                        : ColorConstants.background2.withValues(
                                            alpha: 0.05,
                                          ),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isSelected
                                          ? ColorConstants.main
                                          : ColorConstants.mainBorder
                                                .withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        isSelected
                                            ? Icons.radio_button_checked
                                            : Icons.radio_button_unchecked,
                                        size: 20,
                                        color: isSelected
                                            ? ColorConstants.main
                                            : ColorConstants.tertiary,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          category.name.trim(),
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    ColorConstants.onTertiary,
                                                fontWeight: isSelected
                                                    ? FontWeight.w600
                                                    : FontWeight.normal,
                                              ),
                                        ),
                                      ),
                                      if (isCategorySoldOut) ...[
                                        const SoldOutBadge(),
                                        const SizedBox(width: 8),
                                      ],
                                      Text(
                                        '${category.priceInEuros}€',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodyMedium
                                            ?.copyWith(
                                              color: ColorConstants.main,
                                              fontWeight: FontWeight.bold,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                      if (validSessions.isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text(
                          l10n.ticketsSessionLabel,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: ColorConstants.secondary),
                        ),
                        const SizedBox(height: 8),
                        ...validSessions.map((session) {
                          final isSelected =
                              selectedSession.value?.id == session.id;
                          final isSessionSoldOut =
                              session.soldOut || isEventSoldOut;
                          final sessionTime = timeFormat.format(
                            session.startDatetime,
                          );
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: InkWell(
                              onTap: isSessionSoldOut
                                  ? null
                                  : () => selectedSession.value = session,
                              borderRadius: BorderRadius.circular(8),
                              child: Opacity(
                                opacity: isSessionSoldOut ? 0.5 : 1,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? ColorConstants.main.withValues(
                                            alpha: 0.1,
                                          )
                                        : ColorConstants.background2.withValues(
                                            alpha: 0.05,
                                          ),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                      color: isSelected
                                          ? ColorConstants.main
                                          : ColorConstants.mainBorder
                                                .withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        isSelected
                                            ? Icons.radio_button_checked
                                            : Icons.radio_button_unchecked,
                                        size: 20,
                                        color: isSelected
                                            ? ColorConstants.main
                                            : ColorConstants.tertiary,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(
                                          '${session.name.trim()} - $sessionTime',
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodyMedium
                                              ?.copyWith(
                                                color:
                                                    ColorConstants.onTertiary,
                                                fontWeight: isSelected
                                                    ? FontWeight.w600
                                                    : FontWeight.normal,
                                              ),
                                        ),
                                      ),
                                      if (isSessionSoldOut)
                                        const SoldOutBadge(),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        }),
                      ],
                      // Questions section
                      if (ticketEvent.questions
                          .where((q) => !q.disabled)
                          .isNotEmpty) ...[
                        const SizedBox(height: 24),
                        Text(
                          l10n.ticketsQuestions,
                          style: Theme.of(context).textTheme.labelLarge
                              ?.copyWith(color: ColorConstants.secondary),
                        ),
                        const SizedBox(height: 8),
                        ...ticketEvent.questions.where((q) => !q.disabled).map((
                          question,
                        ) {
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: _QuestionAnswerField(
                              question: question,
                              value: answersMap.value[question.id],
                              onChanged: (value) {
                                answersMap.value = {
                                  ...answersMap.value,
                                  question.id: value,
                                };
                              },
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              // Payment section - only show if price > 0
              if (selectedCategory.value != null) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      l10n.ticketsTotal,
                      style: Theme.of(context).textTheme.bodyLarge
                          ?.copyWith(color: ColorConstants.onTertiary),
                    ),
                    Text(
                      '${selectedCategory.value!.priceInEuros}€',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        color: ColorConstants.main,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                // Only show payment method if price > 0
                if (selectedCategory.value!.priceInEuros > 0) ...[
                  Text(
                    l10n.ticketsPaymentMethod,
                    style: Theme.of(context).textTheme.labelLarge
                        ?.copyWith(color: ColorConstants.secondary),
                  ),
                  const SizedBox(height: 12),
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () =>
                                selectedPaymentProvider.value = 'helloasso',
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              padding: const EdgeInsets.symmetric(vertical: 16),
                              decoration: BoxDecoration(
                                color:
                                    selectedPaymentProvider.value == 'helloasso'
                                    ? ColorConstants.main.withValues(alpha: 0.1)
                                    : ColorConstants.background2.withValues(
                                        alpha: 0.05,
                                      ),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color:
                                      selectedPaymentProvider.value ==
                                          'helloasso'
                                      ? ColorConstants.main
                                      : ColorConstants.mainBorder.withValues(
                                          alpha: 0.3,
                                        ),
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    height: 28,
                                    child: SvgPicture.asset(
                                      'assets/images/helloasso.svg',
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                  const SizedBox(height: 10),
                                  Text(
                                    'HelloAsso',
                                    style: Theme.of(context).textTheme.bodySmall
                                        ?.copyWith(
                                          color:
                                              selectedPaymentProvider.value ==
                                                  'helloasso'
                                              ? ColorConstants.main
                                              : ColorConstants.tertiary,
                                          fontWeight:
                                              selectedPaymentProvider.value ==
                                                  'helloasso'
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                        ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Builder(
                          builder: (context) {
                            final canPayResult = canPayAsync.asData?.value;
                            final canPayOk = canPayResult?.success ?? false;
                            final balanceInCents =
                                walletAsync.value?.balance ?? 0;
                            final categoryPriceCents =
                                selectedCategory.value?.price ?? 0;
                            final hasInsufficientBalance =
                                canPayOk && balanceInCents < categoryPriceCents;
                            final isDisabled =
                                !canPayOk || hasInsufficientBalance;
                            final isSelected =
                                selectedPaymentProvider.value == 'myempay';

                            // Auto-switch to helloasso if myempay can't pay
                            if (isDisabled && isSelected) {
                              WidgetsBinding.instance.addPostFrameCallback((_) {
                                selectedPaymentProvider.value = 'helloasso';
                              });
                            }

                            String? disabledReason;
                            if (!canPayOk && canPayResult?.error != null) {
                              disabledReason = switch (canPayResult!.error!) {
                                CanPayError.tosNotAccepted =>
                                  l10n.paiementPleaseAcceptTOS,
                                CanPayError.noDevice =>
                                  l10n.paiementDeviceNotRegistered,
                                CanPayError.deviceInactive =>
                                  l10n.paiementDeviceNotActivated,
                                CanPayError.deviceRevoked =>
                                  l10n.paiementDeviceRevoked,
                                CanPayError.insufficientBalance =>
                                  l10n.paiementInsufficientFunds,
                              };
                            } else if (hasInsufficientBalance) {
                              disabledReason = l10n.paiementInsufficientFunds;
                            }

                            return Expanded(
                              child: InkWell(
                                onTap: isDisabled
                                    ? null
                                    : () => selectedPaymentProvider.value =
                                          'myempay',
                                borderRadius: BorderRadius.circular(12),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? ColorConstants.main.withValues(
                                            alpha: 0.1,
                                          )
                                        : isDisabled
                                        ? ColorConstants.background2.withValues(
                                            alpha: 0.02,
                                          )
                                        : ColorConstants.background2.withValues(
                                            alpha: 0.05,
                                          ),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isSelected
                                          ? ColorConstants.main
                                          : isDisabled
                                          ? ColorConstants.mainBorder
                                                .withValues(alpha: 0.1)
                                          : ColorConstants.mainBorder
                                                .withValues(alpha: 0.3),
                                    ),
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      SizedBox(
                                        height: 28,
                                        child: Image.asset(
                                          'assets/images/logo_prod.webp',
                                          fit: BoxFit.contain,
                                          color: isDisabled
                                              ? ColorConstants.tertiary
                                                    .withValues(alpha: 0.5)
                                              : null,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        'myempay',
                                        style: Theme.of(context)
                                            .textTheme
                                            .bodySmall
                                            ?.copyWith(
                                              color: isSelected
                                                  ? ColorConstants.main
                                                  : isDisabled
                                                  ? ColorConstants.tertiary
                                                        .withValues(alpha: 0.5)
                                                  : ColorConstants.tertiary,
                                              fontWeight: isSelected
                                                  ? FontWeight.w600
                                                  : FontWeight.normal,
                                            ),
                                      ),
                                      if (disabledReason != null)
                                        Text(
                                          disabledReason,
                                          style: Theme.of(context)
                                              .textTheme
                                              .bodySmall
                                              ?.copyWith(
                                                color: ColorConstants.error,
                                                fontSize: 10,
                                              ),
                                          textAlign: TextAlign.center,
                                        ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                  if (selectedPaymentProvider.value == 'helloasso') ...[
                    const SizedBox(height: 8),
                    Text(
                      l10n.ticketsHelloAssoPersonalLinkWarning,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: ColorConstants.tertiary,
                        fontSize: 11,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  ],
                ],
              ],
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed:
                      checkoutState.isCreating ||
                          isEventSoldOut ||
                          selectedCategory.value == null ||
                          (selectedCategory.value?.soldOut ?? false) ||
                          (validSessions.isNotEmpty &&
                              selectedSession.value == null) ||
                          (selectedSession.value?.soldOut ?? false) ||
                          !areAllRequiredQuestionsAnswered() ||
                          hasUnreadableAnswer
                      ? null
                      : () async {
                          final notifier = ref.read(checkoutProvider.notifier);
                          await notifier.createCheckout(
                            checkout.value,
                            ticketEvent.id,
                          );
                        },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: ColorConstants.main,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    disabledBackgroundColor: ColorConstants.main.withValues(
                      alpha: 0.3,
                    ),
                  ),
                  child: checkoutState.isCreating
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Colors.white,
                            ),
                          ),
                        )
                      : Text(
                          l10n.ticketsReserve,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              const SizedBox(height: 24),
              // Bottom safe area padding
              SafeArea(top: false, child: const SizedBox()),
            ],
          ),
        ),
      ),
    );
  }
}

/// Stands for a number field holding something else, which is neither an answer
/// nor the absence of one: the booking waits for it to be corrected.
const Object _unreadableAnswer = Object();

// Widget for displaying a question and its answer input field
class _QuestionAnswerField extends StatelessWidget {
  final QuestionPublic question;
  final dynamic value;
  final ValueChanged<dynamic> onChanged;

  const _QuestionAnswerField({
    required this.question,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isRequired = question.required;
    final hasError =
        isRequired &&
        (value == null || (value is String && value.trim().isEmpty));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '${question.question}${isRequired ? ' *' : ''}',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
            color: hasError ? ColorConstants.error : ColorConstants.onTertiary,
            fontWeight: isRequired ? FontWeight.w500 : FontWeight.normal,
          ),
        ),
        const SizedBox(height: 8),
        _buildAnswerInput(context, l10n, isRequired),
      ],
    );
  }

  Widget _buildAnswerInput(
    BuildContext context,
    AppLocalizations l10n,
    bool isRequired,
  ) {
    switch (question.answerType) {
      case AnswerType.boolean:
        return Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: () => onChanged(true),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: value == true
                        ? ColorConstants.main.withValues(alpha: 0.1)
                        : ColorConstants.background2.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: value == true
                          ? ColorConstants.main
                          : ColorConstants.mainBorder.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        value == true
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 20,
                        color: value == true
                            ? ColorConstants.main
                            : ColorConstants.tertiary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        l10n.ticketsAnswerTypeBoolean.split('/').first.trim(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: value == true
                              ? ColorConstants.main
                              : ColorConstants.onTertiary,
                          fontWeight: value == true
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: InkWell(
                onTap: () => onChanged(false),
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: value == false
                        ? ColorConstants.main.withValues(alpha: 0.1)
                        : ColorConstants.background2.withValues(alpha: 0.05),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: value == false
                          ? ColorConstants.main
                          : ColorConstants.mainBorder.withValues(alpha: 0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        value == false
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 20,
                        color: value == false
                            ? ColorConstants.main
                            : ColorConstants.tertiary,
                      ),
                      const SizedBox(width: 12),
                      Text(
                        l10n.ticketsAnswerTypeBoolean.split('/').last.trim(),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: value == false
                              ? ColorConstants.main
                              : ColorConstants.onTertiary,
                          fontWeight: value == false
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );

      case AnswerType.number:
        return TextFormField(
          initialValue: value?.toString() ?? '',
          keyboardType: TextInputType.number,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (val) {
            if (isRequired && (val == null || val.trim().isEmpty)) {
              return l10n.ticketsQuestionRequiredLabel;
            }
            if (val != null && val.isNotEmpty && num.tryParse(val) == null) {
              return l10n.toolInvalidNumber;
            }
            return null;
          },
          decoration: _answerDecoration(l10n.ticketsAnswerTypeNumber),
          onChanged: (val) => onChanged(
            val.isEmpty ? null : num.tryParse(val) ?? _unreadableAnswer,
          ),
        );

      case AnswerType.text:
        return TextFormField(
          initialValue: value?.toString() ?? '',
          maxLines: 2,
          autovalidateMode: AutovalidateMode.onUserInteraction,
          validator: (val) {
            if (isRequired && (val == null || val.trim().isEmpty)) {
              return l10n.ticketsQuestionRequiredLabel;
            }
            return null;
          },
          decoration: _answerDecoration(l10n.ticketsAnswerTypeText),
          onChanged: onChanged,
        );
      case AnswerType.swaggerGeneratedUnknown:
        return const SizedBox.shrink();
    }
  }
}

/// The shared decoration of the free-text and number answer fields. They
/// differ only in their hint, and the two hand-written copies had already
/// drifted (one had a different error border) — one source is what keeps them
/// identical.
InputDecoration _answerDecoration(String hintText) => InputDecoration(
  hintText: hintText,
  filled: true,
  fillColor: ColorConstants.background2.withValues(alpha: 0.05),
  border: _answerBorder(ColorConstants.mainBorder.withValues(alpha: 0.3)),
  enabledBorder: _answerBorder(
    ColorConstants.mainBorder.withValues(alpha: 0.3),
  ),
  focusedBorder: _answerBorder(ColorConstants.main),
  errorBorder: _answerBorder(ColorConstants.error),
  contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
);

OutlineInputBorder _answerBorder(Color color) => OutlineInputBorder(
  borderRadius: BorderRadius.circular(8),
  borderSide: BorderSide(color: color),
);
