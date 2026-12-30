import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/booking/providers/booking_deep_link_provider.dart';
import 'package:titan/booking/router.dart';
import 'package:titan/booking/ui/pages/detail_pages/detail_booking.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/tools/middlewares/authenticated_middleware.dart';
import 'package:titan/tools/middlewares/deferred_middleware.dart';

import '../../generated/openapi_mock_factories.dart';
import '../../shared/repository_test_support.dart';

final _bookingRouterProvider = Provider<BookingRouter>(
  (ref) => BookingRouter(ref),
);

void main() {
  test('detailPath encodes the booking id', () {
    expect(
      BookingRouter.detailPath('booking 1'),
      '/booking/detail/booking%201',
    );
  });

  test(
    'detailRoute is a top-level authenticated route with its loader',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final route = container.read(_bookingRouterProvider).detailRoute();

      expect(route.name, 'booking_detail');
      expect(route.path, '/booking/detail/:bookingId');
      expect(route.middleware, hasLength(2));
      expect(route.middleware!.first, isA<AuthenticatedMiddleware>());
      expect(route.middleware!.last, isA<DeferredLoadingMiddleware>());

      await (route.middleware!.last as DeferredLoadingMiddleware).loader();
      expect(route.builder!(), isA<DetailBookingDeepLinkPage>());
    },
  );

  test(
    'bookingByIdProvider loads the matching booking from the repository',
    () async {
      final repository = MockOpenapi();
      final container = makeRepositoryContainer(repository: repository);
      addTearDown(container.dispose);
      final booking = MockBookingReturn.any.copyWith(
        id: 'booking-1',
        note: 'Bring your own keys',
        entity: 'BDE',
      );
      when(
        () => repository.bookingBookingsUsersMeGet(),
      ).thenAnswer((_) async => chopperListResponse<BookingReturn>([booking]));

      final loaded = await container.read(
        bookingByIdProvider('booking-1').future,
      );

      expect(loaded.id, 'booking-1');
      expect(loaded.note, 'Bring your own keys');
      expect(loaded.entity, 'BDE');
    },
  );

  test(
    'bookingByIdProvider fails when the booking is not in the list',
    () async {
      final repository = MockOpenapi();
      final container = makeRepositoryContainer(repository: repository);
      addTearDown(container.dispose);
      when(
        () => repository.bookingBookingsUsersMeGet(),
      ).thenAnswer((_) async => chopperListResponse<BookingReturn>(const []));

      await expectLater(
        container.read(bookingByIdProvider('missing').future),
        throwsA(isA<StateError>()),
      );
    },
  );
}
