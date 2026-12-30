import 'package:material_ui/material_ui.dart';
import 'package:titan/tools/ui/heroicons.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/tools/ui/widgets/align_left_text.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/vote/providers/list_logo_provider.dart';
import 'package:titan/vote/providers/list_logos_provider.dart';
import 'package:titan/vote/providers/list_provider.dart';
import 'package:titan/vote/providers/vote_by_id_provider.dart';
import 'package:titan/vote/ui/components/member_card.dart';
import 'package:titan/vote/ui/pages/admin_page/list_card.dart';
import 'package:titan/vote/ui/vote.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:qlevar_router/qlevar_router.dart';

class DetailPage extends HookConsumerWidget {
  const DetailPage({super.key, this.listOverride});

  final ListReturn? listOverride;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listLogos = ref.watch(listLogosProvider);
    final ListReturn list = listOverride ?? ref.watch(listProvider);
    final listLogosNotifier = ref.watch(listLogosProvider.notifier);
    final logoNotifier = ref.watch(listLogoProvider.notifier);
    return VoteTemplate(
      child: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(30.0),
              child: Column(
                children: [
                  const SizedBox(height: 80),
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(20),
                      color: Colors.grey.shade50,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withValues(alpha: 0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 10),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        const SizedBox(height: 50),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 30.0),
                          alignment: Alignment.center,
                          width: double.infinity,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              const SizedBox(height: 30),
                              if (listLogos[list.id] == null)
                                const SizedBox.shrink()
                              else
                                SizedBox(
                                  height: 140,
                                  width: 140,
                                  child: AsyncChild(
                                    value: listLogos[list.id]!,
                                    builder: (context, data) {
                                      if (data.isEmpty) {
                                        logoNotifier.getLogo(list.id).then((
                                          value,
                                        ) {
                                          listLogosNotifier.setTData(
                                            list.id,
                                            AsyncData([value]),
                                          );
                                        });
                                        return const HeroIcon(
                                          HeroIcons.userCircle,
                                          size: 40,
                                        );
                                      }
                                      return Container(
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: Colors.grey.shade50,
                                          image: DecorationImage(
                                            image: data.first.image,
                                            fit: BoxFit.cover,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.grey.withValues(
                                                alpha: 0.2,
                                              ),
                                              blurRadius: 10,
                                              spreadRadius: 5,
                                              offset: const Offset(0, 5),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                    errorBuilder: (error, stack) =>
                                        const Center(
                                          child: HeroIcon(
                                            HeroIcons.exclamationCircle,
                                            size: 40,
                                          ),
                                        ),
                                  ),
                                ),
                              const SizedBox(height: 20),
                              Text(
                                list.section.name,
                                style: const TextStyle(
                                  fontSize: 25,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              AlignLeftText(
                                list.description,
                                padding: const EdgeInsets.only(
                                  top: 15,
                                  bottom: 20,
                                ),
                              ),
                            ],
                          ),
                        ),
                        list.members.isNotEmpty
                            ? SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                child: Wrap(
                                  children: list.members
                                      .map(
                                        // Dark to the suite by construction:
                                        // this page mounts the card without
                                        // `isAdmin`, and the card only wires
                                        // these callbacks to buttons inside
                                        // its sheet, which that flag gates.
                                        // A read-only view offers no edit, so
                                        // neither closure can ever be called —
                                        // the admin detail deep-link test pins
                                        // that by finding no Edit/Delete.
                                        (e) => MemberCard(
                                          member: e,
                                          onEdit: () {},
                                          onDelete: () {},
                                        ),
                                      )
                                      .toList(),
                                ),
                              )
                            : const SizedBox(),
                        const SizedBox(height: 20),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 30.0),
                          child: Text(
                            list.program ?? "",
                            style: const TextStyle(fontSize: 15),
                          ),
                        ),
                        if (list.program?.trim().isNotEmpty ?? false)
                          const SizedBox(height: 20),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20.0),
              child: Center(
                // Same as the member cards above: no `isAdmin`, so the sheet
                // that would call these two never opens.
                child: ListCard(
                  list: list,
                  onDelete: () async {},
                  onEdit: () {},
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class VoteDetailDeepLinkPage extends HookConsumerWidget {
  const VoteDetailDeepLinkPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final voteId = QR.params['voteId']?.toString() ?? '';
    final listAsync = ref.watch(voteByIdProvider(voteId));
    return listAsync.when(
      data: (list) => DetailPage(listOverride: list),
      loading: () =>
          const VoteTemplate(child: Center(child: CircularProgressIndicator())),
      error: (error, stack) => VoteTemplate(
        child: Center(child: Text(AppLocalizations.of(context)!.othersError)),
      ),
    );
  }
}
