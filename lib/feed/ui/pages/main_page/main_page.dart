import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/admin/providers/my_association_list_provider.dart';
import 'package:titan/feed/providers/association_event_list_provider.dart';
import 'package:titan/feed/providers/event_provider.dart';
import 'package:titan/feed/providers/feed_requests_provider.dart';
import 'package:titan/feed/providers/is_user_a_member_of_an_association.dart';
import 'package:titan/feed/providers/news_list_provider.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/feed/ui/feed.dart';
import 'package:titan/feed/ui/pages/main_page/feed_timeline.dart';
import 'package:titan/feed/ui/pages/main_page/filter_news.dart';
import 'package:titan/feed/ui/pages/main_page/pagination_scroll_hook.dart';
import 'package:titan/feed/ui/pages/main_page/scroll_with_refresh_button.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:titan/tools/ui/styleguide/bottom_modal_template.dart';
import 'package:titan/tools/ui/styleguide/button.dart';
import 'package:titan/tools/ui/styleguide/icon_button.dart';
import 'package:titan/tools/ui/heroicons.dart';

class FeedMainPage extends HookConsumerWidget {
  const FeedMainPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final news = ref.watch(newsListProvider);
    final pagination = ref.watch(newsPaginationProvider);
    final newsListNotifier = ref.watch(newsListProvider.notifier);
    final eventNotifier = ref.watch(eventProvider.notifier);
    final isUserAMemberOfAnAssociation = ref.watch(
      isUserAMemberOfAnAssociationProvider,
    );
    final canHandleRequests = ref.watch(canHandleFeedRequestsProvider);
    final scrollController = useFeedPagination(ref);
    final associationEventsListNotifier = ref.watch(
      associationEventsListProvider.notifier,
    );
    final myAssociations = ref.watch(myAssociationListProvider);

    final localizeWithContext = AppLocalizations.of(context)!;

    Future<void> onRefresh() async {
      await newsListNotifier.loadNewsList();
    }

    return FeedTemplate(
      child: Stack(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 5),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        localizeWithContext.feedNews,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: ColorConstants.title,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: HeroIcon(
                        HeroIcons.adjustmentsHorizontal,
                        color: ColorConstants.tertiary,
                        size: 20,
                      ),
                      onPressed: () async {
                        final syncNews = newsListNotifier.allNews.maybeWhen(
                          orElse: () => <News>[],
                          data: (loaded) => loaded,
                        );
                        final entities = syncNews
                            .map((e) => e.entity)
                            .toSet()
                            .toList();
                        final modules = syncNews
                            .map((e) => e.module)
                            .toSet()
                            .toList();
                        await showCustomBottomModal(
                          modal: FilterNewsModal(
                            entities: entities,
                            modules: modules,
                          ),
                          context: context,
                          ref: ref,
                        );
                      },
                      splashRadius: 20,
                    ),
                    if (isUserAMemberOfAnAssociation || canHandleRequests)
                      CustomIconButton(
                        icon: HeroIcon(
                          !canHandleRequests && isUserAMemberOfAnAssociation
                              ? HeroIcons.pencil
                              : HeroIcons.userGroup,
                          color: ColorConstants.background,
                        ),
                        onPressed: () {
                          if (canHandleRequests &&
                              !isUserAMemberOfAnAssociation) {
                            QR.to(FeedRouter.root + FeedRouter.eventHandling);
                          } else {
                            showCustomBottomModal(
                              modal: BottomModalTemplate(
                                title: localizeWithContext.feedAdmin,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Button(
                                      text:
                                          localizeWithContext.feedCreateAnEvent,
                                      onPressed: () {
                                        Navigator.of(context).pop();
                                        eventNotifier.setEvent(
                                          EventCompleteTicketUrl.empty(),
                                        );
                                        QR.to(
                                          FeedRouter.root +
                                              FeedRouter.addEditEvent,
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 20),
                                    Button(
                                      text: localizeWithContext
                                          .feedManageAssociationEvents,
                                      onPressed: () {
                                        Navigator.of(context).pop();
                                        associationEventsListNotifier
                                            .loadAssociationEventList(
                                              myAssociations.first.id,
                                            );
                                        QR.to(
                                          FeedRouter.root +
                                              FeedRouter.associationEvents,
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 20),
                                    if (canHandleRequests)
                                      Button(
                                        text: localizeWithContext
                                            .feedManageRequests,
                                        onPressed: () {
                                          Navigator.of(context).pop();
                                          newsListNotifier.loadNewsList();
                                          QR.to(
                                            FeedRouter.root +
                                                FeedRouter.eventHandling,
                                          );
                                        },
                                      ),
                                  ],
                                ),
                              ),
                              context: context,
                              ref: ref,
                            );
                          }
                        },
                      ),
                  ],
                ),

                const SizedBox(height: 10),

                Expanded(
                  child: SingleChildScrollView(
                    controller: scrollController,
                    physics: const BouncingScrollPhysics(),
                    child: AsyncChild(
                      value: news,
                      builder: (context, news) => news.isEmpty
                          ? Center(
                              child: Text(
                                localizeWithContext.feedNoNewsAvailable,
                                style: TextStyle(
                                  fontSize: 16,
                                  color: ColorConstants.tertiary,
                                ),
                              ),
                            )
                          : FeedTimeline(
                              items: news,
                              onItemTap: (item) {},
                              isLoadingNextPage: pagination.isLoadingNext,
                              nextPageFailed: pagination.nextFailed,
                              onLoadNextPage: () =>
                                  newsListNotifier.loadNextPage(),
                              isLoadingPreviousPage:
                                  pagination.isLoadingPrevious,
                              previousPageFailed: pagination.previousFailed,
                              onLoadPreviousPage: () =>
                                  newsListNotifier.loadPreviousPage(),
                            ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          ScrollWithRefreshButton(
            controller: scrollController,
            onRefresh: onRefresh,
          ),
        ],
      ),
    );
  }
}
