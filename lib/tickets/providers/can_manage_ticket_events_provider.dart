import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/mypayment/providers/my_stores_provider.dart';
import 'package:titan/user/providers/user_provider.dart';

bool _storeBelongsToAssociation(UserStore store, String associationId) {
  return store.associationId == associationId ||
      store.structure.associationMembership?.id == associationId;
}

/// The stores for which the current user can manage the ticket events.
///
/// The right comes with the user's own stores: the sellers of a store can only
/// be listed by those who manage them.
final ticketEventStoresProvider = Provider<List<UserStore>>((ref) {
  final myStores = ref.watch(myStoresProvider).value ?? [];
  return myStores.where((store) => store.canManageEvents).toList();
});

/// Provider that checks if the current user can manage ticket events
/// (create/edit ticket events) for their stores.
final canManageTicketEventsProvider = Provider<bool>(
  (ref) => ref.watch(ticketEventStoresProvider).isNotEmpty,
);

/// Whether [canManageTicketEventsProvider] still depends on a pending request:
/// the user, then their stores.
final areTicketEventRightsLoadingProvider = Provider<bool>(
  (ref) =>
      ref.watch(asyncUserProvider).isLoading ||
      ref.watch(myStoresProvider).isLoading,
);

/// Whether the current user can link a feed event to an existing ticketing
/// for the given association (requires manage-events on its MyEmpay store).
final canManageTicketEventsForAssociationProvider =
    Provider.family<bool, String?>((ref, associationId) {
      if (associationId == null) return false;
      return ref
          .watch(ticketEventStoresProvider)
          .any((store) => _storeBelongsToAssociation(store, associationId));
    });
