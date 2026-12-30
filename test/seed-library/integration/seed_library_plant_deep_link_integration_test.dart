import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/seed-library/providers/species_list_provider.dart';
import 'package:titan/seed-library/router.dart';
import 'package:titan/seed-library/tools/constants.dart';
import 'package:titan/seed-library/ui/pages/plants_page/plants_page.dart';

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
    'deep link to /seed_library/plants/plant_detail/<id> loads the plant by id',
    (tester) async {
      final container = scaffold.makeContainer();
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      stubSeedLibrary(scaffold, species: [_species]);
      when(
        () =>
            scaffold.repository.seedLibraryPlantsPlantIdGet(plantId: 'plant-1'),
      ).thenAnswer((_) async => chopperResponse(_plant));
      container.read(syncSpeciesListProvider);

      final path = SeedLibraryRouter.plantDetailPath('plant-1');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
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
      expect(find.text(SeedLibraryTextConstants.borrowPlant), findsOneWidget);
      expect(find.byType(PlantsPage), findsNothing);
      verify(
        () =>
            scaffold.repository.seedLibraryPlantsPlantIdGet(plantId: 'plant-1'),
      ).called(1);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'deep link to /seed_library/plants/plant_detail/<missing> shows the error state',
    (tester) async {
      final container = scaffold.makeContainer(retry: (count, error) => null);
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      when(
        () =>
            scaffold.repository.seedLibraryPlantsPlantIdGet(plantId: 'missing'),
      ).thenAnswer((_) async => chopperError<PlantComplete>(404));

      final path = SeedLibraryRouter.plantDetailPath('missing');
      await scaffold.pumpApp(
        tester,
        container,
        initialPath: path,
        pumpAndSettle: false,
      );
      await settle(tester, frames: 24);

      expect(QR.currentPath, path);
      expect(find.text('No plants available'), findsOneWidget);
      expect(find.text(SeedLibraryTextConstants.plantDetail), findsNothing);
      expect(find.byType(PlantsPage), findsNothing);
      verify(
        () =>
            scaffold.repository.seedLibraryPlantsPlantIdGet(plantId: 'missing'),
      ).called(1);
      expect(tester.takeException(), isNull);
    },
  );
}
