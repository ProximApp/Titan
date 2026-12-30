import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/event/providers/event_provider.dart';
import 'package:titan/event/router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/home/router.dart';
import 'package:titan/tools/middlewares/authenticated_middleware.dart';
import 'package:titan/tools/middlewares/deferred_middleware.dart';

import '../../shared/repository_test_support.dart';

final _eventRouterProvider = Provider<EventRouter>((ref) => EventRouter(ref));
final _homeRouterProvider = Provider<HomeRouter>((ref) => HomeRouter(ref));

void main() {
  test('event and home detail paths encode the event id', () {
    expect(EventRouter.detailPath('a b'), '/event/detail/a%20b');
    expect(HomeRouter.detailPath('a b'), '/home/detail/a%20b');
  });

  test('event and home detail routes are top-level and gated', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final eventRoute = container.read(_eventRouterProvider).detailRoute();
    final homeRoute = container.read(_homeRouterProvider).detailRoute();

    expect(eventRoute.name, 'event_detail');
    expect(eventRoute.path, '/event/detail/:eventId');
    expect(eventRoute.middleware!.first, isA<AuthenticatedMiddleware>());
    expect(eventRoute.middleware!.last, isA<DeferredLoadingMiddleware>());

    expect(homeRoute.name, 'home_detail');
    expect(homeRoute.path, '/home/detail/:eventId');
    expect(homeRoute.middleware!.first, isA<AuthenticatedMiddleware>());
    expect(homeRoute.middleware!.last, isA<DeferredLoadingMiddleware>());
  });

  test('event by-id provider finds an event from the list', () async {
    final repository = MockOpenapi();
    final event = EventCompleteTicketUrl.empty().copyWith(
      id: 'e-1',
      name: 'Soirée Kino',
      location: 'Amphi Darwin',
    );
    when(() => repository.calendarEventsGet())
        .thenAnswer((_) async => chopperListResponse([event]));
    final container = makeRepositoryContainer(repository: repository);
    addTearDown(container.dispose);

    final result = await container.read(eventByIdProvider('e-1').future);

    expect(result.id, 'e-1');
    expect(result.name, 'Soirée Kino');
  });

  test('event by-id provider throws when the id is missing', () async {
    final repository = MockOpenapi();
    when(() => repository.calendarEventsGet()).thenAnswer(
      (_) async => chopperListResponse(const <EventCompleteTicketUrl>[]),
    );
    final container = makeRepositoryContainer(repository: repository);
    addTearDown(container.dispose);

    await expectLater(
      container.read(eventByIdProvider('missing').future),
      throwsA(isA<StateError>()),
    );
  });
}
