import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/event/providers/event_list_provider.dart';
import 'package:titan/feed/providers/admin_news_list_provider.dart';
import 'package:titan/feed/providers/feed_requests_provider.dart';
import 'package:titan/generated/openapi.enums.swagger.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/super_admin/providers/permissions_list_provider.dart';
import 'package:titan/user/providers/user_provider.dart';

void main() {
  ProviderContainer containerWith({
    AsyncValue<List<CorePermission>> permissions = const AsyncValue.data([]),
    AsyncValue<List<EventCompleteTicketUrl>> events = const AsyncValue.data([]),
    AsyncValue<List<News>> news = const AsyncValue.data([]),
  }) {
    // The admin group is granted every permission
    final admin = CoreUser.empty().copyWith(
      groups: [
        CoreGroupSimple.empty().copyWith(
          id: '0a25cb76-4b63-4fd3-b939-da6d9feabf28',
        ),
      ],
    );
    final container = ProviderContainer(
      overrides: [
        asyncUserProvider.overrideWithBuild((_, _) => AsyncValue.data(admin)),
        permissionsProvider.overrideWithBuild((_, _) => permissions),
        eventListProvider.overrideWithBuild((_, _) => events),
        adminNewsListProvider.overrideWithBuild((_, _) => news),
      ],
    );
    addTearDown(container.dispose);
    return container;
  }

  EventCompleteTicketUrl event(String id, Duration fromNow) {
    final start = DateTime.now().add(fromNow);
    return EventCompleteTicketUrl.empty().copyWith(
      id: id,
      start: start,
      end: start.add(const Duration(hours: 2)),
    );
  }

  test('the next events come first, then the latest past ones', () {
    final container = containerWith(
      events: AsyncValue.data([
        event('long ago', const Duration(days: -30)),
        event('next month', const Duration(days: 30)),
        event('yesterday', const Duration(days: -1)),
        event('ongoing', const Duration(hours: -1)),
        event('tomorrow', const Duration(days: 1)),
      ]),
    );
    expect(
      container.read(feedRequestsProvider).requests.map((r) => r.news.id),
      ['ongoing', 'tomorrow', 'next month', 'yesterday', 'long ago'],
    );
  });

  News rejected(String module, String moduleObjectId) => News.empty().copyWith(
    id: 'n-$moduleObjectId',
    module: module,
    moduleObjectId: moduleObjectId,
    status: NewsStatus.rejected,
  );

  Map<String, NewsStatus> statuses(ProviderContainer container) => {
    for (final request in container.read(feedRequestsProvider).requests)
      request.news.id: request.news.status,
  };

  test('an event with a ticketing takes the status of its news', () {
    final container = containerWith(
      events: AsyncValue.data([
        event('e-1', Duration.zero).copyWith(ticketEventId: 't-1'),
        event('e-2', Duration.zero),
      ]),
      news: AsyncValue.data([rejected('tickets', 't-1')]),
    );
    expect(statuses(container), {
      'e-1': NewsStatus.rejected,
      'e-2': NewsStatus.published,
    });
  });

  test('two events with the same ticketing keep their own status', () {
    final container = containerWith(
      events: AsyncValue.data([
        event('e-1', Duration.zero).copyWith(ticketEventId: 't-1'),
        event('e-2', Duration.zero).copyWith(ticketEventId: 't-1'),
      ]),
      news: AsyncValue.data([rejected('tickets', 't-1')]),
    );
    expect(statuses(container).values, everyElement(NewsStatus.published));
  });

  test('stays loading while the permissions are loaded again', () {
    final container = containerWith(
      permissions: const AsyncValue.loading(),
      events: AsyncValue.data([event('e-1', Duration.zero)]),
    );
    expect(container.read(feedRequestsProvider).isLoading, isTrue);
  });

  test('stays loading until both lists have answered', () {
    final container = containerWith(news: const AsyncValue.loading());
    expect(container.read(feedRequestsProvider).isLoading, isTrue);
  });
}
