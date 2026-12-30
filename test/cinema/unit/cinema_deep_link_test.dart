import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/cinema/providers/session_provider.dart';
import 'package:titan/cinema/router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/tools/middlewares/authenticated_middleware.dart';
import 'package:titan/tools/middlewares/deferred_middleware.dart';

import '../../shared/repository_test_support.dart';

final _cinemaRouterProvider = Provider<CinemaRouter>(
  (ref) => CinemaRouter(ref),
);

void main() {
  test('cinema detail path encodes the session id', () {
    expect(CinemaRouter.detailPath('a b'), '/cinema/detail/a%20b');
  });

  test('cinema detail route is top-level and gated', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);

    final route = container.read(_cinemaRouterProvider).detailRoute();

    expect(route.name, 'cinema_detail');
    expect(route.path, '/cinema/detail/:sessionId');
    expect(route.middleware!.first, isA<AuthenticatedMiddleware>());
    expect(route.middleware!.last, isA<DeferredLoadingMiddleware>());
  });

  test('session by-id provider finds a session from the list', () async {
    final repository = MockOpenapi();
    final session = CineSessionComplete.empty().copyWith(
      id: 'c-1',
      name: 'Blade Runner',
      start: DateTime(2026, 11, 5),
    );
    when(() => repository.cinemaSessionsGet())
        .thenAnswer((_) async => chopperListResponse([session]));
    final container = makeRepositoryContainer(repository: repository);
    addTearDown(container.dispose);

    final result = await container.read(sessionByIdProvider('c-1').future);

    expect(result.id, 'c-1');
    expect(result.name, 'Blade Runner');
  });

  test('session by-id provider throws when the id is missing', () async {
    final repository = MockOpenapi();
    when(() => repository.cinemaSessionsGet()).thenAnswer(
      (_) async => chopperListResponse(const <CineSessionComplete>[]),
    );
    final container = makeRepositoryContainer(repository: repository);
    addTearDown(container.dispose);

    await expectLater(
      container.read(sessionByIdProvider('missing').future),
      throwsA(isA<StateError>()),
    );
  });
}
