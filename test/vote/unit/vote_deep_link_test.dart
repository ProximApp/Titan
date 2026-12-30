import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tools/repository/repository.dart';
import 'package:titan/vote/providers/vote_by_id_provider.dart';
import 'package:titan/vote/router.dart';

import '../../shared/mock_openapi.dart';

void main() {
  test('vote detail path encodes the id under the module root', () {
    expect(VoteRouter.detailPath('list 1'), '/vote/detail/list%201');
  });

  test('vote by-id loader returns the matching list', () async {
    final repository = MockOpenapi();
    final list = ListReturn.empty().copyWith(id: 'list-1', name: 'Race List');
    when(() => repository.campaignListsGet())
        .thenAnswer((_) async => repository.ok([list]));
    final container = ProviderContainer(
      overrides: [repositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    final result = await container.read(voteByIdProvider('list-1').future);

    expect(result.id, 'list-1');
    expect(result.name, 'Race List');
  });

  test('vote by-id loader fails when the list is missing', () async {
    final repository = MockOpenapi();
    when(() => repository.campaignListsGet())
        .thenAnswer((_) async => repository.ok(<ListReturn>[]));
    final container = ProviderContainer(
      overrides: [repositoryProvider.overrideWithValue(repository)],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(voteByIdProvider('missing').future),
      throwsA(isA<StateError>()),
    );
  });
}
