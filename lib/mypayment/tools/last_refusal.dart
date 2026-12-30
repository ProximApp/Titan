import 'package:chopper/chopper.dart';

/// Keeps why the backend refused the last request of a list notifier, which
/// only answers whether it succeeded.
mixin LastRefusal {
  String? _lastRefusal;

  bool wasRefusedFor(String detail) => _lastRefusal?.contains(detail) ?? false;

  /// To call before each action: a list which is not loaded refuses it without
  /// sending any request.
  void forgetRefusal() => _lastRefusal = null;

  Future<Response<T>> keepRefusal<T>(Future<Response<T>> request) async {
    final response = await request;
    if (!response.isSuccessful) _lastRefusal = response.error?.toString();
    return response;
  }
}
