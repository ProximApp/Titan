import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/advert/router.dart';
import 'package:intl/intl.dart';
import 'package:titan/feed/providers/event_ticket_url_provider.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/navigation/providers/navbar_module_list.dart';
import 'package:titan/tickets/providers/tickets_on_back_provider.dart';
import 'package:titan/tickets/router.dart';
import 'package:titan/tickets/tools/open_booking.dart';
import 'package:titan/tools/functions.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';
import 'package:titan/vote/router.dart';
import 'package:url_launcher/url_launcher.dart';

String _capitalize(String text) {
  if (text.isEmpty) return text;
  return text[0].toUpperCase() + text.substring(1);
}

bool isNewsTerminated(News news) {
  final now = DateTime.now();
  if (news.end != null && news.end!.isBefore(now)) {
    return true;
  }
  return false;
}

bool isNewsOngoing(News news, {DateTime? now}) {
  final date = now ?? DateTime.now();
  if (news.start.isBefore(date) &&
      (news.end == null || news.end!.isAfter(date))) {
    return true;
  }
  return false;
}

/// How a sentence names a day: the names of the select cases of the texts.
String _dayKind(DateTime date, DateTime now) {
  // In UTC, since a day lasts 23 or 25 hours when the clocks change.
  final difference = DateTime.utc(
    date.year,
    date.month,
    date.day,
  ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;

  return switch (difference) {
    0 => 'today',
    -1 => 'yesterday',
    1 => 'tomorrow',
    > 1 && < 7 => 'weekday',
    < 0 && > -7 => 'lastWeekday',
    _ => 'date',
  };
}

/// The weekday of a close date, or its day and month, with the year if it is
/// not the current one.
String _dayName(DateTime date, DateTime now, String locale) =>
    switch (_dayKind(date, now)) {
      'weekday' || 'lastWeekday' => DateFormat.EEEE(locale).format(date),
      _ when date.year == now.year => DateFormat.MMMd(locale).format(date),
      _ => DateFormat.yMMMMd(locale).format(date),
    };

String formatUserFriendlyDate(
  DateTime date, {
  required BuildContext context,
  DateTime? now,
}) {
  final locale = Localizations.localeOf(context).toString();
  final today = now ?? DateTime.now();

  return _capitalize(
    AppLocalizations.of(context)!.newsDateAt(
      _dayKind(date, today),
      _dayName(date, today, locale),
      DateFormat.Hm(locale).format(date),
    ),
  );
}

/// All day events end at 23:59. The older ones end when they start.
bool _isAllDay(DateTime start, DateTime end) =>
    DateUtils.isSameDay(start, end) &&
    start.hour == 0 &&
    start.minute == 0 &&
    (end.isAtSameMomentAs(start) || (end.hour == 23 && end.minute == 59));

String getNewsSubtitle(
  News news, {
  required BuildContext context,
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final start = news.start.toLocal();
  final end = news.end?.toLocal();
  if (end == null) {
    return formatUserFriendlyDate(start, context: context, now: today);
  }

  final l10n = AppLocalizations.of(context)!;
  final locale = Localizations.localeOf(context).toString();
  final timeFormat = DateFormat.Hm(locale);
  final startKind = _dayKind(start, today);
  final startDay = _dayName(start, today, locale);
  final endKind = _dayKind(end, today);
  final endDay = _dayName(end, today, locale);
  final endTime = timeFormat.format(end);

  if (_isAllDay(start, end)) {
    return _capitalize(l10n.newsDateAllDay(startKind, startDay));
  }
  if (isNewsOngoing(news, now: today)) {
    return l10n.newsDateUntil(endKind, endDay, endTime);
  }
  final startTime = timeFormat.format(start);
  if (DateUtils.isSameDay(start, end)) {
    return _capitalize(
      l10n.newsDateSameDay(startKind, startDay, startTime, endTime),
    );
  }
  return l10n.newsDateRange(
    startKind,
    startDay,
    startTime,
    endKind,
    endDay,
    endTime,
  );
}

String getActionTitle(News news, BuildContext context) {
  final module = news.module;

  if (module == "campagne") {
    return AppLocalizations.of(context)!.eventActionCampaign;
  } else if (module == "event") {
    return AppLocalizations.of(context)!.eventActionEvent;
  } else if (module == "tickets") {
    return "Ticket";
  }
  return '';
}

String getWaitingTitle(
  News news,
  BuildContext context, {
  required String timeToGo,
}) {
  final module = news.module;
  final localizeWithContext = AppLocalizations.of(context)!;

  if (module == "campagne") {
    return localizeWithContext.feedVoteIn(timeToGo);
  } else if (module == "event") {
    return localizeWithContext.feedShotgunIn(timeToGo);
  } else if (module == "tickets") {
    return localizeWithContext.feedTicketsIn(timeToGo);
  }
  return '';
}

String getActionSubtitle(News news, BuildContext context) {
  final module = news.module;

  if (module == "campagne") {
    return AppLocalizations.of(context)!.eventActionCampaignSubtitle;
  } else if (module == "event") {
    return AppLocalizations.of(context)!.eventActionEventSubtitle;
  } else if (module == "tickets") {
    return AppLocalizations.of(context)!.eventActionTicketsSubtitle;
  }
  return '';
}

String getActionEnableButtonText(News news, BuildContext context) {
  final module = news.module;

  if (module == "campagne") {
    return AppLocalizations.of(context)!.eventActionCampaignButton;
  } else if (module == "event") {
    return AppLocalizations.of(context)!.eventActionEventButton;
  } else if (module == "tickets") {
    return AppLocalizations.of(context)!.eventActionTicketsButton;
  }
  return '';
}

String getActionValidatedButtonText(News news, BuildContext context) {
  final module = news.module;
  final localizeWithContext = AppLocalizations.of(context)!;

  if (module == "campagne") {
    return localizeWithContext.eventActionCampaignValidated;
  } else if (module == "event") {
    return localizeWithContext.eventActionEventValidated;
  }
  return '';
}

void getActionButtonAction(
  News news,
  BuildContext context,
  WidgetRef ref,
) async {
  final module = news.module;
  final localizeWithContext = AppLocalizations.of(context)!;
  final pathForwardingNotifier = ref.watch(pathForwardingProvider.notifier);
  final navbarListModuleNotifier = ref.watch(navbarListModuleProvider.notifier);

  if (module == "campagne") {
    QR.to(VoteRouter.root);
  } else if (module == "event") {
    final ticketUrlNotifier = ref.watch(ticketUrlProvider.notifier);
    final ticketUrl = await ticketUrlNotifier.getTicketUrl(news.moduleObjectId);
    ticketUrl.when(
      data: (ticketUrl) async {
        if (await canLaunchUrl(Uri.parse(ticketUrl.ticketUrl))) {
          await launchUrl(
            Uri.parse(ticketUrl.ticketUrl),
            mode: LaunchMode.externalApplication,
          );
        } else {
          if (!context.mounted) return;
          displayToast(
            context,
            TypeMsg.error,
            localizeWithContext.feedCantOpenLink,
          );
        }
      },
      error: (e, stackTrace) {
        displayToast(context, TypeMsg.error, e.toString());
      },
      loading: () {},
    );
  } else if (module == "advert") {
    // TODO : set id
    QR.to(AdvertRouter.root);
  } else if (module == "tickets") {
    ref.read(ticketsOnBackProvider.notifier).setOnBack(() {
      pathForwardingNotifier.forward(FeedRouter.root);
      QR.to(FeedRouter.root);
    });
    navbarListModuleNotifier.pushModule(TicketsRouter.module);
    openTicketBooking(pathForwardingNotifier, news.moduleObjectId);
  }
  return;
}

/// Events are published in the feed with the module that opens when tapping on
/// them, which is the ticketing for the events linked to one.
bool isEventNews(News news) =>
    news.module == "event" || news.module == "tickets";

/// The next items come first, then the past ones, starting from the latest.
List<T> sortUpcomingFirst<T>(List<T> items, News Function(T) newsOf) {
  final now = DateTime.now();
  bool isPast(News news) => (news.end ?? news.start).isBefore(now);
  return [...items]..sort((a, b) {
    final (newsA, newsB) = (newsOf(a), newsOf(b));
    if (isPast(newsA) != isPast(newsB)) return isPast(newsA) ? 1 : -1;
    return isPast(newsA)
        ? newsB.start.compareTo(newsA.start)
        : newsA.start.compareTo(newsB.start);
  });
}
