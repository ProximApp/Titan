import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/loan/providers/loan_deep_link_provider.dart';
import 'package:titan/loan/router.dart';
import 'package:titan/loan/ui/pages/detail_pages/detail_loan.dart';
import 'package:titan/tools/middlewares/authenticated_middleware.dart';
import 'package:titan/tools/middlewares/deferred_middleware.dart';

import '../../generated/openapi_mock_factories.dart';
import '../../shared/repository_test_support.dart';

final _loanRouterProvider = Provider<LoanRouter>((ref) => LoanRouter(ref));

void main() {
  test('detailPath encodes the loan id', () {
    expect(LoanRouter.detailPath('loan 1'), '/loan/detail/loan%201');
  });

  test(
    'detailRoute is a top-level authenticated route with its loader',
    () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final route = container.read(_loanRouterProvider).detailRoute();

      expect(route.name, 'loan_detail');
      expect(route.path, '/loan/detail/:loanId');
      expect(route.middleware, hasLength(2));
      expect(route.middleware!.first, isA<AuthenticatedMiddleware>());
      expect(route.middleware!.last, isA<DeferredLoadingMiddleware>());

      await (route.middleware!.last as DeferredLoadingMiddleware).loader();
      expect(route.builder!(), isA<DetailLoanDeepLinkPage>());
    },
  );

  test(
    'loanByIdProvider loads the matching loan from the repository',
    () async {
      final repository = MockOpenapi();
      final container = makeRepositoryContainer(repository: repository);
      addTearDown(container.dispose);
      final loan = MockLoan.any.copyWith(id: 'loan-1', notes: 'Return Friday');
      when(() => repository.loansUsersMeGet())
          .thenAnswer((_) async => chopperListResponse<Loan>([loan]));

      final loaded = await container.read(loanByIdProvider('loan-1').future);

      expect(loaded.id, 'loan-1');
      expect(loaded.notes, 'Return Friday');
    },
  );

  test('loanByIdProvider fails when the loan is not in the list', () async {
    final repository = MockOpenapi();
    final container = makeRepositoryContainer(repository: repository);
    addTearDown(container.dispose);
    when(() => repository.loansUsersMeGet())
        .thenAnswer((_) async => chopperListResponse<Loan>(const []));

    await expectLater(
      container.read(loanByIdProvider('missing').future),
      throwsA(isA<StateError>()),
    );
  });
}
