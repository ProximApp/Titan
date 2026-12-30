import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/booking/adapters/booking_return_applicant.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/tools/repository/repository.dart';

final bookingByIdProvider = FutureProvider.autoDispose
    .family<BookingReturnApplicant, String>((ref, bookingId) async {
      final repository = ref.watch(repositoryProvider);
      final response = await repository.bookingBookingsUsersMeGet();
      if (!response.isSuccessful) {
        throw response.error ?? StateError('Failed to load bookings');
      }
      final bookings = response.body ?? const <BookingReturn>[];
      for (final booking in bookings) {
        if (booking.id == bookingId) {
          return booking.toBookingReturnApplicant().copyWith(
            note: booking.note,
            entity: booking.entity,
          );
        }
      }
      throw StateError('Booking $bookingId not found');
    });
