import 'package:chopper/chopper.dart';

/// Keeps why the backend refused the last request of a list notifier, which
/// only answers whether it succeeded.
mixin LastRefusal {
  String? _lastRefusal;

  bool wasRefusedFor(String detail) => _lastRefusal?.contains(detail) ?? false;

  Future<Response<T>> keepRefusal<T>(Future<Response<T>> request) async {
    _lastRefusal = null;
    final response = await request;
    if (!response.isSuccessful) _lastRefusal = response.error?.toString();
    return response;
  }
}
