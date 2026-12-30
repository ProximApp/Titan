import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/event/providers/event_provider.dart';
import 'package:titan/event/ui/event.dart';
import 'package:titan/event/ui/components/event_ui.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';

class DetailDeepLinkPage extends HookConsumerWidget {
  const DetailDeepLinkPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final eventId = QR.params['eventId']?.toString() ?? '';
    final eventAsync = ref.watch(eventByIdProvider(eventId));
    return eventAsync.when(
      data: (event) => DetailPage(isAdmin: false, eventOverride: event),
      loading: () => const EventTemplate(
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (error, stackTrace) => EventTemplate(
        child: Center(
          child: Text(AppLocalizations.of(context)!.eventNoEvent),
        ),
      ),
    );
  }
}

class DetailPage extends HookConsumerWidget {
  final bool isAdmin;
  final EventCompleteTicketUrl? eventOverride;
  const DetailPage({super.key, required this.isAdmin, this.eventOverride});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final EventCompleteTicketUrl event =
        eventOverride ?? ref.watch(eventProvider);

    return EventTemplate(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(30.0),
              child: Column(
                children: [
                  const SizedBox(height: 80),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: Colors.grey.shade50,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withValues(alpha: 0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 60),
                        Container(
                          padding: const EdgeInsets.all(30.0),
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                event.association.name,
                                style: const TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                event.description ?? "",
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 20),
                              if (isAdmin)
                                Column(children: [const SizedBox(height: 20)]),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Center(child: EventUi(event: event, isDetailPage: true)),
            ),
          ],
        ),
      ),
    );
  }
}
