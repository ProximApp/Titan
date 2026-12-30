import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/booking/router.dart';
import 'package:titan/booking/ui/pages/main_page/main_page.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.enums.swagger.dart' as enums;
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/main.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';

import '../../shared/app_scaffold.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('an app link opens the booking detail and not the feed', (
    tester,
  ) async {
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);
    when(() => scaffold.repository.bookingBookingsUsersMeGet()).thenAnswer(
      (_) async => chopperListResponse([
        BookingReturn.empty().copyWith(
          id: 'booking-1',
          note: 'Bring your own keys',
          decision: enums.Decision.approved,
          room: RoomComplete.empty().copyWith(id: 'room-1', name: 'Amphi A'),
        ),
        BookingReturn.empty().copyWith(id: 'booking-2', note: 'Other'),
      ]),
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

    expect(find.text('Aucune actualité disponible'), findsOneWidget);
    expect(QR.currentPath, FeedRouter.root);

    final detailPath = BookingRouter.detailPath('booking-1');
    links.add(Uri.parse('fr.myecl.titan.dev://booking/detail/booking-1'));
    await tester.pump();
    await settle(tester, frames: 20);

    expect(QR.currentPath, detailPath);
    expect(container.read(pathForwardingProvider).path, detailPath);
    expect(container.read(pathForwardingProvider).preAuth, isTrue);
    expect(find.text('approved'), findsOneWidget);
    expect(find.textContaining('Bring your own keys'), findsOneWidget);
    expect(find.textContaining('Other'), findsNothing);
    expect(find.byType(BookingMainPage), findsNothing);
    expect(find.text('Aucune actualité disponible'), findsNothing);
    verify(() => scaffold.repository.bookingBookingsUsersMeGet()).called(1);
    verifyNever(() => scaffold.repository.bookingBookingsConfirmedGet());
    await scaffold.unmountApp(tester);
  });
}
