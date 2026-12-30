import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/event/providers/confirmed_event_list_provider.dart';
import 'package:titan/event/providers/event_list_provider.dart';
import 'package:titan/feed/providers/admin_news_list_provider.dart';
import 'package:titan/feed/providers/feed_requests_provider.dart';
import 'package:titan/feed/providers/is_feed_admin_provider.dart';
import 'package:titan/feed/providers/news_list_provider.dart';
import 'package:titan/feed/tools/news_filter_type.dart';
import 'package:titan/feed/ui/feed.dart';
import 'package:titan/feed/ui/pages/event_handling_page/admin_event_card.dart';
import 'package:titan/generated/openapi.enums.swagger.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/navigation/ui/scroll_to_hide_navbar.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/tools/functions.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:titan/tools/ui/layouts/refresher.dart';
import 'package:titan/tools/ui/styleguide/horizontal_multi_select.dart';

class EventHandlingPage extends HookConsumerWidget {
  const EventHandlingPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final feedRequests = ref.watch(feedRequestsProvider);
    final error = feedRequests.error;
    final selectedFilter = useState(NewsFilterType.pending);

    final localizeWithContext = AppLocalizations.of(context)!;

    Future<void> loadRequests() => Future.wait([
      if (ref.read(canManageEventsProvider))
        ref.read(eventListProvider.notifier).loadEventList(),
      if (ref.read(isFeedAdminProvider))
        ref.read(adminNewsListProvider.notifier).loadNewsList(),
    ]);

    // The lists stay in memory once loaded: without this, opening the page
    // again would not show the requests received in between
    useEffect(() {
      final reloads = [
        if (ref.read(canManageEventsProvider) &&
            !ref.read(eventListProvider).isLoading)
          ref.read(eventListProvider.notifier).loadEventList,
        if (ref.read(isFeedAdminProvider) &&
            !ref.read(adminNewsListProvider).isLoading)
          ref.read(adminNewsListProvider.notifier).loadNewsList,
      ];
      for (final reload in reloads) {
        // A provider can't be changed while building
        Future.microtask(() => reload(keepPrevious: true));
      }
      return null;
    }, const []);

    void showErrorUnless(bool answered) {
      if (answered || !context.mounted) return;
      displayToast(
        context,
        TypeMsg.error,
        localizeWithContext.adminUpdatingError,
      );
    }

    Future<void> answer(FeedRequest request, {required bool approve}) async {
      // The page may be closed before the answer is saved
      final newsListNotifier = ref.read(newsListProvider.notifier);
      // The calendar stays in memory once it was opened
      final calendarNotifier = ref.exists(confirmedEventListProvider)
          ? ref.read(confirmedEventListProvider.notifier)
          : null;
      final event = request.event;
      if (event != null) {
        final eventListNotifier = ref.read(eventListProvider.notifier);
        final adminNewsNotifier = ref.read(isFeedAdminProvider)
            ? ref.read(adminNewsListProvider.notifier)
            : null;
        final answered = await eventListNotifier.toggleConfirmed(
          event.copyWith(
            decision: approve ? Decision.approved : Decision.declined,
          ),
        );
        showErrorUnless(answered);
        // Someone else may have answered or edited the event
        await Future.wait([
          eventListNotifier.loadEventList(keepPrevious: true),
          if (adminNewsNotifier != null)
            adminNewsNotifier.loadNewsList(keepPrevious: true),
          if (answered && calendarNotifier != null)
            calendarNotifier.loadConfirmedEvent(),
        ]);
      } else {
        final adminNewsNotifier = ref.read(adminNewsListProvider.notifier);
        final answered = approve
            ? await adminNewsNotifier.approveNews(
                request.news.copyWith(status: NewsStatus.published),
              )
            : await adminNewsNotifier.rejectNews(
                request.news.copyWith(status: NewsStatus.rejected),
              );
        showErrorUnless(answered);
        await adminNewsNotifier.loadNewsList(keepPrevious: true);
      }
      await newsListNotifier.loadNewsList();
    }

    return FeedTemplate(
      child: Refresher(
        onRefresh: loadRequests,
        controller: ScrollController(),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 16),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: Text(
                localizeWithContext.feedEventManagement,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: ColorConstants.title,
                ),
              ),
            ),

            const SizedBox(height: 16),

            SizedBox(
              height: 40,
              child: HorizontalMultiSelect<NewsFilterType>(
                items: NewsFilterType.values,
                selectedItem: selectedFilter.value,
                itemBuilder: (context, item, _, selected) {
                  final filterName = _getFilterName(context, item);
                  return Text(
                    filterName,
                    style: TextStyle(
                      color: selected
                          ? ColorConstants.background
                          : ColorConstants.tertiary,
                      fontWeight: selected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  );
                },
                onItemSelected: (item) {
                  selectedFilter.value = item;
                },
              ),
            ),

            const SizedBox(height: 16),

            if (error != null && feedRequests.requests.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0),
                child: Text(
                  localizeWithContext.feedSomeRequestsNotLoaded,
                  style: const TextStyle(color: ColorConstants.main),
                ),
              ),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20.0),
              child: AsyncChild(
                value: feedRequests.isLoading
                    ? const AsyncValue<List<FeedRequest>>.loading()
                    : error != null && feedRequests.requests.isEmpty
                    ? AsyncValue.error(error, StackTrace.empty)
                    : AsyncValue.data(feedRequests.requests),
                builder: (context, requests) {
                  final filteredRequests = _getFilteredRequests(
                    requests,
                    selectedFilter.value,
                  );

                  if (filteredRequests.isEmpty) {
                    return Center(
                      child: Text(
                        _getEmptyMessage(context, selectedFilter.value),
                        style: const TextStyle(color: ColorConstants.tertiary),
                      ),
                    );
                  }
                  return ScrollToHideNavbar(
                    controller: ScrollController(),
                    child: SingleChildScrollView(
                      child: Column(
                        children: filteredRequests
                            .map(
                              (request) => AdminEventCard(
                                key: ValueKey(request.news.id),
                                news: request.news,
                                onApprove: () => answer(request, approve: true),
                                onReject: () => answer(request, approve: false),
                              ),
                            )
                            .toList(),
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getFilterName(BuildContext context, NewsFilterType filter) {
    final localizeWithContext = AppLocalizations.of(context)!;
    switch (filter) {
      case NewsFilterType.all:
        return localizeWithContext.feedFilterAll;
      case NewsFilterType.pending:
        return localizeWithContext.feedFilterPending;
      case NewsFilterType.approved:
        return localizeWithContext.feedFilterApproved;
      case NewsFilterType.rejected:
        return localizeWithContext.feedFilterRejected;
    }
  }

  List<FeedRequest> _getFilteredRequests(
    List<FeedRequest> requests,
    NewsFilterType filter,
  ) {
    final status = switch (filter) {
      NewsFilterType.all => null,
      NewsFilterType.pending => NewsStatus.waitingApproval,
      NewsFilterType.approved => NewsStatus.published,
      NewsFilterType.rejected => NewsStatus.rejected,
    };
    return requests
        .where((request) => status == null || request.news.status == status)
        .toList();
  }

  String _getEmptyMessage(BuildContext context, NewsFilterType filter) {
    final localizeWithContext = AppLocalizations.of(context)!;
    switch (filter) {
      case NewsFilterType.all:
        return localizeWithContext.feedEmptyAll;
      case NewsFilterType.pending:
        return localizeWithContext.feedEmptyPending;
      case NewsFilterType.approved:
        return localizeWithContext.feedEmptyApproved;
      case NewsFilterType.rejected:
        return localizeWithContext.feedEmptyRejected;
    }
  }
}
