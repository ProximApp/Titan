import 'package:chopper/chopper.dart' as chopper;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:mocktail/mocktail.dart';
import 'package:titan/advert/providers/advert_list_provider.dart';
import 'package:titan/advert/providers/advert_provider.dart';
import 'package:titan/advert/providers/selected_association_provider.dart';
import 'package:titan/advert/router.dart';
import 'package:titan/generated/openapi.swagger.dart';

import '../../shared/app_scaffold.dart';
import '../../shared/image_stub.dart';

/// A notifier that reports success while its exposed snapshot is still loading.
/// The form's two `advertList.maybeWhen(...)` blocks normally see data because
/// the real notifier only answers true from a data state; this fake overrides
/// the public provider seam to exercise their empty `orElse: () {}` guards.
/// The association-bar avatar closure's `catch` is dead by construction and
/// documented in `advert_association_fallbacks_widget_test.dart`.
class _UnloadedAdvertListNotifier extends AdvertListNotifier {
  bool addCalled = false;
  bool updateCalled = false;

  @override
  AsyncValue<List<AdvertComplete>> build() => const AsyncValue.loading();

  @override
  Future<bool> addAdvert(AdvertBase advert) async {
    addCalled = true;
    return true;
  }

  @override
  Future<bool> updateAdvert(AdvertComplete advert) async {
    updateCalled = true;
    return true;
  }
}

void main() {
  late IntegrationScaffold scaffold;
  final myAssociation = Association.empty().copyWith(id: 'asso-1', name: 'BDE');

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'deep link to /advert/admin/add_edit_advert mounts the edit form pre-filled',
    (tester) async {
      final container = scaffold.makeContainer(myAssociations: [myAssociation]);
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      container
          .read(advertProvider.notifier)
          .setAdvert(
            AdvertComplete.empty().copyWith(
              id: 'a-1',
              title: 'Summer fête',
              content: 'Bring everyone',
              advertiserId: 'asso-1',
              date: DateTime(2026, 5, 1),
            ),
          );
      // The association bar auto-loads logos; a 404 falls back to the
      // placeholder asset.
      when(
        () => scaffold.repository.associationsAssociationIdLogoGet(
          associationId: any(named: 'associationId'),
        ),
      ).thenAnswer(
        (_) async => chopper.Response<List<int>>(
          http.Response('{"detail": "File does not exist"}', 404),
          [],
          error: 'File does not exist',
        ),
      );

      await scaffold.pumpApp(
        tester,
        container,
        initialPath:
            '${AdvertRouter.root}${AdvertRouter.admin}${AdvertRouter.addEditAdvert}',
        pumpAndSettle: false,
      );
      await settle(tester);

      // The form is pre-filled from the client-side advert state.
      expect(find.text('Summer fête'), findsOneWidget);
      expect(find.text('Title'), findsOneWidget);
      expect(find.text('Content'), findsOneWidget);
    },
  );

  testWidgets(
    'a successful edit with a non-data list snapshot skips the poster upload',
    (tester) async {
      final fake = _UnloadedAdvertListNotifier();
      final container = scaffold.makeContainer(
        myAssociations: [myAssociation],
        providerOverrides: [advertListProvider.overrideWith(() => fake)],
      );
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      container
          .read(advertProvider.notifier)
          .setAdvert(
            AdvertComplete.empty().copyWith(
              id: 'a-1',
              title: 'Summer fête',
              content: 'Bring everyone',
              advertiserId: 'asso-1',
              date: DateTime(2026, 5, 1),
            ),
          );
      container
          .read(selectedAssociationProvider.notifier)
          .addAssociation(myAssociation);
      when(
        () => scaffold.repository.associationsAssociationIdLogoGet(
          associationId: any(named: 'associationId'),
        ),
      ).thenAnswer(
        (_) async => chopper.Response<List<int>>(
          http.Response('{"detail": "File does not exist"}', 404),
          [],
          error: 'File does not exist',
        ),
      );

      await scaffold.pumpApp(
        tester,
        container,
        initialPath:
            '${AdvertRouter.root}${AdvertRouter.admin}${AdvertRouter.addEditAdvert}',
        pumpAndSettle: false,
      );
      await settle(tester);
      await tester.ensureVisible(find.text('Edit'));
      await settle(tester, frames: 2);
      await tester.tap(find.text('Edit'));
      await settle(tester, frames: 12);

      expect(fake.updateCalled, isTrue);
      expect(find.text('Advert edited'), findsOneWidget);
      await scaffold.drainToast(tester);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a successful create with a non-data list snapshot skips the poster upload',
    (tester) async {
      final fake = _UnloadedAdvertListNotifier();
      final container = scaffold.makeContainer(
        myAssociations: [myAssociation],
        providerOverrides: [advertListProvider.overrideWith(() => fake)],
      );
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      final png = (await tester.runAsync(solidPng))!;
      final originalPicker = ImagePickerPlatform.instance;
      addTearDown(() => ImagePickerPlatform.instance = originalPicker);
      ImagePickerPlatform.instance = StubImagePicker(next: XFile.fromData(png));
      when(
        () => scaffold.repository.associationsAssociationIdLogoGet(
          associationId: any(named: 'associationId'),
        ),
      ).thenAnswer(
        (_) async => chopper.Response<List<int>>(
          http.Response('{"detail": "File does not exist"}', 404),
          [],
          error: 'File does not exist',
        ),
      );

      await scaffold.pumpApp(
        tester,
        container,
        initialPath:
            '${AdvertRouter.root}${AdvertRouter.admin}${AdvertRouter.addEditAdvert}',
        pumpAndSettle: false,
      );
      await settle(tester);
      await tester.tap(find.text('BDE'));
      await settle(tester);
      await tester.ensureVisible(find.text('(851/315)'));
      await settle(tester, frames: 2);
      await tester.tap(find.text('(851/315)'));
      await settle(tester, frames: 6);
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Fête de fin d’année');
      await tester.enterText(fields.at(1), 'Venez nombreux');
      await scaffold.unfocus(tester);
      await tester.ensureVisible(find.text('Add'));
      await settle(tester, frames: 2);
      await tester.tap(find.text('Add'));
      await settle(tester, frames: 12);

      expect(fake.addCalled, isTrue);
      expect(find.text('Advert published'), findsOneWidget);
      await scaffold.drainToast(tester);
      expect(tester.takeException(), isNull);
    },
  );
}
