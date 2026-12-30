import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:titan/advert/providers/advert_provider.dart';
import 'package:titan/advert/router.dart';
import 'package:titan/generated/openapi.swagger.dart';

import '../../shared/app_scaffold.dart';

/// The advert detail page renders the advert selected in `advertProvider`
/// (feed news action → `/advert/detail`). Poster and association logo fetches
/// answer 404, so the card falls back to its placeholders, like the main page.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('the adverts detail page renders the selected advert', (
    tester,
  ) async {
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);

    when(() => scaffold.repository.associationsGet())
        .thenAnswer((_) async => chopperListResponse(<Association>[]));
    when(
      () => scaffold.repository.associationsAssociationIdLogoGet(
        associationId: any(named: 'associationId'),
      ),
    ).thenAnswer(
      (_) async => chopper.Response<List<int>>(
        http.Response('{"detail": "File does not exist"}', 404),
        [],
        error: 'File does not exist',
      ),
    );
    when(
      () => scaffold.repository.advertAdvertsAdvertIdPictureGet(
        advertId: any(named: 'advertId'),
      ),
    ).thenAnswer(
      (_) async => chopper.Response<List<int>>(
        http.Response('{"detail": "File does not exist"}', 404),
        [],
        error: 'File does not exist',
      ),
    );

    container
        .read(advertProvider.notifier)
        .setAdvert(
          AdvertComplete.empty().copyWith(
            id: 'a-1',
            title: 'Promo du BDE',
            content: 'Viens au stand cette semaine',
            advertiserId: 'asso-1',
            date: DateTime(2026, 5, 1),
          ),
        );

    await scaffold.pumpApp(
      tester,
      container,
      initialPath: '${AdvertRouter.root}${AdvertRouter.detail}',
      pumpAndSettle: false,
    );
    await settle(tester, frames: 10);

    expect(
      find.textContaining('Promo du BDE', findRichText: true),
      findsWidgets,
    );
    expect(
      find.textContaining('Viens au stand', findRichText: true),
      findsWidgets,
    );
    expect(tester.takeException(), isNull);
  });
}
