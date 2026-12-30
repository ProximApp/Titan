import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tools/providers/list_notifier_api.dart';
import 'package:titan/tools/repository/repository.dart';

class ShotgunListNotifier extends ListNotifierAPI<EventSimple> {
  Openapi get repository => ref.watch(repositoryProvider);

  @override
  AsyncValue<List<EventSimple>> build() {
    loadShotgunList();
    return const AsyncValue.loading();
  }

  Future<AsyncValue<List<EventSimple>>> loadShotgunList() async {
    return await loadList(repository.ticketsEventsGet);
  }

  Future<bool> createTicketEvent(EventCreate event) async {
    return handleState((_) async {
      final response = await repository.ticketsAdminEventsPost(body: event);
      if (!response.isSuccessful) {
        throw response.error ?? Exception('Failed to create ticket event');
      }
      // The POST body is an admin event, while the list holds simple events:
      // reload the list from the backend instead of recasting the response.
      await loadShotgunList();
      return true;
    }, 'Cannot add while loading');
  }
}

final ticketEventListProvider =
    NotifierProvider<ShotgunListNotifier, AsyncValue<List<EventSimple>>>(
      ShotgunListNotifier.new,
    );
