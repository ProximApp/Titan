import 'package:chopper/chopper.dart' as chopper;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:qlevar_router/qlevar_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:titan/advert/router.dart';
import 'package:titan/auth/providers/openid_provider.dart';
import 'package:titan/booking/router.dart';
import 'package:titan/feed/router.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/loan/router.dart';
import 'package:titan/purchases/router.dart';
import 'package:titan/tickets/router.dart';
import 'package:titan/tools/logs/logger.dart';
import 'package:titan/tools/middlewares/admin_middleware.dart';
import 'package:titan/tools/repository/repository.dart';

import '../../shared/app_scaffold.dart';
import '../../shared/mock_openapi.dart';

class _MockLogger extends Mock implements Logger {}

/// Hands the routers a `Ref`, which only a provider can do.
final _refProvider = Provider<Ref>((ref) => ref);

/// Some rights come from a list the backend answers with. A page opened from a
/// link is guarded before that list is loaded, and used to be closed to those
/// allowed to open it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<chopper.Response<List<T>>> late<T>(List<T> list) async {
    await Future<void>.delayed(const Duration(milliseconds: 50));
    return chopperListResponse<T>(list);
  }

  /// Answers the user, last, and the lists the rights come from, empty unless [allowed].
  MockOpenapi repositoryFor({required bool allowed}) {
    final repository = MockOpenapi();
    List<T> only<T>(T item) => allowed ? [item] : [];
    when(repository.usersMeGet).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return chopperResponse(CoreUser.empty().copyWith(id: 'me'));
    });
    when(repository.associationsMeGet)
        .thenAnswer((_) => late(only(Association.empty())));
    when(repository.bookingManagersUsersMeGet)
        .thenAnswer((_) => late(only(Manager.empty())));
    when(repository.loansUsersMeLoanersGet)
        .thenAnswer((_) => late(only(Loaner.empty())));
    when(repository.cdrSellersGet)
        .thenAnswer((_) => late(only(SellerComplete.empty())));
    // The store is there either way: the right is held by its sellers
    when(repository.mypaymentUsersMeStoresGet)
        .thenAnswer((_) => late([UserStore.empty().copyWith(id: 'store-1')]));
    when(() => repository.mypaymentStoresStoreIdSellersGet(storeId: 'store-1'))
        .thenAnswer(
          (_) => late([
            Seller.empty().copyWith(userId: 'me', canManageEvents: allowed),
          ]),
        );
    return repository;
  }

  /// The guard of [path], looked up in the real routes of the module.
  AdminMiddleware guardOf(QRoute module, List<String> path) {
    var route = module;
    for (final segment in path) {
      route = route.children!.firstWhere((child) => child.path == segment);
    }
    return route.middleware!.whereType<AdminMiddleware>().single;
  }

  final routes = <String, (QRoute Function(Ref), List<String>)>{
    'advert admin': ((ref) => AdvertRouter(ref).route(), [AdvertRouter.admin]),
    'advert form': (
      (ref) => AdvertRouter(ref).route(),
      [AdvertRouter.admin, AdvertRouter.addEditAdvert],
    ),
    'feed event form': (
      (ref) => FeedRouter(ref).route(),
      [FeedRouter.addEditEvent],
    ),
    'feed association events': (
      (ref) => FeedRouter(ref).route(),
      [FeedRouter.associationEvents],
    ),
    'booking manager': (
      (ref) => BookingRouter(ref).route(),
      [BookingRouter.manager],
    ),
    'booking manager detail': (
      (ref) => BookingRouter(ref).route(),
      [BookingRouter.manager, BookingRouter.detail],
    ),
    'booking manager form': (
      (ref) => BookingRouter(ref).route(),
      [BookingRouter.manager, BookingRouter.addEdit],
    ),
    'loan admin': ((ref) => LoanRouter(ref).route(), [LoanRouter.admin]),
    'purchases scan': (
      (ref) => PurchasesRouter(ref).route(),
      [PurchasesRouter.scan],
    ),
    for (final page in [
      TicketsRouter.create,
      TicketsRouter.manage,
      TicketsRouter.edit,
      TicketsRouter.results,
    ])
      'tickets $page': ((ref) => TicketsRouter(ref).route(), [page]),
  };

  Future<String?> open(
    String name, {
    bool allowed = false,
    MockOpenapi? repository,
  }) {
    final container = ProviderContainer(
      overrides: [
        loggerProvider.overrideWithValue(_MockLogger()),
        repositoryProvider.overrideWithValue(
          repository ?? repositoryFor(allowed: allowed),
        ),
        isLoggedInProvider.overrideWithBuild((_, _) => true),
        tokenProvider.overrideWithValue('token'),
        idProvider.overrideWithValue(const AsyncData('me')),
      ],
    );
    addTearDown(container.dispose);
    final (module, path) = routes[name]!;
    final route = module(container.read(_refProvider));
    return guardOf(route, path).redirectGuard('/anything');
  }

  test('advert admin opens for an administrator without association', () async {
    final repository = repositoryFor(allowed: false);
    when(repository.usersMeGet).thenAnswer((_) async {
      await Future<void>.delayed(const Duration(milliseconds: 200));
      return chopperResponse(
        CoreUser.empty().copyWith(
          id: 'me',
          groups: [
            CoreGroupSimple.empty().copyWith(
              id: '0a25cb76-4b63-4fd3-b939-da6d9feabf28',
            ),
          ],
        ),
      );
    });

    expect(await open('advert admin', repository: repository), isNull);
    // They can only delete adverts there, not write them
    expect(await open('advert form', repository: repository), FeedRouter.root);
  });

  for (final name in routes.keys) {
    test('$name waits for the rights before opening', () async {
      expect(await open(name, allowed: true), isNull);
    });

    test('$name stays closed to the others', () async {
      expect(await open(name, allowed: false), FeedRouter.root);
    });
  }
}
