import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/booking/router.dart';
import 'package:titan/booking/ui/pages/main_page/main_page.dart';
import 'package:titan/generated/openapi.enums.swagger.dart' as enums;
import 'package:titan/generated/openapi.models.swagger.dart';

import '../../shared/app_scaffold.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'deep link to /booking/detail/<id> loads that booking without the list page',
    (tester) async {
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

      await scaffold.pumpApp(
        tester,
        container,
        initialPath: BookingRouter.detailPath('booking-1'),
        pumpAndSettle: false,
      );
      await settle(tester);

      expect(find.text('approved'), findsOneWidget);
      expect(find.textContaining('Bring your own keys'), findsOneWidget);
      expect(find.textContaining('Other'), findsNothing);
      expect(find.byType(BookingMainPage), findsNothing);
      verify(() => scaffold.repository.bookingBookingsUsersMeGet()).called(1);
      verifyNever(() => scaffold.repository.bookingBookingsConfirmedGet());
    },
  );

  testWidgets('deep link to /booking/detail/<missing> shows the error state', (
    tester,
  ) async {
    final container = scaffold.makeContainer(retry: (count, error) => null);
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);
    when(() => scaffold.repository.bookingBookingsUsersMeGet())
        .thenAnswer((_) async => chopperListResponse(<BookingReturn>[]));

    final path = BookingRouter.detailPath('missing');
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: path,
      pumpAndSettle: false,
    );
    await settle(tester);

    expect(QR.currentPath, path);
    expect(find.text('An error occurred'), findsOneWidget);
    expect(find.text('approved'), findsNothing);
    expect(find.byType(BookingMainPage), findsNothing);
    verify(() => scaffold.repository.bookingBookingsUsersMeGet()).called(1);
    expect(tester.takeException(), isNull);
  });
}
