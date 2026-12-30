import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/vote/ui/components/member_card.dart';

import '../../shared/app_scaffold.dart';

/// `MemberCard`'s admin modal in both shapes: with an `onEdit` callback the
/// sheet offers Edit and Delete, and without one it offers Delete only.
///
/// The vote list form omits `onEdit`, so its sheet never shows a dead Edit
/// button; the optional callback remains for callers that have a real edit
/// action.
void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  final member = ListMemberComplete(
    userId: 'u-1',
    role: 'Treasurer',
    user: CoreUserSimple.empty().copyWith(
      id: 'u-1',
      firstname: 'Jane',
      name: 'Doe',
    ),
  );

  Future<void> openModal(WidgetTester tester) async {
    await tester.tap(find.text('Jane Doe'));
    // The card waits 150ms before opening the sheet.
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
  }

  testWidgets('an admin card with onEdit offers Edit and Delete', (
    tester,
  ) async {
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);
    var edited = 0;
    var deleted = 0;

    await pumpWidgetAt(
      tester,
      MemberCard(
        member: member,
        isAdmin: true,
        onEdit: () => edited++,
        onDelete: () => deleted++,
      ),
      container: container,
      surface: const ui.Size(600, 1000),
    );

    await openModal(tester);
    expect(find.text('Edit'), findsOneWidget);
    expect(find.text('Delete'), findsOneWidget);

    await tester.tap(find.text('Edit'));
    await settle(tester, frames: 4);
    expect(edited, 1);

    await tester.tap(find.text('Delete'));
    await settle(tester, frames: 4);
    expect(deleted, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an admin card without onEdit offers Delete only', (
    tester,
  ) async {
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);
    var deleted = 0;

    await pumpWidgetAt(
      tester,
      MemberCard(member: member, isAdmin: true, onDelete: () => deleted++),
      container: container,
      surface: const ui.Size(600, 1000),
    );

    await openModal(tester);
    expect(find.text('Edit'), findsNothing);
    expect(find.text('Delete'), findsOneWidget);

    await tester.tap(find.text('Delete'));
    await settle(tester, frames: 4);
    expect(deleted, 1);
    expect(tester.takeException(), isNull);
  });
}
