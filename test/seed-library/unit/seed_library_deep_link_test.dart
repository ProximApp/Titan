import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/seed-library/providers/plant_complete_provider.dart';
import 'package:titan/seed-library/router.dart';

import '../../shared/repository_test_support.dart';

final _refProvider = Provider<Ref>((ref) => ref);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('seed-library deep-link paths encode ids and route with params', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = SeedLibraryRouter(container.read(_refProvider));

    expect(
      SeedLibraryRouter.plantDetailPath('plant 1/a'),
      '/seed_library/plants/plant_detail/plant%201%2Fa',
    );
    expect(
      SeedLibraryRouter.stockPlantDetailPath('plant 1/a'),
      '/seed_library/stock/plant_detail/plant%201%2Fa',
    );
    expect(
      router.plantDetailRoute().path,
      '/seed_library/plants/plant_detail/:plantId',
    );
    expect(
      router.stockPlantDetailRoute().path,
      '/seed_library/stock/plant_detail/:plantId',
    );
  });

  test('plantByIdProvider loads the plant by id', () async {
    final scaffold = RepositoryTestScaffold();
    final plant = PlantComplete.empty().copyWith(
      id: 'plant-1',
      reference: 'BAS-0001',
      nickname: 'Basilic',
    );
    when(
      () => scaffold.repository.seedLibraryPlantsPlantIdGet(plantId: 'plant-1'),
    ).thenAnswer((_) async => chopperResponse(plant));
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);

    final loaded = await container.read(plantByIdProvider('plant-1').future);

    expect(loaded.id, 'plant-1');
    expect(loaded.reference, 'BAS-0001');
    expect(loaded.nickname, 'Basilic');
  });

  test('plantByIdProvider fails when the response is not successful', () async {
    final scaffold = RepositoryTestScaffold();
    when(
      () => scaffold.repository.seedLibraryPlantsPlantIdGet(plantId: 'missing'),
    ).thenAnswer((_) async => chopperError(404));
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);

    await expectLater(
      container.read(plantByIdProvider('missing').future),
      throwsA(isA<StateError>()),
    );
  });
}
