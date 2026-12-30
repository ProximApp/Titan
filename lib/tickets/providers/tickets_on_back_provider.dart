import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Optional callback defined by the caller when opening the ticketEvent module.
/// If set, the ticketEvent template back button will call this instead of [QR.back].
class TicketsOnBackNotifier extends Notifier<VoidCallback?> {
  @override
  VoidCallback? build() => null;

  void setOnBack(VoidCallback? onBack) {
    state = onBack;
  }

  /// Forgets [onBack], unless another callback has replaced it since.
  void forget(VoidCallback onBack) {
    if (ref.mounted && identical(state, onBack)) state = null;
  }
}

final ticketsOnBackProvider =
    NotifierProvider<TicketsOnBackNotifier, VoidCallback?>(
      TicketsOnBackNotifier.new,
    );
