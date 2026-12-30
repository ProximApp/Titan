import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/mypayment/providers/key_service_provider.dart';
import 'package:titan/mypayment/providers/payment_requests_provider.dart';
import 'package:titan/mypayment/ui/components/paiment_delegate/paiment_delegate_modal.dart';
import 'package:titan/navigation/providers/navbar_visibility_provider.dart';
import 'package:titan/tools/functions.dart';
import 'package:titan/tools/ui/styleguide/bottom_modal_template.dart';

/// Shows a payment request, to confirm or refuse.
///
/// Confirming takes the key of a registered device, which a browser never has:
/// the modal then explains it instead of offering a button that can not work.
Future<void> showRequestModal({
  required BuildContext context,
  required WidgetRef ref,
  required Request$ request,
  VoidCallback? onSuccess,
  bool isWeb = kIsWeb,
}) async {
  final keyService = ref.read(keyServiceProvider);
  final paymentRequestsNotifier = ref.read(paymentRequestsProvider.notifier);
  final hasKey =
      !isWeb &&
      await keyService.getKeyId() != null &&
      await keyService.getKeyPair() != null;
  if (!context.mounted) return;
  final l10n = AppLocalizations.of(context)!;

  await showCustomBottomModal(
    context: context,
    ref: ref,
    onCloseCallback: () {
      ref.read(navbarVisibilityProvider.notifier).show();
    },
    modal: PaimentDelegateModal(
      itemTitle: request.name,
      itemDescription: request.storeNote ?? '',
      itemPrice: request.total,
      itemExpirationDate: request.expirationDate,
      blockedReason: isWeb
          ? l10n.paiementConfirmOnRegisteredPhone
          : hasKey
          ? null
          : l10n.paiementRegisterDeviceToConfirm,
      onConfirm: () async {
        final keyId = await keyService.getKeyId();
        final keyPair = await keyService.getKeyPair();
        if (keyId == null || keyPair == null) {
          if (context.mounted) {
            displayToast(
              context,
              TypeMsg.error,
              l10n.paiementPaymentRequestError,
            );
          }
          return false;
        }
        final now = DateTime.now();
        final data = jsonEncode({
          "id": request.id,
          "tot": request.total,
          "iat": now.toUtc().toIso8601String(),
          "key": keyId,
          "store": true,
        });
        final signature = base64Encode(
          (await keyService.signMessage(keyPair, data.codeUnits)).bytes,
        );
        final validation = SignedContent(
          id: request.id,
          tot: request.total,
          iat: now,
          key: keyId,
          store: true,
          signature: signature,
        );
        final success = await paymentRequestsNotifier.acceptRequest(
          request,
          validation,
        );
        if (context.mounted) {
          displayToast(
            context,
            success ? TypeMsg.msg : TypeMsg.error,
            success
                ? l10n.paiementPaymentRequestAccepted
                : l10n.paiementPaymentRequestError,
          );
          if (success) onSuccess?.call();
        }
        return success;
      },
      onRefuse: () async {
        final success = await paymentRequestsNotifier.refuseRequest(request);
        if (context.mounted) {
          displayToast(
            context,
            success ? TypeMsg.msg : TypeMsg.error,
            success
                ? l10n.paiementPaymentRequestRefused
                : l10n.paiementPaymentRequestError,
          );
        }
      },
    ),
  );
}
