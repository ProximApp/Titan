import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tools/providers/single_notifier_api.dart';
import 'package:titan/tools/repository/repository.dart';

class TOSNotifier extends SingleNotifierAPI<TOSSignatureResponse> {
  Openapi get tosRepository => ref.watch(repositoryProvider);

  @override
  AsyncValue<TOSSignatureResponse> build() {
    getTOS();
    return const AsyncValue.loading();
  }

  Future<AsyncValue<TOSSignatureResponse>> getTOS() async {
    return await load(tosRepository.mypaymentUsersMeTosGet);
  }

  /// Reads the terms again, keeping the loaded ones if they cannot be read.
  Future<void> refreshTOS() async {
    try {
      final response = await tosRepository.mypaymentUsersMeTosGet();
      final terms = response.body;
      if (response.isSuccessful && terms != null && ref.mounted) {
        state = AsyncValue.data(terms);
      }
    } catch (_) {
      // Offline: the terms already on screen can still be accepted later.
    }
  }

  Future<bool> signTOS(TOSSignatureResponse tos) async {
    return await update(
      () => tosRepository.mypaymentUsersMeTosPost(
        body: TOSSignature(acceptedTosVersion: tos.acceptedTosVersion),
      ),
      tos,
    );
  }
}

final tosProvider =
    NotifierProvider<TOSNotifier, AsyncValue<TOSSignatureResponse>>(
      TOSNotifier.new,
    );
