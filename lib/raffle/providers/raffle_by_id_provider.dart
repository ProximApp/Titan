import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tools/repository/repository.dart';

final raffleByIdProvider = FutureProvider.family<RaffleComplete, String>((
  ref,
  raffleId,
) async {
  if (raffleId.isEmpty) {
    throw StateError('Missing raffle id');
  }
  final repository = ref.watch(repositoryProvider);
  final response = await repository.tombolaRafflesGet();
  final raffles = response.body ?? const <RaffleComplete>[];
  for (final raffle in raffles) {
    if (raffle.id == raffleId) return raffle;
  }
  throw StateError('Raffle not found: $raffleId');
});
