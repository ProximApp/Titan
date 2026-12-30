import 'package:chopper/chopper.dart' show Response;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/mypayment/adapters/store_adapter.dart';
import 'package:titan/mypayment/tools/last_refusal.dart';
import 'package:titan/tools/providers/list_notifier_api.dart';
import 'package:titan/tools/repository/repository.dart';

/// Why the backend refuses to save or delete a store.
enum StoreRefusal { nameTaken, associationTaken, hasHistory }

class StoreListNotifier extends ListNotifierAPI<UserStore> with LastRefusal {
  Openapi get repository => ref.watch(repositoryProvider);

  @override
  AsyncValue<List<UserStore>> build() {
    getStores();
    return const AsyncValue.loading();
  }

  Future<AsyncValue<List<UserStore>>> getStores() async {
    return await loadList(repository.mypaymentUsersMeStoresGet);
  }

  Future<bool> createStore(Structure structure, UserStore store) async {
    forgetRefusal();
    return await add(() async {
      final response = await keepRefusal(
        repository.mypaymentStructuresStructureIdStoresPost(
          structureId: structure.id,
          body: StoreBase(name: store.name, associationId: store.associationId),
        ),
      );
      return Response(
        response.base,
        response.body?.toUserStore(),
        error: response.error,
      );
    }, store);
  }

  /// Why the last request was refused, if the reason is a known one.
  StoreRefusal? get lastRefusal {
    if (wasRefusedFor('Store with this name already exists')) {
      return StoreRefusal.nameTaken;
    }
    if (wasRefusedFor('Store for this association already exists')) {
      return StoreRefusal.associationTaken;
    }
    if (wasRefusedFor('Store has items in history')) {
      return StoreRefusal.hasHistory;
    }
    return null;
  }

  Future<bool> updateStore(UserStore store) async {
    forgetRefusal();
    return await update(
      () => keepRefusal(
        repository.mypaymentStoresStoreIdPatch(
          storeId: store.id,
          body: StoreUpdate(
            name: store.name,
            associationId: store.associationId,
          ),
        ),
      ),
      (store) => store.id,
      store,
    );
  }

  Future<bool> deleteStore(UserStore store) async {
    forgetRefusal();
    return await delete(
      () => keepRefusal(
        repository.mypaymentStoresStoreIdDelete(storeId: store.id),
      ),
      (store) => store.id,
      store.id,
    );
  }
}

final storeListProvider =
    NotifierProvider<StoreListNotifier, AsyncValue<List<UserStore>>>(
      StoreListNotifier.new,
    );
