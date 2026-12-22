import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/tools/providers/rendered_path_provider.dart';
import 'package:titan/feed/providers/news_list_provider.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/tools/ui/widgets/top_bar.dart';

class FeedTemplate extends ConsumerWidget {
  final Widget child;
  const FeedTemplate({super.key, required this.child});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      color: ColorConstants.background,
      child: SafeArea(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.start,
          children: [
            TopBar(
              root: FeedRouter.root,
              onBack: () {
                if (ref.read(renderedPathProvider) ==
                    FeedRouter.root + FeedRouter.eventHandling) {
                  ref.read(newsListProvider.notifier).loadNewsList();
                }
                QR.back();
              },
            ),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}
