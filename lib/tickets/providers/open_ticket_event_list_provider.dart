import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tools/providers/list_notifier_api.dart';
import 'package:titan/tools/repository/repository.dart';

/// The ticket events anyone can currently book.
///
/// Kept apart from `ticketEventListProvider`, which also receives the events
/// being created, open or not.
class OpenTicketEventListNotifier extends ListNotifierAPI<EventSimple> {
  Openapi get repository => ref.watch(repositoryProvider);

  @override
  AsyncValue<List<EventSimple>> build() => const AsyncValue.loading();

  Future<AsyncValue<List<EventSimple>>> loadOpenTicketEvents() async {
    return await loadList(repository.ticketsEventsGet);
  }
}

final openTicketEventListProvider =
    NotifierProvider<
      OpenTicketEventListNotifier,
      AsyncValue<List<EventSimple>>
    >(OpenTicketEventListNotifier.new);
