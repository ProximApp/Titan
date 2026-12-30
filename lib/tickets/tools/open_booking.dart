import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/tickets/router.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';

const ticketEventIdParam = 'ticketEventId';

/// Opens the booking page of a ticket event.
///
/// The event is part of the address, so that the page survives a reload and
/// can be shared. The forwarded path has to be the very same one: the
/// middleware redirects to it otherwise.
void openTicketBooking(PathForwardingProvider forwarding, String eventId) {
  final queryParameters = {ticketEventIdParam: eventId};
  final path = Uri(
    path: TicketsRouter.root + TicketsRouter.book,
    queryParameters: queryParameters,
  ).toString();
  forwarding.forward(path, queryParameters: queryParameters);
  QR.to(path);
}
