import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/cinema/router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';

import '../../shared/app_scaffold.dart';
import '../cinema_fixtures.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('deep link to /cinema/detail/<id> opens that session', (
    tester,
  ) async {
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);
    when(() => scaffold.repository.cinemaSessionsGet()).thenAnswer(
      (_) async => chopperListResponse([
        session('c-1', 'Blade Runner', overview: 'Old session'),
        session('c-2', 'Akira', overview: 'Neo-Tokyo is about to explode'),
      ]),
    );
    when(() => scaffold.repository.notificationTopicsGet())
        .thenAnswer((_) async => chopperListResponse(const <TopicUser>[]));
    when(
      () => scaffold.repository.cinemaSessionsSessionIdPosterGet(
        sessionId: any(named: 'sessionId'),
      ),
    ).thenAnswer(
      (_) async => chopper.Response<List<int>>(
        http.Response('{"detail": "File does not exist"}', 404),
        [],
        error: 'File does not exist',
      ),
    );

    final path = CinemaRouter.detailPath('c-2');
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: path,
      pumpAndSettle: false,
    );
    await settle(tester, frames: 20);

    expect(QR.currentPath, path);
    expect(find.text('Akira'), findsOneWidget);
    expect(
      find.textContaining('Neo-Tokyo is about to explode'),
      findsOneWidget,
    );
    expect(find.text('Blade Runner'), findsNothing);
    expect(find.text("A l'affiche"), findsNothing);
    verify(() => scaffold.repository.cinemaSessionsGet()).called(1);
  });

  testWidgets('deep link to /cinema/detail/<missing> shows the error state', (
    tester,
  ) async {
    final container = scaffold.makeContainer(retry: (count, error) => null);
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);
    when(() => scaffold.repository.cinemaSessionsGet()).thenAnswer(
      (_) async => chopperListResponse([session('c-1', 'Blade Runner')]),
    );

    final path = CinemaRouter.detailPath('c-missing');
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: path,
      pumpAndSettle: false,
    );
    await settle(tester, frames: 20);

    expect(QR.currentPath, path);
    expect(find.text('No session'), findsOneWidget);
    expect(find.text('Blade Runner'), findsNothing);
    expect(find.text("A l'affiche"), findsNothing);
    verify(() => scaffold.repository.cinemaSessionsGet()).called(1);
    expect(tester.takeException(), isNull);
  });
}
