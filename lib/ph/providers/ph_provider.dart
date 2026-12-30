import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/ph/providers/is_ph_admin_provider.dart';
import 'package:titan/tools/repository/repository.dart';

class PhNotifier extends Notifier<PaperComplete> {
  @override
  PaperComplete build() {
    return PaperComplete.empty();
  }

  void setPh(PaperComplete ph) {
    state = ph;
  }
}

final phProvider = NotifierProvider<PhNotifier, PaperComplete>(PhNotifier.new);

final paperByIdProvider = FutureProvider.family<PaperComplete, String>((
  ref,
  phId,
) async {
  final repository = ref.watch(repositoryProvider);
  final response = ref.watch(isPhAdminProvider)
      ? await repository.phAdminGet()
      : await repository.phGet();
  if (!response.isSuccessful || response.body == null) {
    throw StateError('PH paper not found: $phId');
  }
  for (final paper in response.body!) {
    if (paper.id == phId) return paper;
  }
  throw StateError('PH paper not found: $phId');
});
