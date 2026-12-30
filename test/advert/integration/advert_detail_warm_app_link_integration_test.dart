import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/advert/router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/main.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';

import '../../shared/app_scaffold.dart';
import '../advert_fixtures.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'a warm app link opens the advert detail and never falls back to the feed',
    (tester) async {
      final container = scaffold.makeContainer();
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      stubAdvertDetail(scaffold.repository);
      final links = StreamController<Uri?>();
      addTearDown(links.close);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MyApp(appLinksStream: links.stream),
        ),
      );
      await settle(tester, frames: 20);

      expect(find.text('Aucune actualité disponible'), findsOneWidget);
      expect(QR.currentPath, FeedRouter.root);

      final detailPath = AdvertRouter.detailPath('a-1');
      links.add(Uri.parse('fr.myecl.titan.dev://advert/detail/a-1'));
      await tester.pump();
      await settle(tester, frames: 20);

      expect(find.text('BDE'), findsWidgets);
      expect(
        find.textContaining('Garage sale', findRichText: true),
        findsWidgets,
      );
      expect(find.text('Aucune actualité disponible'), findsNothing);
      expect(QR.currentPath, detailPath);
      expect(container.read(pathForwardingProvider).path, detailPath);
      expect(container.read(pathForwardingProvider).preAuth, isTrue);
      verify(
        () => scaffold.repository.advertAdvertsAdvertIdGet(advertId: 'a-1'),
      ).called(1);
      verifyNever(() => scaffold.repository.advertAdvertsGet());
      await scaffold.unmountApp(tester);
    },
  );
}
