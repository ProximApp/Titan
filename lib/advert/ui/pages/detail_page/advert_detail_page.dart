import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/advert/providers/advert_by_id_provider.dart';
import 'package:titan/advert/ui/pages/advert.dart';
import 'package:titan/advert/ui/pages/main_page/advert_card.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/tools/ui/builders/async_child.dart';

class AdvertDetailPage extends HookConsumerWidget {
  const AdvertDetailPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final advertId = QR.params['advertId']?.toString() ?? '';
    final advert = ref.watch(advertByIdProvider(advertId));

    return AdvertTemplate(
      child: AsyncChild(
        value: advert,
        errorBuilder: (error, stack) =>
            Center(child: Text(AppLocalizations.of(context)!.advertNotFound)),
        builder: (context, advert) => SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: AdvertCard(advert: advert),
        ),
      ),
    );
  }
}
