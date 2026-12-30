import 'package:collection/collection.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:titan/tools/ui/heroicons.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/admin/providers/assocation_list_provider.dart';
import 'package:titan/admin/providers/association_logo_provider.dart';
import 'package:titan/admin/providers/associations_logo_map_provider.dart';
import 'package:titan/advert/providers/advert_poster_provider.dart';
import 'package:titan/advert/providers/advert_posters_provider.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/tools/constants.dart';
import 'package:titan/tools/ui/builders/auto_loader_child.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:url_launcher/url_launcher.dart';

class AdvertCard extends HookConsumerWidget {
  final AdvertComplete advert;

  const AdvertCard({super.key, required this.advert});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isExpanded = useState(false);
    final posters = ref.watch(
      advertPostersProvider.select((advertPosters) => advertPosters[advert.id]),
    );
    final advertPostersNotifier = ref.watch(advertPostersProvider.notifier);
    final posterNotifier = ref.watch(advertPosterProvider.notifier);
    final asyncAssociationList = ref.watch(associationListProvider);
    final associationList = asyncAssociationList.when(
      data: (data) => data,
      loading: () => [],
      error: (_, _) => [],
    );
    final associationName =
        associationList
            .firstWhereOrNull((e) => e.id == advert.advertiserId)
            ?.name ??
        '';
    final associationLogo = ref.watch(
      associationLogoMapProvider.select((value) => value[advert.advertiserId]),
    );
    final associationLogoMapNotifier = ref.watch(
      associationLogoMapProvider.notifier,
    );
    final associationLogoNotifier = ref.watch(associationLogoProvider.notifier);
    return Container(
      margin: const EdgeInsets.all(10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10.0),
            child: Row(
              children: [
                Center(
                  child: AutoLoaderChild(
                    group: associationLogo,
                    notifier: associationLogoMapNotifier,
                    mapKey: advert.advertiserId,
                    loader: (associationId) => associationLogoNotifier
                        .getAssociationLogo(associationId),
                    dataBuilder: (context, data) {
                      return CircleAvatar(
                        radius: 20,
                        backgroundColor: Colors.white,
                        backgroundImage: Image(image: data.first.image).image,
                      );
                    },
                    orElseBuilder: (context, stack) => Container(
                      width: 40,
                      height: 40,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black,
                      ),
                      child: Text(
                        associationName
                            .toString()
                            .split(' ')
                            .where((s) => s.isNotEmpty)
                            .take(2)
                            .map((s) => s[0].toUpperCase())
                            .join(),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        associationName,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.black,
                        ),
                      ),
                      Text(
                        advert.date != null
                            ? _capitalizeFirst(
                                timeago.format(
                                  advert.date!,
                                  locale: 'fr_short',
                                ),
                              )
                            : '',
                        style: const TextStyle(
                          fontSize: 12,
                          color: Colors.grey,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 15),

          AspectRatio(
            aspectRatio: 851 / 315,
            child: AutoLoaderChild(
              group: posters,
              notifier: advertPostersNotifier,
              mapKey: advert.id,
              loader: (advertId) => posterNotifier.getAdvertPoster(advertId),
              loadingBuilder: (context) => Container(
                decoration: BoxDecoration(
                  color: ColorConstants.onBackground,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Center(child: HeroIcon(HeroIcons.photo, size: 50)),
              ),
              dataBuilder: (context, value) => Container(
                decoration: BoxDecoration(
                  color: ColorConstants.onBackground,
                  borderRadius: BorderRadius.circular(20),
                  image: DecorationImage(
                    image: value.first.image,
                    fit: BoxFit.cover,
                  ),
                ),
              ),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [_buildExpandableText(isExpanded)],
            ),
          ),
        ],
      ),
    );
  }

  String _capitalizeFirst(String text) {
    if (text.isEmpty) return text;
    return text[0].toUpperCase() + text.substring(1);
  }

  Widget _buildExpandableText(ValueNotifier<bool> isExpanded) {
    final title = advert.title.trim();
    final content = advert.content.trim();

    const maxLength = 100;

    // The title is always shown in full, only the content is cut.
    var end = content.characters.take(maxLength).string.length;
    // Half a link would open another page: it is left out, or kept whole when
    // there is nothing before it.
    for (final link in RegExp(r'(?<!\S)https?://\S+').allMatches(content)) {
      if (link.start < end && end < link.end) {
        end = link.start == 0 ? link.end : link.start;
      }
    }
    final isLong = end < content.length;

    final isCut = isLong && !isExpanded.value;
    final displayContent = isCut
        ? content.substring(0, end).trimRight()
        : content;

    // The words and what separates them, line breaks included.
    final words = RegExp(r'\S+|\s+')
        .allMatches(displayContent)
        .map((match) => match.group(0)!);
    final List<InlineSpan> spans = [];

    if (title.isNotEmpty) {
      spans.add(
        TextSpan(
          text: title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      );
      spans.add(const TextSpan(text: '  '));
    }

    for (final word in words) {
      final isLink = word.startsWith('https://') || word.startsWith('http://');

      if (isLink) {
        spans.add(
          TextSpan(
            text: word,
            style: const TextStyle(
              color: ColorConstants.main,
              decoration: TextDecoration.underline,
            ),
            recognizer: TapGestureRecognizer()
              ..onTap = () async {
                final uri = Uri.parse(word);
                if (await canLaunchUrl(uri)) {
                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                }
              },
          ),
        );
      } else {
        spans.add(TextSpan(text: word));
      }
    }

    // On its own, not to become a part of the link it may follow.
    if (isCut) spans.add(const TextSpan(text: '...'));

    if (isLong) {
      spans.add(const TextSpan(text: '  '));
      spans.add(
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: GestureDetector(
            onTap: () {
              isExpanded.value = !isExpanded.value;
            },
            child: Text(
              isExpanded.value ? 'voir moins' : 'voir plus',
              style: const TextStyle(
                color: Colors.grey,
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      );
    }

    return RichText(
      text: TextSpan(
        style: const TextStyle(color: Colors.black, fontSize: 14, height: 1.4),
        children: spans,
      ),
    );
  }
}
