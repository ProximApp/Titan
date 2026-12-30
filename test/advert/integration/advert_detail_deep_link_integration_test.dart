import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/advert/router.dart';
import 'package:titan/generated/openapi.swagger.dart';

import '../../shared/app_scaffold.dart';
import '../advert_fixtures.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('deep link to /advert/detail/<id> loads only that advert by id', (
    tester,
  ) async {
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);
    stubAdvertDetail(scaffold.repository);

    await scaffold.pumpApp(
      tester,
      container,
      initialPath: AdvertRouter.detailPath('a-1'),
      pumpAndSettle: false,
    );
    await settle(tester);

    expect(find.text('BDE'), findsWidgets);
    expect(
      find.textContaining('Garage sale', findRichText: true),
      findsWidgets,
    );
    expect(
      find.textContaining('Everything must go', findRichText: true),
      findsWidgets,
    );
    verify(() => scaffold.repository.advertAdvertsAdvertIdGet(advertId: 'a-1'))
        .called(1);
    verifyNever(() => scaffold.repository.advertAdvertsGet());
  });

  testWidgets(
    'deep link to /advert/detail/<missing> shows the not-found error',
    (tester) async {
      final container = scaffold.makeContainer(retry: (count, error) => null);
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      when(
        () => scaffold.repository.advertAdvertsAdvertIdGet(advertId: 'missing'),
      ).thenAnswer((_) async => chopperError<AdvertComplete>(404));

      final path = AdvertRouter.detailPath('missing');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester);

      expect(QR.currentPath, path);
      expect(find.text('Advert not found'), findsOneWidget);
      expect(find.text('Garage sale'), findsNothing);
      verify(
        () => scaffold.repository.advertAdvertsAdvertIdGet(advertId: 'missing'),
      ).called(1);
      expect(tester.takeException(), isNull);
    },
  );
}
