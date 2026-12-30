import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/mypayment/providers/my_stores_provider.dart';
import 'package:titan/tickets/providers/can_manage_ticket_events_provider.dart';
import 'package:titan/user/providers/user_provider.dart';

UserStore storeFor(
  String id, {
  String? associationId,
  bool canManageEvents = true,
}) => UserStore.empty().copyWith(
  id: id,
  name: 'Boutique $id',
  associationId: associationId,
  canManageEvents: canManageEvents,
);

/// Stands in for the real [MyStoresNotifier], whose build() fetches from the
/// repository. Fakes must hand their data through build(): assigning state
/// before riverpod has initialized the notifier throws.
class _FakeMyStoresNotifier extends MyStoresNotifier {
  _FakeMyStoresNotifier(this.stores);

  final AsyncValue<List<UserStore>> stores;

  @override
  AsyncValue<List<UserStore>> build() => stores;
}

ProviderContainer makeContainer(
  AsyncValue<List<UserStore>> stores, {
  AsyncValue<CoreUser>? user,
}) {
  final container = ProviderContainer(
    overrides: [
      asyncUserProvider.overrideWithBuild(
        (_, _) => user ?? AsyncValue.data(CoreUser.empty()),
      ),
      myStoresProvider.overrideWith(() => _FakeMyStoresNotifier(stores)),
    ],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('the right is read from the user stores as the backend sends them', () {
    final json = storeFor('store-1', canManageEvents: false).toJson();
    expect(UserStore.fromJson(json).canManageEvents, isFalse);
    json['can_manage_events'] = true;
    expect(UserStore.fromJson(json).canManageEvents, isTrue);
    // A backend that does not know the field yet
    json.remove('can_manage_events');
    expect(UserStore.fromJson(json).canManageEvents, isFalse);
  });

  group('canManageTicketEventsProvider', () {
    bool canManage(AsyncValue<List<UserStore>> stores) =>
        makeContainer(stores).read(canManageTicketEventsProvider);

    test('is false while the stores are loading or after an error', () {
      expect(canManage(const AsyncValue.loading()), isFalse);
      expect(canManage(AsyncValue.error('error', StackTrace.empty)), isFalse);
    });

    test('is false without any store, or without the right', () {
      expect(canManage(const AsyncValue.data([])), isFalse);
      expect(
        canManage(AsyncValue.data([storeFor('a', canManageEvents: false)])),
        isFalse,
      );
    });

    test('is true without the right to manage the sellers', () {
      final store = storeFor('a');
      expect(store.canManageSellers, isFalse);
      expect(canManage(AsyncValue.data([store])), isTrue);
    });
  });

  test('only the stores with the right are offered', () {
    final container = makeContainer(
      AsyncValue.data([
        storeFor('a', canManageEvents: false),
        storeFor('b'),
        storeFor('c'),
      ]),
    );

    expect(container.read(ticketEventStoresProvider).map((s) => s.id), [
      'b',
      'c',
    ]);
  });

  test('the rights are loading until the user and the stores are known', () {
    bool isLoading(
      AsyncValue<List<UserStore>> stores, {
      AsyncValue<CoreUser>? user,
    }) => makeContainer(
      stores,
      user: user,
    ).read(areTicketEventRightsLoadingProvider);

    expect(isLoading(const AsyncValue.loading()), isTrue);
    expect(
      isLoading(const AsyncValue.data([]), user: const AsyncValue.loading()),
      isTrue,
    );
    expect(isLoading(const AsyncValue.data([])), isFalse);
  });

  test('canManageTicketEventsForAssociationProvider matches the store of the '
      'association, directly or through its structure', () {
    final container = makeContainer(
      AsyncValue.data([
        storeFor('a', associationId: 'asso-1'),
        storeFor('b', associationId: 'asso-2', canManageEvents: false),
        storeFor('c').copyWith(
          structure: Structure.empty().copyWith(
            associationMembership: MembershipSimple.empty().copyWith(
              id: 'asso-3',
            ),
          ),
        ),
      ]),
    );
    bool canManage(String? associationId) => container.read(
      canManageTicketEventsForAssociationProvider(associationId),
    );

    expect(canManage(null), isFalse);
    expect(canManage('asso-1'), isTrue);
    expect(canManage('asso-2'), isFalse);
    expect(canManage('asso-3'), isTrue);
    expect(canManage('asso-4'), isFalse);
  });
}
