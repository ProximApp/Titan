import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tools/repository/repository.dart';

final voteByIdProvider = FutureProvider.family<ListReturn, String>((
  ref,
  voteId,
) async {
  if (voteId.isEmpty) {
    throw StateError('Missing vote id');
  }
  final repository = ref.watch(repositoryProvider);
  final response = await repository.campaignListsGet();
  final lists = response.body ?? const <ListReturn>[];
  for (final list in lists) {
    if (list.id == voteId) return list;
  }
  throw StateError('Vote not found: $voteId');
});
