import 'dart:async';

import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/cinema/router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/main.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';

import '../../shared/app_scaffold.dart';
import '../cinema_fixtures.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('an AppLinks cinema link opens the session detail', (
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
    when(
      () => scaffold.repository.notificationTopicsGet(),
    ).thenAnswer((_) async => chopperListResponse(const <TopicUser>[]));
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
    final links = StreamController<Uri?>();
    addTearDown(links.close);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MyApp(appLinksStream: links.stream),
      ),
    );
    await settle(tester, frames: 20);

    expect(QR.currentPath, FeedRouter.root);
    expect(find.text('Aucune actualité disponible'), findsOneWidget);

    final detailPath = CinemaRouter.detailPath('c-2');
    links.add(
      Uri.parse('fr.myecl.titan.dev://cinema/detail/c-2'),
    );
    await tester.pump();
    await settle(tester, frames: 20);

    expect(QR.currentPath, detailPath);
    expect(container.read(pathForwardingProvider).path, detailPath);
    expect(container.read(pathForwardingProvider).preAuth, isTrue);
    expect(find.text('Akira'), findsOneWidget);
    expect(find.textContaining('Neo-Tokyo is about to explode'), findsOneWidget);
    expect(find.text('Blade Runner'), findsNothing);
    expect(find.text("A l'affiche"), findsNothing);
    expect(find.text('Aucune actualité disponible'), findsNothing);
    verify(() => scaffold.repository.cinemaSessionsGet()).called(1);
    await scaffold.unmountApp(tester);
  });
}
