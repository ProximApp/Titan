import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/advert/providers/advert_provider.dart';
import 'package:titan/advert/ui/pages/advert.dart';
import 'package:titan/advert/ui/pages/main_page/advert_card.dart';

class AdvertDetailPage extends ConsumerWidget {
  const AdvertDetailPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advert = ref.watch(advertProvider);
    return AdvertTemplate(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            AdvertCard(advert: advert),
            const SizedBox(height: 80),
          ],
        ),
      ),
    );
  }
}
