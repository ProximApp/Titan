import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/raffle/providers/raffle_by_id_provider.dart';
import 'package:titan/raffle/router.dart';
import 'package:titan/tools/repository/repository.dart';

import '../../shared/mock_openapi.dart';

void main() {
  test('raffle detail path encodes the id under the module root', () {
    expect(RaffleRouter.detailPath('r 1'), '/tombola/detail/r%201');
  });

  test('raffle by-id loader returns the matching raffle', () async {
    final repository = MockOpenapi();
    final raffle = RaffleComplete.empty().copyWith(
      id: 'r-1',
      name: 'Gala',
      status: RaffleStatusType.open,
    );
    when(() => repository.tombolaRafflesGet())
        .thenAnswer((_) async => repository.ok([raffle]));
    final container = ProviderContainer(
      overrides: [repositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final result = await container.read(raffleByIdProvider('r-1').future);

    expect(result.id, 'r-1');
    expect(result.name, 'Gala');
  });

  test('raffle by-id loader fails when the raffle is missing', () async {
    final repository = MockOpenapi();
    when(() => repository.tombolaRafflesGet())
        .thenAnswer((_) async => repository.ok(<RaffleComplete>[]));
    final container = ProviderContainer(
      overrides: [repositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(raffleByIdProvider('missing').future),
      throwsA(isA<StateError>()),
    );
  });
}
