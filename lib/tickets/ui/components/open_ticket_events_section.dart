import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/tickets/adapters/ticket_event.dart';
import 'package:titan/tickets/providers/open_ticket_event_list_provider.dart';
import 'package:titan/tickets/tools/open_booking.dart';
import 'package:titan/tickets/ui/components/section_title.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:titan/tools/ui/heroicons.dart';
import 'package:titan/tools/ui/styleguide/list_item_template.dart';

/// The ticket events open for booking, each leading to its booking page.
class OpenTicketEventsSection extends ConsumerWidget {
  const OpenTicketEventsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final locale = Localizations.localeOf(context).toString();
    final dateFormat = DateFormat.yMMMEd(locale).add_Hm();

    Widget message(String text) => Text(
      text,
      style: const TextStyle(color: ColorConstants.tertiary, fontSize: 14),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(
          icon: HeroIcons.calendarDays,
          title: l10n.ticketsOpenTicketings,
        ),
        const SizedBox(height: 12),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: AsyncChild<List<EventSimple>>(
            value: ref.watch(openTicketEventListProvider),
            errorBuilder: (_, _) => message(l10n.ticketsOpenTicketingsError),
            builder: (context, events) {
              final openEvents = events
                  .where((event) => event.status == TicketEventStatus.open)
                  .toList();
              if (openEvents.isEmpty) {
                return message(l10n.ticketsNoOpenTicketing);
              }
              return Column(
                children: [
                  for (final event in openEvents)
                    ListItemTemplate(
                      title: event.name,
                      subtitle: event.closeDatetime == null
                          ? null
                          : l10n.ticketsClosesOn(
                              dateFormat.format(event.closeDatetime!),
                            ),
                      onTap: () => openTicketBooking(
                        ref.read(pathForwardingProvider.notifier),
                        event.id,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}
