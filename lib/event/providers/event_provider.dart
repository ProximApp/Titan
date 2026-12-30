import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/tools/repository/repository.dart';

class EventNotifier extends Notifier<EventCompleteTicketUrl> {
  @override
  EventCompleteTicketUrl build() {
    return EventCompleteTicketUrl.empty();
  }

  void setEvent(EventCompleteTicketUrl event) {
    state = event;
  }

  void setRoom(String location) {
    state = state.copyWith(location: location);
  }
}

final eventProvider = NotifierProvider<EventNotifier, EventCompleteTicketUrl>(
  EventNotifier.new,
);

final eventByIdProvider = FutureProvider.family<EventCompleteTicketUrl, String>(
  (ref, eventId) async {
    final repository = ref.watch(repositoryProvider);
    final response = await repository.calendarEventsGet();
    if (!response.isSuccessful || response.body == null) {
      throw StateError('Could not load events');
    }
    for (final event in response.body!) {
      if (event.id == eventId) return event;
    }
    throw StateError('Event not found: $eventId');
  },
);
