import 'dart:async';

import 'package:jwt_decoder/jwt_decoder.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/auth/providers/is_connected_provider.dart';
import 'package:titan/auth/repository/auth_repository.dart';
import 'package:titan/tools/cache/cache_manager.dart';
import 'package:titan/generated/openapi.models.swagger.dart' as models;

final authTokenProvider =
    NotifierProvider<OpenIdTokenProvider, AsyncValue<models.TokenResponse>>(
      OpenIdTokenProvider.new,
    );

class IsLoggedInProvider extends Notifier<bool> {
  @override
  bool build() {
    final isConnected = ref.watch(isConnectedProvider);
    final authToken = ref.watch(authTokenProvider);
    final isCaching = ref.watch(isCachingProvider);

    // The state is what `build` returns, so it must not be assigned here: the
    // returned value would immediately overwrite it.
    if (isConnected) {
      return _isValid(authToken);
    }

    return isCaching;
  }

  bool _isValid(AsyncValue<models.TokenResponse> token) => token.maybeWhen(
    data: (tokens) {
      try {
        return !JwtDecoder.isExpired(tokens.accessToken);
      } catch (_) {
        return false;
      }
    },
    orElse: () => false,
  );
}

class IsCachingProvider extends Notifier<bool> {
  @override
  bool build() {
    final isConnected = ref.watch(isConnectedProvider);
    CacheManager().readCache("id").then((value) {
      if (ref.mounted) set(!isConnected && value != "");
    });
    return false;
  }

  void set(bool b) {
    state = b;
  }
}

final isCachingProvider = NotifierProvider<IsCachingProvider, bool>(
  IsCachingProvider.new,
);

final isLoggedInProvider = NotifierProvider<IsLoggedInProvider, bool>(
  IsLoggedInProvider.new,
);

final loadingProvider = FutureProvider<bool>((ref) {
  final isCaching = ref.watch(isCachingProvider);
  return isCaching ||
      ref
          .watch(authTokenProvider)
          .when(
            data: (tokens) => ref.watch(isLoggedInProvider),
            error: (e, s) => false,
            loading: () => true,
          );
});

final idProvider = FutureProvider<String>((ref) {
  final cacheManager = CacheManager();
  return ref
      .watch(authTokenProvider)
      .when(
        data: (tokens) {
          final id = JwtDecoder.decode(tokens.accessToken)["sub"];
          cacheManager.writeCache("id", id);
          return id;
        },
        error: (e, s) => "",
        loading: () => cacheManager.readCache("id"),
      );
});

final tokenProvider = Provider((ref) {
  return ref
      .watch(authTokenProvider)
      .maybeWhen(data: (tokens) => tokens.accessToken, orElse: () => "");
});

class OpenIdTokenProvider extends Notifier<AsyncValue<models.TokenResponse>> {
  AuthRepository get userRepository => ref.read(authRepositoryProvider);

  @override
  AsyncValue<models.TokenResponse> build() {
    getTokenFromStorage();
    return const AsyncValue.loading();
  }

  Future<void> getTokenFromRequest() async {
    state = const AsyncValue.loading();
    try {
      final tokenResponse = await userRepository.getTokenFromRequest();
      if (!ref.mounted) return;
      if (tokenResponse.accessToken.isNotEmpty) {
        state = AsyncValue.data(tokenResponse);
      } else {
        state = const AsyncValue.error("Error", StackTrace.empty);
      }
    } catch (e, s) {
      if (ref.mounted) state = AsyncValue.error(e, s);
    }
  }

  Future<void> getTokenFromStorage() async {
    state = const AsyncValue.loading();
    try {
      final tokenResponse = await userRepository.getTokenFromStorage();
      if (!ref.mounted) return;
      if (tokenResponse.accessToken.isNotEmpty) {
        state = AsyncValue.data(tokenResponse);
      } else {
        state = const AsyncValue.error("Error", StackTrace.empty);
      }
    } catch (e, s) {
      if (ref.mounted) state = AsyncValue.error(e, s);
    }
  }

  /// Reads the stored session again after a network outage. Answers false when
  /// it could not be renewed yet but is still worth another try.
  Future<bool> restoreSession() async {
    await getTokenFromStorage();
    if (!ref.mounted || !state.hasError) return true;
    return !await userRepository.hasStoredToken();
  }

  Future<String> refreshAccessToken() async {
    try {
      final tokenResponse = await userRepository.refreshToken();
      if (tokenResponse.accessToken.isEmpty) {
        throw Exception('Received an empty access token');
      }
      if (ref.mounted) state = AsyncValue.data(tokenResponse);
      return tokenResponse.accessToken;
    } catch (e, s) {
      if (ref.mounted) state = AsyncValue.error(e, s);
      rethrow;
    }
  }

  Future<void> deleteToken() async {
    await userRepository.deleteToken();
    state = const AsyncValue.error('Logged out', StackTrace.empty);
  }
}
