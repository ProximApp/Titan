import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/tools/repository/repository.dart';

final associationByIdProvider =
    FutureProvider.family<AssociationComplete, String>((ref, id) async {
      final response = await ref
          .watch(repositoryProvider)
          .phonebookAssociationsGet();
      if (!response.isSuccessful || response.body == null) {
        throw StateError('Could not load association $id');
      }
      for (final association in response.body!) {
        if (association.id == id) return association;
      }
      throw StateError('Association $id not found');
    });

final memberByIdProvider = FutureProvider.family<MemberComplete, String>((
  ref,
  id,
) async {
  final response = await ref
      .watch(repositoryProvider)
      .phonebookMemberUserIdGet(userId: id);
  if (!response.isSuccessful || response.body == null) {
    throw StateError('Could not load member $id');
  }
  return response.body!;
});
