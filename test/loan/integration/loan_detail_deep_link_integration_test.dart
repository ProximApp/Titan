import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/loan/router.dart';
import 'package:titan/loan/ui/pages/main_page/main_page.dart';

import '../../shared/app_scaffold.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'deep link to /loan/detail/<id> loads that loan without the list page',
    (tester) async {
      final container = scaffold.makeContainer();
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      when(() => scaffold.repository.loansUsersMeGet()).thenAnswer(
        (_) async => chopperListResponse([
          Loan.empty().copyWith(
            id: 'loan-1',
            notes: 'Return before Friday',
            borrower: CoreUserSimple.empty().copyWith(
              id: 'user-1',
              firstname: 'Jane',
              name: 'Doe',
            ),
            loaner: Loaner.empty().copyWith(id: 'loaner-1', name: 'Robotics'),
          ),
          Loan.empty().copyWith(
            id: 'loan-2',
            notes: 'Other loan',
            borrower: CoreUserSimple.empty().copyWith(
              id: 'user-2',
              firstname: 'John',
              name: 'Smith',
            ),
          ),
        ]),
      );

      await scaffold.pumpApp(
        tester,
        container,
        initialPath: LoanRouter.detailPath('loan-1'),
        pumpAndSettle: false,
      );
      await settle(tester);

      expect(find.text('Jane Doe'), findsWidgets);
      expect(find.text('Robotics'), findsWidgets);
      expect(find.textContaining('Return before Friday'), findsOneWidget);
      expect(find.textContaining('Other loan'), findsNothing);
      expect(find.byType(LoanMainPage), findsNothing);
      verify(() => scaffold.repository.loansUsersMeGet()).called(1);
      verifyNever(() => scaffold.repository.loansUsersMeLoanersGet());
    },
  );

  testWidgets('deep link to /loan/detail/<missing> shows the error state', (
    tester,
  ) async {
    final container = scaffold.makeContainer(retry: (count, error) => null);
    addTearDown(container.dispose);
    scaffold.setWideSurface(tester);
    when(() => scaffold.repository.loansUsersMeGet())
        .thenAnswer((_) async => chopperListResponse(<Loan>[]));

    final path = LoanRouter.detailPath('missing');
    await scaffold.pumpApp(
      tester,
      container,
      initialPath: path,
      pumpAndSettle: false,
    );
    await settle(tester);

    expect(QR.currentPath, path);
    expect(find.text('An error occurred'), findsOneWidget);
    expect(find.byType(LoanMainPage), findsNothing);
    verify(() => scaffold.repository.loansUsersMeGet()).called(1);
    verifyNever(() => scaffold.repository.loansUsersMeLoanersGet());
    expect(tester.takeException(), isNull);
  });
}
