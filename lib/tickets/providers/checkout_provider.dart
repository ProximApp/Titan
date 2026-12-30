import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tools/repository/repository.dart';

/// Why the backend refuses a checkout, with the details it answers.
enum CheckoutError {
  membershipRequired([
    'User does not have required membership to choose this category',
  ]),
  eventSoldOut(['Event is sold out']),
  categorySoldOut(['Category is sold out']),
  sessionSoldOut(['Session is sold out']),
  closed(['Event is closed']),
  notOpenYet(['Event is not open yet']),
  disabled([
    'Event is disabled',
    'Category is disabled',
    'Session is disabled',
  ]),
  helloAssoUnavailable(['HelloAsso is unavailable']),
  unknown([]);

  const CheckoutError(this.details);

  final List<String> details;
}

/// État de la création d'un checkout
class CheckoutCreationState {
  final bool isCreating;
  final CheckoutResponse? checkout;
  final CheckoutError? error;
  final bool isSuccess;

  const CheckoutCreationState({
    this.isCreating = false,
    this.checkout,
    this.error,
    this.isSuccess = false,
  });

  CheckoutCreationState.initial() : this();

  CheckoutCreationState copyWith({
    bool? isCreating,
    CheckoutResponse? checkout,
    CheckoutError? error,
    bool? isSuccess,
  }) {
    return CheckoutCreationState(
      isCreating: isCreating ?? this.isCreating,
      checkout: checkout ?? this.checkout,
      error: error,
      isSuccess: isSuccess ?? this.isSuccess,
    );
  }
}

class CheckoutNotifier extends Notifier<CheckoutCreationState> {
  Openapi get repository => ref.watch(repositoryProvider);

  @override
  CheckoutCreationState build() {
    return CheckoutCreationState.initial();
  }

  Future<void> createCheckout(Checkout checkout, String eventId) async {
    state = state.copyWith(
      isCreating: true,
      error: null,
      isSuccess: false,
      checkout: null,
    );

    try {
      final response = await repository.ticketsEventsEventIdCheckoutPost(
        eventId: eventId,
        body: checkout,
      );
      if (!response.isSuccessful) {
        throw Exception(response.error?.toString() ?? 'Checkout failed');
      }
      state = state.copyWith(
        isCreating: false,
        checkout: response.body!,
        isSuccess: true,
      );
    } catch (e) {
      final message = e.toString();
      state = state.copyWith(
        isCreating: false,
        error: CheckoutError.values.firstWhere(
          (error) => error.details.any(message.contains),
          orElse: () => CheckoutError.unknown,
        ),
        isSuccess: false,
      );
    }
  }

  void reset() {
    state = CheckoutCreationState.initial();
  }
}

final checkoutProvider =
    NotifierProvider<CheckoutNotifier, CheckoutCreationState>(
      CheckoutNotifier.new,
    );
