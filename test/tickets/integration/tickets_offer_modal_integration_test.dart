import 'package:chopper/chopper.dart' as chopper;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:titan/generated/openapi.models.swagger.dart' as models;
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tickets/ui/components/offer_ticket_modal.dart';

import 'package:titan/tickets/providers/ticket_change_over_provider.dart';

import '../../shared/app_scaffold.dart';

/// The transfer sheet (`offer_ticket_modal.dart`, 49 executable lines):
/// the email validator, the success round-trip (pop + toast + ticket
/// reload) and the three backend error mappings — the not-owner, the
/// not-found and the generic failure.
///
/// The fallback beside the error message (`error != null ? _errorMessage : …`)
/// cannot be produced by the REAL notifier: `requestChangeOver` answers false
/// only from its own `catch`, which has just stored `AsyncValue.error`. The
/// last test therefore drives the sheet's own contract instead — it overrides
/// `ticketChangeOverProvider` with a notifier that refuses without storing an
/// error, which is what the sheet's `success == false` branch has to cope
/// with, and observes the generic message rather than a blank toast.
///
/// Mounted through the real journey: `/tickets` lists one transferable
/// ticket (not scanned, session in the future) whose card opens the
/// sheet. Every test deep-links the SAME path (convention 10).
/// A refusal that stores no error: the sheet's `success == false` branch with
/// an empty `ticketChangeOverProvider`, which the real notifier never leaves
/// behind (its only false answer comes from the `catch` that fills it).
class _SilentRefusalNotifier extends TicketChangeOverNotifier {
  @override
  Future<bool> requestChangeOver(String ticketId, String email) async => false;
}

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  models.AppCoreTicketsSchemasTicketsTicketComplete transferableTicket() =>
      models.AppCoreTicketsSchemasTicketsTicketComplete.empty().copyWith(
        id: 't-1',
        scanned: false,
        event: models.EventSimple.empty().copyWith(id: 'e-1', name: 'Gala'),
        category: models.Category.empty().copyWith(id: 'c-1', name: 'Normal'),
        session: models.Session.empty().copyWith(
          id: 's-1',
          name: 'Vendredi',
          startDatetime: DateTime(2100),
        ),
      );

  Future<void> pumpTickets(
    WidgetTester tester, {
    List<dynamic> providerOverrides = const [],
  }) async {
    final container = scaffold.makeContainer(
      providerOverrides: providerOverrides,
    );
    addTearDown(container.dispose);
    // The real MyStoresNotifier.build fires this endpoint; a plain user
    // has no stores, which also keeps the admin button off the page.
    when(() => scaffold.repository.mypaymentUsersMeStoresGet())
        .thenAnswer((_) async => chopperListResponse(<models.UserStore>[]));
    when(() => scaffold.repository.ticketsUserMeTicketsGet())
        .thenAnswer((_) async => chopperListResponse([transferableTicket()]));
    scaffold.setWideSurface(tester);
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: '/tickets',
      pumpAndSettle: false,
    );
    await settle(tester);
  }

  Finder modalButton() => find.descendant(
    of: find.byType(OfferTicketModal),
    matching: find.text('Transfer this ticket'),
  );

  Finder modalEmailField() => find.descendant(
    of: find.byType(OfferTicketModal),
    matching: find.byType(TextFormField).first,
  );

  testWidgets('the sheet refuses an invalid email before any request', (
    tester,
  ) async {
    await pumpTickets(tester);

    await scaffold.openModal(tester, find.text('Transfer this ticket'));
    expect(scaffold.isModalOpen(tester), isTrue);
    expect(find.text('Email'), findsOneWidget);
    expect(
      find.text(
        'An email will be sent to this address. '
        'The recipient needs an account to accept the transfer. '
        'Any pending invitation will be replaced.',
      ),
      findsOneWidget,
    );

    await tester.enterText(modalEmailField(), 'not-an-email');
    await scaffold.tapInModal(tester, modalButton());

    expect(find.text('Invalid email address'), findsOneWidget);
    verifyNever(
      () => scaffold.repository.ticketsUserMeTicketsChangeOverRequestPost(
        body: any(named: 'body'),
      ),
    );
    // A refused submit never closes the sheet.
    expect(scaffold.isModalOpen(tester), isTrue);
  });

  testWidgets('a valid transfer sends the invitation and reloads the list', (
    tester,
  ) async {
    await pumpTickets(tester);
    when(
      () => scaffold.repository.ticketsUserMeTicketsChangeOverRequestPost(
        body: any(named: 'body'),
      ),
    ).thenAnswer(
      (_) async => chopper.Response<void>(http.Response('ok', 200), null),
    );

    await scaffold.openModal(tester, find.text('Transfer this ticket'));
    await tester.enterText(modalEmailField(), 'ada@example.com');
    // Drop the mount-time ticket loads so the verify below counts ONLY
    // the post-success reload (mocktail's verify consumes matched calls).
    clearInteractions(scaffold.repository);

    await scaffold.tapInModal(tester, modalButton());
    await settle(tester, frames: 6);

    expect(scaffold.isModalOpen(tester), isFalse);
    expect(
      find.text(
        'Request registered. An email will be sent to this address; '
        'an account is needed to accept the transfer.',
      ),
      findsOneWidget,
    );
    verify(() => scaffold.repository.ticketsUserMeTicketsGet()).called(1);
    // The exact invitation body travels to the wire.
    final body = verify(
      () => scaffold.repository.ticketsUserMeTicketsChangeOverRequestPost(
        body: captureAny(named: 'body'),
      ),
    ).captured;
    expect(
      (body.single as models.TicketChangeOverInvitation).email,
      'ada@example.com',
    );
    expect((body.single as models.TicketChangeOverInvitation).ticketId, 't-1');
    await scaffold.drainToast(tester);
  });

  testWidgets('backend refusals map to their own error strings', (
    tester,
  ) async {
    await pumpTickets(tester);

    Future<void> refuse(String error) async {
      when(
        () => scaffold.repository.ticketsUserMeTicketsChangeOverRequestPost(
          body: any(named: 'body'),
        ),
      ).thenAnswer(
        (_) async => chopper.Response<void>(
          http.Response(error, 500),
          null,
          error: error,
        ),
      );
      await tester.enterText(modalEmailField(), 'ada@example.com');
      await scaffold.tapInModal(tester, modalButton());
      await settle(tester, frames: 6);
    }

    await scaffold.openModal(tester, find.text('Transfer this ticket'));

    await refuse('User is not the owner');
    expect(find.text('You are not the owner of this ticket'), findsOneWidget);
    await scaffold.drainToast(tester);

    await refuse('Ticket not found');
    expect(find.text('Ticket not found'), findsOneWidget);
    await scaffold.drainToast(tester);

    await refuse(
      '{"detail":[{"type":"value_error","loc":["body","email"],"msg":'
      '"value is not a valid email address: The part after the @-sign is not '
      'valid."}]}',
    );
    expect(find.text('Invalid email address'), findsOneWidget);
    await scaffold.drainToast(tester);

    await refuse('A scanned ticket can not be transferred');
    expect(find.textContaining('already been used'), findsOneWidget);
    await scaffold.drainToast(tester);

    await refuse('boom');
    expect(find.text('Failed to send transfer invitation'), findsOneWidget);
    await scaffold.drainToast(tester);

    // A refusal never closes the sheet.
    expect(scaffold.isModalOpen(tester), isTrue);
  });

  testWidgets('a refusal without a stored error says the send failed', (
    tester,
  ) async {
    await pumpTickets(
      tester,
      providerOverrides: [
        ticketChangeOverProvider.overrideWith(_SilentRefusalNotifier.new),
      ],
    );

    await scaffold.openModal(tester, find.text('Transfer this ticket'));
    await tester.enterText(modalEmailField(), 'ada@example.com');
    await scaffold.tapInModal(tester, modalButton());

    // No error to translate, so the sheet falls back to its generic message
    // instead of rendering an empty one — and, being a refusal, it stays open.
    expect(find.text('Failed to send transfer invitation'), findsOneWidget);
    expect(scaffold.isModalOpen(tester), isTrue);
    expect(tester.takeException(), isNull);
    await scaffold.drainToast(tester);
  });
}
