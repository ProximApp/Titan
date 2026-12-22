import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:titan/phonebook/extensions/members.dart';
import 'package:titan/phonebook/providers/association_list_provider.dart';
import 'package:titan/phonebook/providers/complete_member_provider.dart';
import 'package:titan/phonebook/providers/member_pictures_provider.dart';
import 'package:titan/phonebook/providers/profile_picture_provider.dart';
import 'package:titan/phonebook/ui/pages/member_detail_page/membership_card.dart';
import 'package:titan/phonebook/ui/phonebook.dart';
import 'package:titan/tools/ui/builders/async_child.dart';
import 'package:titan/l10n/app_localizations.dart';
import 'package:titan/tools/ui/builders/auto_loader_child.dart';

class MemberDetailPage extends HookConsumerWidget {
  const MemberDetailPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final member = ref.watch(completeMemberProvider);
    final associationList = ref.watch(associationListProvider);
    final memberPictures = ref.watch(
      memberPicturesProvider.select((value) => value[member]),
    );
    final memberPicturesNotifier = ref.watch(memberPicturesProvider.notifier);
    final profilePictureNotifier = ref.watch(profilePictureProvider.notifier);

    AppLocalizations localizeWithContext = AppLocalizations.of(context)!;

    final sortedMemberships = [...member.memberships];
    sortedMemberships.sort((a, b) => a.mandateYear.compareTo(b.mandateYear));

    return PhonebookTemplate(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 20),
              Center(
                child: Column(
                  children: [
                    AutoLoaderChild(
                      group: memberPictures,
                      notifier: memberPicturesNotifier,
                      mapKey: member,
                      loader: (ref) =>
                          profilePictureNotifier.getProfilePicture(member.id),
                      loadingBuilder: (context) => const CircleAvatar(
                        radius: 80,
                        child: CircularProgressIndicator(),
                      ),
                      dataBuilder: (context, data) => CircleAvatar(
                        radius: 80,
                        backgroundColor: Colors.white,
                        backgroundImage: Image(image: data.first.image).image,
                      ),
                    ),
                    if (member.nickname != null) ...[
                      Text(
                        member.nickname!,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        member.getName(),
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ] else
                      Text(
                        member.getName(),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    const SizedBox(height: 5),
                    // A member with no promotion has a NULL promo, and
                    // `null != 0` is true in Dart: the bare `!= 0` let it
                    // through and the `member.promo!` below threw a
                    // null-check out of build, blanking the whole page for
                    // any member without a promo.
                    if (member.promo != null && member.promo != 0)
                      Text(
                        localizeWithContext.phonebookPromotion(
                          member.promo! < 100
                              ? member.promo! + 2000
                              : member.promo!,
                        ),
                        style: const TextStyle(fontSize: 16),
                      ),
                    const SizedBox(height: 20),
                    Text(member.email, style: const TextStyle(fontSize: 16)),
                    const SizedBox(height: 5),
                    if (member.phone != null)
                      Text(member.phone!, style: const TextStyle(fontSize: 16)),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              if (member.memberships.isNotEmpty)
                Text(
                  member.memberships.length == 1
                      ? localizeWithContext.phonebookAssociation
                      : localizeWithContext.phonebookAssociations,
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
              const SizedBox(height: 10),
              AsyncChild(
                value: associationList,
                builder: (context, associations) {
                  // A membership can outlive its association (deleted
                  // server-side, or a mandate left behind). There is no card
                  // to build without the association, so the orphan is
                  // skipped: the bare `firstWhere` that used to run here
                  // threw `Bad state: No element` out of build and killed
                  // the page — the same orphan shape as the groupement
                  // lookup on the association cards.
                  final associationById = {
                    for (final association in associations)
                      association.id: association,
                  };
                  return Column(
                    children: [
                      for (final membership in sortedMemberships)
                        if (associationById.containsKey(
                          membership.associationId,
                        ))
                          MembershipCard(
                            association:
                                associationById[membership.associationId]!,
                            membership: membership,
                          ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
