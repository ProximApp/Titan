import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/admin/providers/assocation_list_provider.dart';
import 'package:titan/admin/providers/my_association_list_provider.dart';
import 'package:titan/advert/providers/selected_association_provider.dart';
import 'package:titan/advert/ui/components/association_item.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:titan/tools/ui/layouts/horizontal_list_view.dart';

/// The initials of the two first words, or the first letters of a single word.
String associationInitials(String associationName) {
  final name = associationName.trim();
  final words = name
      .split(RegExp(r"[ '\s]+"))
      .where((word) => word.isNotEmpty)
      .toList();
  final initials = name.characters.length > 3 && words.length >= 2
      ? words.take(2).map((word) => word.characters.first).join()
      : name.characters.take(3).string;
  return initials.toUpperCase();
}

class AssociationBar extends HookConsumerWidget {
  final bool useUserAssociations;
  final bool multipleSelect;
  final bool isNotClickable;
  const AssociationBar({
    super.key,
    required this.multipleSelect,
    required this.useUserAssociations,
    this.isNotClickable = false,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final selected = ref.watch(selectedAssociationProvider);
    final selectedId = selected.map((e) => e.id).toList();
    final selectedNotifier = ref.read(selectedAssociationProvider.notifier);
    final associationList = useUserAssociations
        ? ref.watch(asyncMyAssociationListProvider)
        : ref.watch(associationListProvider);
    return AsyncChild(
      value: associationList,
      builder: (context, userAssociations) {
        return HorizontalListView.builder(
          height: 66,
          items: userAssociations,
          itemBuilder: (context, e, i) {
            final selected = selectedId.contains(e.id);
            return AssociationItem(
              onTap: () {
                if (isNotClickable) {
                  return;
                }
                if (multipleSelect) {
                  selected
                      ? selectedNotifier.removeAssociation(e)
                      : selectedNotifier.addAssociation(e);
                } else {
                  selectedNotifier.clearAssociation();
                  if (!selected) {
                    selectedNotifier.addAssociation(e);
                  }
                }
              },
              associationId: e.id,
              name: e.name,
              avatarName: associationInitials(e.name),
              selected: selected,
            );
          },
        );
      },
    );
  }
}
