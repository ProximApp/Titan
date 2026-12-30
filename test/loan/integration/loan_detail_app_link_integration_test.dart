import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/loan/router.dart';
import 'package:titan/loan/ui/pages/main_page/main_page.dart';
import 'package:titan/main.dart';
import 'package:titan/tools/providers/path_forwarding_provider.dart';

import '../../shared/app_scaffold.dart';

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets('an app link opens the loan detail and not the feed', (
    tester,
  ) async {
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
    final links = StreamController<Uri?>();
    addTearDown(links.close);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MyApp(appLinksStream: links.stream),
      ),
    );
    await settle(tester, frames: 20);

    expect(find.text('Aucune actualité disponible'), findsOneWidget);
    expect(QR.currentPath, FeedRouter.root);

    final detailPath = LoanRouter.detailPath('loan-1');
    links.add(Uri.parse('fr.myecl.titan.dev://loan/detail/loan-1'));
    await tester.pump();
    await settle(tester, frames: 20);

    expect(QR.currentPath, detailPath);
    expect(container.read(pathForwardingProvider).path, detailPath);
    expect(container.read(pathForwardingProvider).preAuth, isTrue);
    expect(find.text('Jane Doe'), findsWidgets);
    expect(find.text('Robotics'), findsWidgets);
    expect(find.textContaining('Return before Friday'), findsOneWidget);
    expect(find.textContaining('Other loan'), findsNothing);
    expect(find.byType(LoanMainPage), findsNothing);
    expect(find.text('Aucune actualité disponible'), findsNothing);
    verify(() => scaffold.repository.loansUsersMeGet()).called(1);
    verifyNever(() => scaffold.repository.loansUsersMeLoanersGet());
    await scaffold.unmountApp(tester);
  });
}
