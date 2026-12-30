import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:titan/ph/providers/is_ph_admin_provider.dart';
import 'package:titan/ph/providers/ph_provider.dart';
import 'package:titan/ph/router.dart';

import '../../shared/repository_test_support.dart';
import '../ph_fixtures.dart';

void main() {
  test('viewPhPath builds the encoded paper deep link', () {
    expect(PhRouter.viewPhPath('p1'), '/ph/past_ph_selection/view_ph/p1');
    expect(
      PhRouter.viewPhPath('paper with space'),
      '/ph/past_ph_selection/view_ph/paper%20with%20space',
    );
  });

  test('paperByIdProvider loads a public paper by id', () async {
    final repository = MockOpenapi();
    when(() => repository.phGet()).thenAnswer(
      (_) async => chopperListResponse([
        paperFixture('p1', 'Journal 1', 2026),
        paperFixture('p2', 'Journal 2', 2025),
      ]),
    );
    final container = makeRepositoryContainer(
      repository: repository,
      overrides: [isPhAdminProvider.overrideWithValue(false)],
    );
    addTearDown(container.dispose);

    final paper = await container.read(paperByIdProvider('p2').future);

    expect(paper.id, 'p2');
    expect(paper.name, 'Journal 2');
    verify(() => repository.phGet()).called(1);
  });

  test('paperByIdProvider uses the admin list for an admin', () async {
    final repository = MockOpenapi();
    when(() => repository.phAdminGet()).thenAnswer(
      (_) async =>
          chopperListResponse([paperFixture('draft', 'Draft journal', 2026)]),
    );
    final container = makeRepositoryContainer(
      repository: repository,
      overrides: [isPhAdminProvider.overrideWithValue(true)],
    );
    addTearDown(container.dispose);

    final paper = await container.read(paperByIdProvider('draft').future);

    expect(paper.id, 'draft');
    verify(() => repository.phAdminGet()).called(1);
  });

  test('paperByIdProvider fails when the paper is missing', () async {
    final repository = MockOpenapi();
    when(() => repository.phGet()).thenAnswer(
      (_) async => chopperListResponse([paperFixture('p1', 'Journal 1', 2026)]),
    );
    final container = makeRepositoryContainer(
      repository: repository,
      overrides: [isPhAdminProvider.overrideWithValue(false)],
    );
    addTearDown(container.dispose);

    await expectLater(
      container.read(paperByIdProvider('missing').future),
      throwsA(isA<StateError>()),
    );
  });
}
