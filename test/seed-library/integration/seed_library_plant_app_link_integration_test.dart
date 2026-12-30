import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/main.dart';
import 'package:titan/seed-library/providers/species_list_provider.dart';
import 'package:titan/seed-library/router.dart';
import 'package:titan/seed-library/tools/constants.dart';
import 'package:titan/seed-library/ui/pages/plants_page/plants_page.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';

import '../../shared/app_scaffold.dart';
import '../seed_library_fixtures.dart';

final _species = SpeciesComplete.empty().copyWith(
  id: 'sp-1',
  prefix: 'BAS',
  name: 'Basilic',
  difficulty: 2,
  speciesType: SpeciesType.plantesAromatiques,
);

final _plant = PlantComplete.empty().copyWith(
  id: 'plant-1',
  reference: 'BAS-0001',
  nickname: 'Basilic du bureau',
  speciesId: 'sp-1',
  state: PlantState.rCupRE,
  propagationMethod: PropagationMethod.graine,
  nbSeedsEnvelope: 12,
  plantingDate: DateTime(2026, 1, 5),
  currentNote: 'Arrosage le lundi',
);

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'a plants app link opens the plant detail by id',
    (tester) async {
      final container = scaffold.makeContainer();
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      stubSeedLibrary(scaffold, species: [_species]);
      when(
        () => scaffold.repository.seedLibraryPlantsPlantIdGet(
          plantId: 'plant-1',
        ),
      ).thenAnswer((_) async => chopperResponse(_plant));
      container.read(syncSpeciesListProvider);
      final links = StreamController<Uri?>();
      addTearDown(links.close);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MyApp(appLinksStream: links.stream),
        ),
      );
      await settle(tester, frames: 20);
      expect(QR.currentPath, FeedRouter.root);
      expect(find.text('Aucune actualité disponible'), findsOneWidget);

      final path = SeedLibraryRouter.plantDetailPath('plant-1');
      links.add(
        Uri.parse('fr.myecl.titan.dev://seed_library/plants/plant_detail/plant-1'),
      );
      await tester.pump();
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(container.read(pathForwardingProvider).path, path);
      expect(container.read(pathForwardingProvider).preAuth, isTrue);
      expect(find.text(SeedLibraryTextConstants.plantDetail), findsOneWidget);
      expect(
        find.text('${SeedLibraryTextConstants.reference} BAS-0001'),
        findsOneWidget,
      );
      expect(
        find.text('${SeedLibraryTextConstants.species} Basilic'),
        findsOneWidget,
      );
      expect(
        find.text('${SeedLibraryTextConstants.type} Plantes aromatiques'),
        findsOneWidget,
      );
      expect(
        find.byWidgetPredicate((w) => w is Icon && w.icon == Icons.star),
        findsNWidgets(2),
      );
      expect(
        find.text(SeedLibraryTextConstants.borrowPlant),
        findsOneWidget,
      );
      expect(find.text('Aucune actualité disponible'), findsNothing);
      expect(find.byType(PlantsPage), findsNothing);
      verify(
        () => scaffold.repository.seedLibraryPlantsPlantIdGet(
          plantId: 'plant-1',
        ),
      ).called(1);
      expect(tester.takeException(), isNull);
      await scaffold.unmountApp(tester);
    },
  );
}
