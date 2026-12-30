import 'dart:async';

import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/event/providers/confirmed_event_list_provider.dart';
import 'package:titan/feed/ui/pages/event_handling_page/admin_event_card.dart';
import 'package:titan/generated/openapi.enums.swagger.dart' as enums;
import 'package:titan/generated/openapi.models.swagger.dart';

import '../../shared/app_scaffold.dart';

/// `/feed/event_handling` gathers the events of the calendar, which have no
/// news until they are approved, and the news of the feed. Each list comes with
/// its own permission.
void main() {
  late IntegrationScaffold scaffold;

  setUpAll(() => registerFallbackValue(enums.Decision.approved));

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
    when(
      () => scaffold.repository.feedNewsGet(
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
        order: any(named: 'order'),
        startAfter: any(named: 'startAfter'),
        startBefore: any(named: 'startBefore'),
      ),
    ).thenAnswer((_) async => chopperListResponse(<News>[]));
    when(
      () => scaffold.repository.calendarEventsEventIdReplyDecisionPatch(
        eventId: any(named: 'eventId'),
        decision: any(named: 'decision'),
      ),
    ).thenAnswer((_) async => chopperResponseVoid());
    when(
      () => scaffold.repository.feedAdminNewsNewsIdApprovePost(
        newsId: any(named: 'newsId'),
      ),
    ).thenAnswer((_) async => chopperResponseVoid());
  });

  final nextYear = DateTime.now().year + 1;

  EventCompleteTicketUrl event(
    String id,
    String name,
    enums.Decision decision,
  ) => EventCompleteTicketUrl.empty().copyWith(
    id: id,
    name: name,
    start: DateTime(nextYear, 3, 10, 20),
    end: DateTime(nextYear, 3, 10, 23),
    association: Association.empty().copyWith(name: 'BDE'),
    decision: decision,
  );

  News news(
    String id,
    String title,
    enums.NewsStatus status, {
    String module = 'advert',
  }) => News.empty().copyWith(
    id: id,
    title: title,
    entity: 'BDE',
    module: module,
    start: DateTime(nextYear, 2, 10, 20),
    status: status,
  );

  void stubEvents(List<EventCompleteTicketUrl> events) =>
      when(() => scaffold.repository.calendarEventsGet())
          .thenAnswer((_) async => chopperListResponse(events));

  void stubNews(List<News> news) =>
      when(() => scaffold.repository.feedAdminNewsGet())
          .thenAnswer((_) async => chopperListResponse(news));

  Future<ProviderContainer> open(
    WidgetTester tester,
    List<String> permissions,
  ) async {
    final container = scaffold.makeContainer(
      user: CoreUser.empty().copyWith(
        groups: [CoreGroupSimple.empty().copyWith(id: 'g-1')],
      ),
      seedAsyncUser: true,
      permissions: [
        for (final permission in permissions)
          CorePermission(
            permissionName: permission,
            groups: ['g-1'],
            accountTypes: [],
          ),
      ],
    );
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: '/feed/event_handling',
      pumpAndSettle: false,
    );
    await settle(tester, frames: 12);
    return container;
  }

  testWidgets('manage_events alone answers the events from the calendar', (
    tester,
  ) async {
    stubEvents([
      event('e-1', 'Gala', enums.Decision.pending),
      event('e-2', 'Tournoi', enums.Decision.approved),
      event('e-3', 'Karaoké', enums.Decision.declined),
    ]);

    await open(tester, ['manage_events']);
    expect(find.byType(AdminEventCard), findsOneWidget);
    expect(find.text('Gala'), findsOneWidget);

    // The list is read again once the event is answered
    stubEvents([
      event('e-1', 'Gala', enums.Decision.approved),
      event('e-2', 'Tournoi', enums.Decision.approved),
      event('e-3', 'Karaoké', enums.Decision.declined),
    ]);

    await tester.tap(find.text('Approve'));
    await settle(tester, frames: 10);
    verify(
      () => scaffold.repository.calendarEventsEventIdReplyDecisionPatch(
        eventId: 'e-1',
        decision: enums.Decision.approved,
      ),
    ).called(1);
    expect(find.text('Gala'), findsNothing);

    await tester.tap(find.text('Approved'));
    await settle(tester, frames: 6);
    expect(find.text('Gala'), findsOneWidget);
    expect(find.text('Tournoi'), findsOneWidget);

    await tester.tap(find.text('Rejected'));
    await settle(tester, frames: 6);
    expect(find.text('Karaoké'), findsOneWidget);
    expect(find.text('Approve'), findsOneWidget);
    expect(find.text('Reject'), findsNothing);

    verifyNever(() => scaffold.repository.feedAdminNewsGet());
    await scaffold.unmountApp(tester);
  });

  testWidgets('an event is rejected through the calendar', (tester) async {
    stubEvents([event('e-1', 'Gala', enums.Decision.pending)]);

    await open(tester, ['manage_events']);
    await tester.tap(find.text('Reject'));
    await settle(tester, frames: 10);
    verify(
      () => scaffold.repository.calendarEventsEventIdReplyDecisionPatch(
        eventId: 'e-1',
        decision: enums.Decision.declined,
      ),
    ).called(1);
    await scaffold.unmountApp(tester);
  });

  testWidgets('manage_feed alone shows every news, without the calendar', (
    tester,
  ) async {
    stubNews([
      news('n-1', 'Vente de pulls', enums.NewsStatus.waitingApproval),
      news('n-2', 'Tournoi', enums.NewsStatus.published, module: 'event'),
    ]);

    await open(tester, ['manage_feed']);
    await tester.tap(find.text('All'));
    await settle(tester, frames: 6);
    expect(find.text('Vente de pulls'), findsOneWidget);
    expect(find.text('Tournoi'), findsOneWidget);

    verifyNever(() => scaffold.repository.calendarEventsGet());
    await scaffold.unmountApp(tester);
  });

  testWidgets('with both permissions, an event only shows once', (
    tester,
  ) async {
    stubEvents([
      event('e-1', 'Gala', enums.Decision.approved),
      event('e-2', 'Tournoi', enums.Decision.approved),
    ]);
    stubNews([
      news('n-1', 'Vente de pulls', enums.NewsStatus.waitingApproval),
      news('n-2', 'Gala', enums.NewsStatus.published, module: 'event'),
      news('n-3', 'Tournoi', enums.NewsStatus.published, module: 'tickets'),
    ]);

    await open(tester, ['manage_events', 'manage_feed']);
    await tester.tap(find.text('All'));
    await settle(tester, frames: 6);
    expect(find.byType(AdminEventCard), findsNWidgets(3));

    // The advert is still answered through the feed
    await tester.tap(find.text('Approve'));
    await settle(tester, frames: 10);
    verify(
      () => scaffold.repository.feedAdminNewsNewsIdApprovePost(newsId: 'n-1'),
    ).called(1);
    await scaffold.unmountApp(tester);
  });

  testWidgets('an approved event rejected in the feed can be approved again', (
    tester,
  ) async {
    stubEvents([event('e-1', 'Gala', enums.Decision.approved)]);
    stubNews([
      news(
        'n-1',
        'Gala',
        enums.NewsStatus.rejected,
        module: 'event',
      ).copyWith(moduleObjectId: 'e-1'),
    ]);

    await open(tester, ['manage_events', 'manage_feed']);
    await tester.tap(find.text('Approved'));
    await settle(tester, frames: 6);
    expect(find.text('Gala'), findsNothing);
    await tester.tap(find.text('Rejected'));
    await settle(tester, frames: 6);
    expect(find.text('Gala'), findsOneWidget);

    // Hyperion publishes a new news
    stubNews([
      news(
        'n-2',
        'Gala',
        enums.NewsStatus.published,
        module: 'event',
      ).copyWith(moduleObjectId: 'e-1'),
    ]);
    await tester.tap(find.text('Approve'));
    await settle(tester, frames: 10);
    verify(
      () => scaffold.repository.calendarEventsEventIdReplyDecisionPatch(
        eventId: 'e-1',
        decision: enums.Decision.approved,
      ),
    ).called(1);
    expect(find.text('Gala'), findsNothing);
    await tester.tap(find.text('Approved'));
    await settle(tester, frames: 6);
    expect(find.text('Gala'), findsOneWidget);
    await scaffold.unmountApp(tester);
  });

  testWidgets('a list that fails to load does not hide the other one', (
    tester,
  ) async {
    stubNews([news('n-1', 'Vente de pulls', enums.NewsStatus.waitingApproval)]);
    when(() => scaffold.repository.calendarEventsGet()).thenAnswer(
      (_) async => chopper.Response(http.Response('', 500), null, error: 'KO'),
    );

    await open(tester, ['manage_events', 'manage_feed']);
    expect(find.text('Vente de pulls'), findsOneWidget);
    expect(find.text('Some requests could not be loaded'), findsOneWidget);
    await scaffold.unmountApp(tester);
  });

  chopper.Response<T> refused<T>(int status) =>
      chopper.Response<T>(http.Response('', status), null, error: 'KO');

  testWidgets('a refused answer is told and the requests are read again', (
    tester,
  ) async {
    stubEvents([event('e-1', 'Gala', enums.Decision.pending)]);
    await open(tester, ['manage_events']);

    when(
      () => scaffold.repository.calendarEventsEventIdReplyDecisionPatch(
        eventId: any(named: 'eventId'),
        decision: any(named: 'decision'),
      ),
    ).thenAnswer((_) async => refused(403));
    stubEvents([event('e-2', 'Tournoi', enums.Decision.pending)]);
    await tester.tap(find.text('Approve'));
    await settle(tester, frames: 10);

    expect(find.text('Error while updating'), findsOneWidget);
    expect(find.text('Gala'), findsNothing);
    expect(find.text('Tournoi'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await scaffold.unmountApp(tester);
  });

  testWidgets('a refused answer is told without waiting for the requests', (
    tester,
  ) async {
    stubEvents([event('e-1', 'Gala', enums.Decision.pending)]);
    await open(tester, ['manage_events']);

    when(
      () => scaffold.repository.calendarEventsEventIdReplyDecisionPatch(
        eventId: any(named: 'eventId'),
        decision: any(named: 'decision'),
      ),
    ).thenAnswer((_) async => refused(403));
    final events = Completer<chopper.Response<List<EventCompleteTicketUrl>>>();
    when(() => scaffold.repository.calendarEventsGet())
        .thenAnswer((_) => events.future);
    await tester.tap(find.text('Approve'));
    await settle(tester, frames: 10);
    expect(find.text('Error while updating'), findsOneWidget);

    events.complete(chopperListResponse([]));
    await tester.pump(const Duration(seconds: 6));
    await scaffold.unmountApp(tester);
  });

  testWidgets('offline, the request stays on the page to be answered later', (
    tester,
  ) async {
    stubNews([news('n-1', 'Pulls', enums.NewsStatus.waitingApproval)]);
    await open(tester, ['manage_feed']);

    when(
      () => scaffold.repository.feedAdminNewsNewsIdApprovePost(
        newsId: any(named: 'newsId'),
      ),
    ).thenThrow(Exception('offline'));
    when(() => scaffold.repository.feedAdminNewsGet())
        .thenThrow(Exception('offline'));
    await tester.tap(find.text('Approve'));
    await settle(tester, frames: 10);

    expect(find.text('Error while updating'), findsOneWidget);
    expect(find.text('Pulls'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await scaffold.unmountApp(tester);
  });

  testWidgets('an answer updates the calendar, only when it was opened', (
    tester,
  ) async {
    var calls = 0;
    when(() => scaffold.repository.calendarEventsConfirmedGet())
        .thenAnswer((_) async {
          calls++;
          return chopperListResponse(<EventCompleteTicketUrl>[]);
        });
    stubEvents([event('e-1', 'Gala', enums.Decision.pending)]);
    final container = await open(tester, ['manage_events']);
    await tester.tap(find.text('Approve'));
    await settle(tester, frames: 10);
    expect(calls, 0);

    container.read(confirmedEventListProvider);
    await settle(tester, frames: 4);
    expect(calls, 1);
    await tester.tap(find.text('Reject'));
    await settle(tester, frames: 10);
    expect(calls, 2);
    await scaffold.unmountApp(tester);
  });

  testWidgets('leaving the page while answering does not break', (
    tester,
  ) async {
    stubEvents([event('e-1', 'Gala', enums.Decision.pending)]);
    await open(tester, ['manage_events']);

    final answer = Completer<chopper.Response<dynamic>>();
    when(
      () => scaffold.repository.calendarEventsEventIdReplyDecisionPatch(
        eventId: any(named: 'eventId'),
        decision: any(named: 'decision'),
      ),
    ).thenAnswer((_) => answer.future);
    await tester.tap(find.text('Approve'));
    await settle(tester, frames: 4);
    QR.to('/feed');
    await settle(tester, frames: 10);
    expect(find.text('Gala'), findsNothing);

    answer.complete(refused(500));
    await settle(tester, frames: 10);
    expect(tester.takeException(), isNull);
    expect(find.text('Error while updating'), findsNothing);
    await scaffold.unmountApp(tester);
  });

  testWidgets('opening the page again shows the new requests', (tester) async {
    var calls = 0;
    var names = ['Gala'];
    when(() => scaffold.repository.calendarEventsGet()).thenAnswer((_) async {
      calls++;
      return chopperListResponse([
        for (final name in names) event(name, name, enums.Decision.pending),
      ]);
    });
    await open(tester, ['manage_events']);
    expect(calls, 1);

    QR.to('/feed');
    await settle(tester, frames: 12);
    expect(find.byType(AdminEventCard), findsNothing);

    names = ['Gala', 'Tournoi'];
    QR.to('/feed/event_handling');
    await settle(tester, frames: 12);
    expect(find.text('Gala'), findsOneWidget);
    expect(find.text('Tournoi'), findsOneWidget);
    expect(calls, 2);
    await scaffold.unmountApp(tester);
  });
}
