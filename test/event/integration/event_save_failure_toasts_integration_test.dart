import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:titan/event/providers/event_provider.dart';
import 'package:titan/event/ui/pages/event_pages/add_edit_event_page.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/tools/ui/widgets/date_entry.dart';

import '../../shared/app_scaffold.dart';

/// The save button reports a refusal instead of pretending the save worked.
/// The existing tests only drive the two SUCCESS paths ("Event added" /
/// "Event edited"), so the error arms were dark — and an edit that silently
/// looked saved is exactly the failure a user would not notice.
///
/// Both arms are driven: the edit form reports "Error while editing" when the
/// PATCH fails, and a full create form reports "Error while adding" when the
/// POST fails.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  void stubLists() {
    when(
      () => scaffold.repository.calendarEventsConfirmedGet(),
    ).thenAnswer((_) async => chopperListResponse(<EventCompleteTicketUrl>[]));
    when(() => scaffold.repository.bookingRoomsGet()).thenAnswer(
      (_) async => chopperListResponse([
        RoomComplete.empty().copyWith(id: 'r-1', name: 'Amphi Darwin'),
      ]),
    );
  }

  Future<void> submit(WidgetTester tester, String label) async {
    await tester.dragUntilVisible(
      find.text(label),
      find.byType(SingleChildScrollView).last,
      const Offset(0, -200),
    );
    await settle(tester, frames: 2);
    await tester.tap(find.text(label));
    await settle(tester, frames: 12);
  }

  testWidgets('a refused edit keeps the form and reports the editing error', (
    tester,
  ) async {
    stubLists();
    final container = scaffold.makeContainer(userId: 'user-1');
    addTearDown(container.dispose);
    final now = DateTime.now();
    container
        .read(eventProvider.notifier)
        .setEvent(
          EventCompleteTicketUrl.empty().copyWith(
            id: 'e-1',
            name: 'Kermesse',
            associationId: 'BDE Info',
            location: 'Cour',
            description: 'Fête du campus',
            start: now.add(const Duration(days: 2, hours: 10)),
            end: now.add(const Duration(days: 2, hours: 12)),
          ),
        );
    when(
      () => scaffold.repository.calendarEventsEventIdPatch(
        eventId: any(named: 'eventId'),
        body: any(named: 'body'),
      ),
    ).thenThrow(Exception('patch refused'));

    await scaffold.pumpWidgetApp(
      tester,
      AddEditEventPage(),
      container,
      surface: const ui.Size(900, 1400),
    );
    await settle(tester, frames: 4);

    await submit(tester, 'Edit');

    expect(find.textContaining('Error'), findsWidgets);
    // The form stays up so the edition is not lost.
    expect(find.byType(AddEditEventPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
  });

  testWidgets('a refused create keeps the form and reports the adding error', (
    tester,
  ) async {
    stubLists();
    final container = scaffold.makeContainer(userId: 'user-1');
    addTearDown(container.dispose);
    when(() => scaffold.repository.calendarEventsPost(body: any(named: 'body')))
        .thenThrow(Exception('post refused'));

    await scaffold.pumpWidgetApp(
      tester,
      AddEditEventPage(),
      container,
      surface: const ui.Size(900, 1400),
    );
    await settle(tester, frames: 4);

    await tester.enterText(find.byType(TextFormField).at(0), 'Soirée Kino');
    await tester.enterText(find.byType(TextFormField).at(1), 'BDE Info');
    await tester.enterText(
      find.byType(TextFormField).at(5),
      'Deux films, une discussion',
    );
    await settle(tester, frames: 2);
    await tester.tap(find.text('All day'));
    await settle(tester, frames: 2);
    await tester.tap(find.text('Room'));
    await settle(tester, frames: 6);
    await tester.tap(find.text('Amphi Darwin'));
    await settle(tester, frames: 2);

    await tester.ensureVisible(find.byType(DateEntry).at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DateEntry).at(0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await settle(tester, frames: 6);
    await tester.ensureVisible(find.byType(DateEntry).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DateEntry).at(1));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OK'));
    await settle(tester, frames: 6);

    await submit(tester, 'Add');

    expect(find.text('Error while adding'), findsOneWidget);
    expect(find.text('Event added'), findsNothing);
    expect(find.byType(AddEditEventPage), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(seconds: 4));
    await tester.pump();
  });
}
