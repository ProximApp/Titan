import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/event/providers/event_list_provider.dart';
import 'package:titan/feed/providers/admin_news_list_provider.dart';
import 'package:titan/feed/providers/is_feed_admin_provider.dart';
import 'package:titan/feed/tools/news_helper.dart';
import 'package:titan/generated/openapi.enums.swagger.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/super_admin/providers/has_permission_provider.dart';
import 'package:titan/super_admin/providers/permissions_list_provider.dart';
import 'package:titan/user/providers/user_provider.dart';

final canManageEventsProvider = Provider<bool>(
  (ref) => ref.watch(hasPermissionProvider("manage_events")),
);

final canHandleFeedRequestsProvider = Provider<bool>(
  (ref) => ref.watch(isFeedAdminProvider) || ref.watch(canManageEventsProvider),
);

/// Something to publish in the feed: an event of the calendar when [event] is
/// provided, else a news.
class FeedRequest {
  final News news;
  final EventCompleteTicketUrl? event;

  const FeedRequest({required this.news, this.event});

  factory FeedRequest.fromEvent(
    EventCompleteTicketUrl event, {
    bool isRejectedInFeed = false,
  }) => FeedRequest(
    event: event,
    news: News(
      id: event.id,
      title: event.name,
      start: event.start,
      end: event.end,
      entity: event.association.name,
      location: event.location,
      actionStart: event.ticketUrlOpening,
      module: "event",
      moduleObjectId: event.id,
      status: switch (event.decision) {
        Decision.approved =>
          isRejectedInFeed ? NewsStatus.rejected : NewsStatus.published,
        Decision.declined => NewsStatus.rejected,
        _ => NewsStatus.waitingApproval,
      },
    ),
  );
}

typedef FeedRequests = ({
  List<FeedRequest> requests,
  bool isLoading,
  Object? error,
});

/// Hyperion only creates the news of an event once the event is approved: the
/// events waiting for an answer have to be read from the calendar. The news of
/// these events are then left out, not to show them twice. They only tell if an
/// approved event was then rejected in the feed.
///
/// Each list is only requested when the user is allowed to read it.
final feedRequestsProvider = Provider<FeedRequests>((ref) {
  // The user and the permissions are loaded again with each new token
  if (ref.watch(asyncUserProvider).isLoading ||
      ref.watch(permissionsProvider).isLoading) {
    return (requests: [], isLoading: true, error: null);
  }

  final canManageEvents = ref.watch(canManageEventsProvider);
  final events = canManageEvents
      ? ref.watch(eventListProvider)
      : const AsyncValue.data(<EventCompleteTicketUrl>[]);
  final news = ref.watch(isFeedAdminProvider)
      ? ref.watch(adminNewsListProvider)
      : const AsyncValue.data(<News>[]);

  final eventNews = (news.value ?? []).where(isEventNews).toList();
  bool isRejectedInFeed(EventCompleteTicketUrl event) {
    final ticketEventId = event.ticketEventId;
    // Nothing tells which event a news is about when they share a ticketing
    if (ticketEventId != null &&
        events.value!.where((e) => e.ticketEventId == ticketEventId).length >
            1) {
      return false;
    }
    final newsOfEvent = eventNews.where(
      (n) => n.moduleObjectId == (ticketEventId ?? event.id),
    );
    return newsOfEvent.isNotEmpty &&
        newsOfEvent.every((n) => n.status == NewsStatus.rejected);
  }

  final requests = [
    ...?events.value?.map(
      (event) => FeedRequest.fromEvent(
        event,
        isRejectedInFeed: isRejectedInFeed(event),
      ),
    ),
    ...?news.value
        ?.where((n) => !canManageEvents || !isEventNews(n))
        .map((n) => FeedRequest(news: n)),
  ];

  return (
    requests: sortUpcomingFirst(requests, (request) => request.news),
    isLoading: events.isLoading || news.isLoading,
    error: events.error ?? news.error,
  );
});
