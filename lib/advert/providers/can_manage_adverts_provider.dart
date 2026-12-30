import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/admin/providers/is_admin_provider.dart';
import 'package:titan/feed/providers/is_user_a_member_of_an_association.dart';

/// Members manage the adverts of their associations. Administrators can only
/// delete those of the others.
final canManageAdvertsProvider = Provider<bool>(
  (ref) =>
      ref.watch(isAdminProvider) ||
      ref.watch(isUserAMemberOfAnAssociationProvider),
);
