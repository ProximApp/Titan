import 'package:chopper/chopper.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/tools/exception.dart';

abstract class ListNotifierAPI<T> extends Notifier<AsyncValue<List<T>>> {
  @override
  AsyncValue<List<T>> build() {
    return const AsyncLoading();
  }

  Future<E> errorWrapper<E>(
    Future<E> Function() f,
    E Function(Object) errorResponse,
  ) async {
    try {
      return await f();
    } catch (e) {
      if (e is AppException && e.type == ErrorType.tokenExpire) {
        rethrow;
      } else {
        return errorResponse(e);
      }
    }
  }

  /// With [keepPrevious], a failure leaves the list already loaded in place.
  Future<AsyncValue<List<T>>> loadList(
    Future<Response<List<T>>> Function() f, {
    bool keepPrevious = false,
  }) async {
    return errorWrapper<AsyncValue<List<T>>>(
      () async {
        final response = await f();
        final data = response.body;
        if (response.isSuccessful && data != null) {
          final next = AsyncValue.data(data);
          if (ref.mounted) {
            state = next;
          }
          return next;
        } else {
          throw response.error!;
        }
      },
      (error) {
        if (ref.mounted && !(keepPrevious && state.hasValue)) {
          state = AsyncValue.error(error, StackTrace.current);
        }
        return AsyncValue.error(error, StackTrace.current);
      },
    );
  }

  Future<AsyncValue<List<T>>> loadFromList(List<T>? listT) async {
    if (listT == null) {
      return state = const AsyncValue.data([]);
    }
    return state = AsyncValue.data(listT);
  }

  Future<bool> handleState(
    Future<bool> Function(List<T> d) f,
    String errorMessage,
  ) async {
    return state.when(
      data: (d) => errorWrapper(() async {
        return await f(d);
      }, (p0) => false),
      error: (error, s) {
        if (error is AppException && error.type == ErrorType.tokenExpire) {
          throw error;
        } else {
          state = AsyncValue.error(error, s);
          return false;
        }
      },
      loading: () {
        state = AsyncValue.error(errorMessage, StackTrace.empty);
        return false;
      },
    );
  }

  Future<bool> add<E>(Future<Response<T>> Function() f, E t) async {
    return handleState((d) async {
      final response = await f();
      final data = response.body;
      if (response.isSuccessful && data != null) {
        state = AsyncValue.data([...d, data]);
        return true;
      } else {
        throw response.error!;
      }
    }, "Cannot add while loading");
  }

  Future<bool> localAdd<E>(T t) async {
    return handleState((d) async {
      state = AsyncValue.data([...d, t]);
      return true;
    }, "Cannot add while loading");
  }

  Future<bool> addAll<E>(
    Future<Response<List<T>>> Function(List<E> listT) f,
    List<E> listT,
  ) async {
    return handleState((d) async {
      final response = await f(listT);
      final data = response.body;
      if (response.isSuccessful && data != null) {
        state = AsyncValue.data([...d, ...data]);
        return true;
      } else {
        throw response.error!;
      }
    }, "Cannot addAll while loading");
  }

  Future<bool> update(
    Future<Response<dynamic>> Function() f,
    String Function(T t) getKey,
    T t,
  ) async {
    return handleState((d) async {
      final response = await f();
      if (response.isSuccessful) {
        final newList = [...d];
        newList[newList.indexWhere((e) => getKey(e) == getKey(t))] = t;
        state = AsyncValue.data(newList);
        return true;
      } else {
        throw response.error!;
      }
    }, "Cannot update while loading");
  }

  Future<bool> localUpdate(String Function(T t) getKey, T t) async {
    return handleState((d) async {
      final newList = [...d];
      newList[newList.indexWhere((e) => getKey(e) == getKey(t))] = t;
      state = AsyncValue.data(newList);
      return true;
    }, "Cannot update while loading");
  }

  Future<bool> delete(
    Future<Response<dynamic>> Function() f,
    String Function(T t) getKey,
    String key,
  ) async {
    return handleState((d) async {
      final response = await f();
      if (response.isSuccessful) {
        state = AsyncValue.data(d.where((e) => getKey(e) != key).toList());
        return true;
      } else {
        throw response.error!;
      }
    }, "Cannot delete while loading");
  }

  Future<bool> localDelete(String Function(T t) getKey, String key) async {
    return handleState((d) async {
      state = AsyncValue.data(d.where((e) => getKey(e) != key).toList());
      return true;
    }, "Cannot delete while loading");
  }
}
