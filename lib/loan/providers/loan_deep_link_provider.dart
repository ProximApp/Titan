import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/tools/repository/repository.dart';

final loanByIdProvider = FutureProvider.autoDispose.family<Loan, String>((
  ref,
  loanId,
) async {
  final repository = ref.watch(repositoryProvider);
  final response = await repository.loansUsersMeGet();
  if (!response.isSuccessful) {
    throw response.error ?? StateError('Failed to load loans');
  }
  final loans = response.body ?? const <Loan>[];
  for (final loan in loans) {
    if (loan.id == loanId) return loan;
  }
  throw StateError('Loan $loanId not found');
});
