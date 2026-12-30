import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:titan/tools/ui/heroicons.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/tools/providers/rendered_path_provider.dart';
import 'package:titan/advert/ui/components/special_action_button.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/tickets/providers/can_manage_ticket_events_provider.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tickets/providers/open_ticket_event_list_provider.dart';
import 'package:titan/tickets/providers/user_tickets_provider.dart';
import 'package:titan/tickets/router.dart';
import 'package:titan/tickets/ui/components/open_ticket_events_section.dart';
import 'package:titan/tickets/ui/components/section_title.dart';
import 'package:titan/tickets/ui/components/user_ticket_card.dart';
import 'package:titan/tickets/ui/tickets_module.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:titan/tools/ui/layouts/refresher.dart';
import 'package:titan/tools/ui/styleguide/bottom_modal_template.dart';
import 'package:titan/tools/ui/styleguide/button.dart';
import 'package:titan/tools/functions.dart';

class TicketsMainPage extends HookConsumerWidget {
  const TicketsMainPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final userTicketsAsync = ref.watch(userTicketsProvider);
    final userTicketsNotifier = ref.watch(userTicketsProvider.notifier);
    final openTicketEventsNotifier = ref.watch(
      openTicketEventListProvider.notifier,
    );
    final canManageTicketEvents = ref.watch(canManageTicketEventsProvider);
    final scrollController = useScrollController();
    final pathForwarding = ref.watch(pathForwardingProvider);

    useEffect(() {
      final code = pathForwarding.queryParameters?['code'];
      final isSuccess = code == 'succeeded';
      final currentPath = ref.read(renderedPathProvider);
      final isOnTicketsPage = currentPath.startsWith(TicketsRouter.root);
      if (isSuccess && isOnTicketsPage) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          displayToast(context, TypeMsg.msg, l10n.ticketsBookSuccess);
          ref.read(pathForwardingProvider.notifier).removeQueryParam('code');
        });
      }
      userTicketsNotifier.loadUserTickets();
      openTicketEventsNotifier.loadOpenTicketEvents();
      return null;
    }, [pathForwarding.queryParameters?['code']]);

    return TicketTemplate(
      child: Column(
        children: [
          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 5),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.ticketsTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: ColorConstants.title,
                    ),
                  ),
                ),
                if (canManageTicketEvents) ...[
                  const SizedBox(width: 10),
                  SpecialActionButton(
                    icon: HeroIcon(HeroIcons.userGroup, color: Colors.white),
                    name: l10n.ticketsAdmin,
                    onTap: () {
                      showCustomBottomModal(
                        context: context,
                        ref: ref,
                        modal: BottomModalTemplate(
                          title: l10n.ticketsAdmin,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Button(
                                text: l10n.ticketsCreate,
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  QR.to(
                                    TicketsRouter.root + TicketsRouter.create,
                                  );
                                },
                              ),
                              const SizedBox(height: 20),
                              Button(
                                text: l10n.ticketsManageAssociation,
                                onPressed: () {
                                  Navigator.of(context).pop();
                                  QR.to(
                                    TicketsRouter.root + TicketsRouter.manage,
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ],
            ),
          ),
          // TicketEvent list with refresher
          Expanded(
            child: Refresher(
              controller: scrollController,
              onRefresh: () async {
                await Future.wait([
                  userTicketsNotifier.loadUserTickets(),
                  openTicketEventsNotifier.loadOpenTicketEvents(),
                ]);
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SectionTitle(
                    icon: HeroIcons.ticket,
                    title: l10n.ticketsMyTickets,
                  ),
                  const SizedBox(height: 12),
                  AsyncChild<List<AppCoreTicketsSchemasTicketsTicketComplete>>(
                    value: userTicketsAsync,
                    builder: (context, tickets) {
                      if (tickets.isEmpty) {
                        return _buildEmptyState(l10n);
                      }
                      final now = DateTime.now();
                      final sortedTickets = [...tickets]
                        ..sort((a, b) {
                          final aUpcoming = a.session.startDatetime.isAfter(
                            now,
                          );
                          final bUpcoming = b.session.startDatetime.isAfter(
                            now,
                          );
                          if (aUpcoming != bUpcoming) {
                            return aUpcoming ? -1 : 1;
                          }
                          return aUpcoming
                              ? a.session.startDatetime.compareTo(
                                  b.session.startDatetime,
                                )
                              : b.session.startDatetime.compareTo(
                                  a.session.startDatetime,
                                );
                        });
                      return Column(
                        children: [
                          const SizedBox(height: 8),
                          ...sortedTickets.map(
                            (ticket) => UserTicketCard(ticket: ticket),
                          ),
                          const SizedBox(height: 20),
                        ],
                      );
                    },
                  ),
                  const OpenTicketEventsSection(),
                  const SizedBox(height: 80),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(AppLocalizations l10n) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            HeroIcon(
              HeroIcons.inbox,
              size: 64,
              color: ColorConstants.onTertiary.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.ticketsNoTickets,
              style: TextStyle(
                color: ColorConstants.tertiary,
                fontSize: 16,
                fontWeight: FontWeight.w500,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              l10n.ticketsNoTicketsSubtitle,
              style: TextStyle(color: ColorConstants.onTertiary, fontSize: 14),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
