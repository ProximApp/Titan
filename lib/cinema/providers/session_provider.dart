import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/tools/repository/repository.dart';

class SessionNotifier extends Notifier<CineSessionComplete> {
  @override
  CineSessionComplete build() {
    return CineSessionComplete.empty();
  }

  void setSession(CineSessionComplete event) {
    state = event;
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, CineSessionComplete>(
  SessionNotifier.new,
);

final sessionByIdProvider = FutureProvider.family<CineSessionComplete, String>((
  ref,
  sessionId,
) async {
  final repository = ref.watch(repositoryProvider);
  final response = await repository.cinemaSessionsGet();
  if (!response.isSuccessful || response.body == null) {
    throw StateError('Could not load cinema sessions');
  }
  for (final session in response.body!) {
    if (session.id == sessionId) return session;
  }
  throw StateError('Cinema session not found: $sessionId');
});
