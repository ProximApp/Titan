import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/tools/ui/builders/auto_loader_child.dart';
import 'package:titan/vote/providers/list_logo_provider.dart';
import 'package:titan/vote/providers/list_logos_provider.dart';

class ListLogo extends HookConsumerWidget {
  final ListReturn list;
  const ListLogo(this.list, {super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listLogos = ref.watch(
      listLogosProvider.select((value) => value[list.id]),
    );
    final listLogosNotifier = ref.read(listLogosProvider.notifier);
    final logoNotifier = ref.read(listLogoProvider.notifier);
    return AutoLoaderChild(
      group: listLogos,
      notifier: listLogosNotifier,
      mapKey: list.id,
      loader: (listId) => logoNotifier.getLogo(list.id),
      // An empty logo group has no first image: `logo.first` threw
      // `Bad state: No element`. The circle keeps its size so the list row
      // does not jump while the logo reloads.
      dataBuilder: (context, logo) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          image: logo.isEmpty
              ? null
              : DecorationImage(image: logo.first.image, fit: BoxFit.cover),
        ),
      ),
    );
  }
}
