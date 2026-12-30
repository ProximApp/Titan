import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/phonebook/providers/phonebook_deep_link_providers.dart';
import 'package:titan/phonebook/router.dart';

import '../../shared/repository_test_support.dart';

final _refProvider = Provider<Ref>((ref) => ref);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('phonebook deep-link paths encode ids and route with params', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final router = PhonebookRouter(container.read(_refProvider));

    expect(
      PhonebookRouter.associationDetailPath('a 1/b'),
      '/phonebook/association_detail/a%201%2Fb',
    );
    expect(
      PhonebookRouter.memberDetailPath('u 1/b'),
      '/phonebook/member_detail/u%201%2Fb',
    );
    expect(
      router.associationDetailRoute().path,
      '/phonebook/association_detail/:associationId',
    );
    expect(
      router.memberDetailRoute().path,
      '/phonebook/member_detail/:memberId',
    );
  });

  test('associationByIdProvider loads the matching association', () async {
    final scaffold = RepositoryTestScaffold();
    when(() => scaffold.repository.phonebookAssociationsGet()).thenAnswer(
      (_) async => chopperListResponse([
        AssociationComplete.empty().copyWith(id: 'a-1', name: 'Robot Club'),
        AssociationComplete.empty().copyWith(id: 'a-2', name: 'Other'),
      ]),
    );
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);

    final association = await container.read(
      associationByIdProvider('a-1').future,
    );

    expect(association.id, 'a-1');
    expect(association.name, 'Robot Club');
  });

  test('associationByIdProvider fails for an unknown id', () async {
    final scaffold = RepositoryTestScaffold();
    when(() => scaffold.repository.phonebookAssociationsGet()).thenAnswer(
      (_) async => chopperListResponse([
        AssociationComplete.empty().copyWith(id: 'a-1', name: 'Robot Club'),
      ]),
    );
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);

    await expectLater(
      container.read(associationByIdProvider('missing').future),
      throwsA(isA<StateError>()),
    );
  });

  test('memberByIdProvider loads the member by id', () async {
    final scaffold = RepositoryTestScaffold();
    final member = MemberComplete.empty().copyWith(
      id: 'u-1',
      nickname: 'Bolt',
      email: 'u-1@myem.fr',
    );
    when(() => scaffold.repository.phonebookMemberUserIdGet(userId: 'u-1'))
        .thenAnswer((_) async => chopperResponse(member));
    final container = scaffold.makeContainer();
    addTearDown(container.dispose);

    final loaded = await container.read(memberByIdProvider('u-1').future);

    expect(loaded.id, 'u-1');
    expect(loaded.nickname, 'Bolt');
  });

  test(
    'memberByIdProvider fails when the response is not successful',
    () async {
      final scaffold = RepositoryTestScaffold();
      when(
        () => scaffold.repository.phonebookMemberUserIdGet(userId: 'missing'),
      ).thenAnswer((_) async => chopperError(404));
      final container = scaffold.makeContainer();
      addTearDown(container.dispose);

      await expectLater(
        container.read(memberByIdProvider('missing').future),
        throwsA(isA<StateError>()),
      );
    },
  );
}
