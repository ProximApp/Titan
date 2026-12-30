import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/super_admin/providers/permissions_list_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../shared/app_scaffold.dart';

/// Permissions that only land when the test says so, as after a cold start.
class _LatePermissionsNotifier extends PermissionsNotifier {
  @override
  AsyncValue<List<CorePermission>> build() => const AsyncValue.loading();

  void land(List<CorePermission> permissions) =>
      state = AsyncValue.data(permissions);
}

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
    when(() => scaffold.repository.feedAdminNewsGet())
        .thenAnswer((_) async => chopperListResponse(<News>[]));
    when(
      () => scaffold.repository.feedNewsGet(
        limit: any(named: 'limit'),
        offset: any(named: 'offset'),
        order: any(named: 'order'),
        startAfter: any(named: 'startAfter'),
        startBefore: any(named: 'startBefore'),
      ),
    ).thenAnswer((_) async => chopperListResponse(<News>[]));
  });

  Future<void> openWithLatePermissions(
    WidgetTester tester,
    List<CorePermission> permissions,
  ) async {
    final container = scaffold.makeContainer(
      user: CoreUser.empty().copyWith(
        groups: [CoreGroupSimple.empty().copyWith(id: 'g-feed')],
      ),
      seedAsyncUser: true,
      providerOverrides: [
        permissionsProvider.overrideWith(_LatePermissionsNotifier.new),
      ],
    );
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: '/feed/event_handling',
      pumpAndSettle: false,
    );
    await settle(tester, frames: 6);
    expect(find.text('Event Management'), findsNothing);

    (container.read(permissionsProvider.notifier) as _LatePermissionsNotifier)
        .land(permissions);
    await settle(tester, frames: 12);
  }

  const manageFeed = CorePermission(
    permissionName: 'manage_feed',
    groups: ['g-feed'],
    accountTypes: [],
  );

  testWidgets('a deep link waits for the permissions before letting in', (
    tester,
  ) async {
    await openWithLatePermissions(tester, [manageFeed]);
    expect(QR.currentPath, '/feed/event_handling');
    expect(find.text('Event Management'), findsOneWidget);
    await scaffold.unmountApp(tester);
  });

  testWidgets('a user without the permission is sent back to the feed', (
    tester,
  ) async {
    await openWithLatePermissions(tester, [
      manageFeed.copyWith(groups: ['other']),
    ]);
    expect(QR.currentPath, '/feed');
    expect(find.text('Event Management'), findsNothing);
    await scaffold.unmountApp(tester);
  });
}
