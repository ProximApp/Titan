import 'package:flutter_test/flutter_test.dart';
import 'package:titan/generated/openapi.enums.swagger.dart' as enums;
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/super_admin/tools/module_roots.dart';

/// `computeUserModuleRoots` decides WHICH MODULES A USER MAY OPEN. It feeds
/// `module_list_provider.dart`, whose visible-module filter is
/// `enabledNames.contains(root) && roots.contains(m.root)`, so no root it
/// fails to produce can appear in the user's navigation.
///
/// Hyperion names module access permissions `access_<module>`:
/// `access_amap`, `access_booking`, `access_feed`, `access_calendar`,
/// `access_campaign`, `access_raffle`, `access_seed_library`, ... The catalog
/// lists them as `<prefix>.<permission>` (`booking.access_booking`), while a
/// user's grants arrive under the bare name (`access_booking`). Both shapes
/// must resolve, and names that merely contain "access" must not.
void main() {
  CorePermission permission(
    String name, {
    List<String> groups = const [],
    List<enums.AccountType> types = const [],
  }) =>
      CorePermission(permissionName: name, groups: groups, accountTypes: types);

  CoreUser user({
    enums.AccountType accountType = enums.AccountType.student,
    List<CoreGroupSimple> groups = const [],
  }) => CoreUser.empty().copyWith(accountType: accountType, groups: groups);

  /// A staff account: the user in every test below holds staff-scoped
  /// permissions.
  final staff = user(accountType: enums.AccountType.staff);

  group('buildPermissionToModuleRootMap', () {
    test('a module-prefixed Hyperion name is keyed by both of its names', () {
      expect(buildPermissionToModuleRootMap(['booking.access_booking']), {
        'booking.access_booking': 'booking',
        'access_booking': 'booking',
      });
    });

    test('a bare access_<module> catalog entry maps directly', () {
      expect(buildPermissionToModuleRootMap(['access_booking']), {
        'access_booking': 'booking',
      });
    });

    test('a name without a dot or an access name is skipped', () {
      final map = buildPermissionToModuleRootMap([
        'admin',
        'booking.access_booking',
      ]);

      expect(map.containsKey('admin'), isFalse);
      expect(map, {
        'booking.access_booking': 'booking',
        'access_booking': 'booking',
      });
    });

    test('an empty catalog produces an empty map', () {
      expect(buildPermissionToModuleRootMap(const []), isEmpty);
    });

    test('several modules keep one full key each and their own bare key', () {
      final map = buildPermissionToModuleRootMap([
        'booking.access_booking',
        'feed.access_feed',
        'amap.access_amap',
      ]);

      expect(map, {
        'booking.access_booking': 'booking',
        'access_booking': 'booking',
        'feed.access_feed': 'feed',
        'access_feed': 'feed',
        'amap.access_amap': 'amap',
        'access_amap': 'amap',
      });
    });

    test(
      'a module whose name is not the route root maps to the route root',
      () {
        expect(buildPermissionToModuleRootMap(['raffle.access_raffle']), {
          'raffle.access_raffle': 'tombola',
          'access_raffle': 'tombola',
        });
        expect(
          buildPermissionToModuleRootMap(['seed-library.access_seed_library']),
          {
            'seed-library.access_seed_library': 'seed_library',
            'access_seed_library': 'seed_library',
          },
        );
        expect(buildPermissionToModuleRootMap(['event.access_calendar']), {
          'event.access_calendar': 'event',
          'access_calendar': 'event',
        });
        expect(buildPermissionToModuleRootMap(['vote.access_campaign']), {
          'vote.access_campaign': 'vote',
          'access_campaign': 'vote',
        });
        expect(buildPermissionToModuleRootMap(['payment.access_payment']), {
          'payment.access_payment': 'mypayment',
          'access_payment': 'mypayment',
        });
        expect(buildPermissionToModuleRootMap(['advert.access_adverts']), {
          'advert.access_adverts': 'advert',
          'access_adverts': 'advert',
        });
        // A name that already IS the route root is passed through.
        expect(moduleRouteRoot('booking'), 'booking');
      },
    );
  });

  group('isModuleAccessPermission', () {
    test('accepts Hyperion access_<module> names', () {
      expect(isModuleAccessPermission('access_amap'), isTrue);
      expect(isModuleAccessPermission('access_booking'), isTrue);
      expect(isModuleAccessPermission('access_feed'), isTrue);
      expect(isModuleAccessPermission('access_calendar'), isTrue);
      expect(isModuleAccessPermission('access_campaign'), isTrue);
      expect(isModuleAccessPermission('access_raffle'), isTrue);
      expect(isModuleAccessPermission('access_seed_library'), isTrue);
      expect(isModuleAccessPermission('access_payment'), isTrue);
      expect(isModuleAccessPermission('access_adverts'), isTrue);
    });

    test('rejects names that merely contain "access"', () {
      // `contains('access')` used to accept these.
      expect(isModuleAccessPermission('accessibility'), isFalse);
      expect(isModuleAccessPermission('no_access_revoked'), isFalse);
      expect(isModuleAccessPermission('bypass_access_control'), isFalse);
      expect(isModuleAccessPermission('booking.write'), isFalse);
      expect(isModuleAccessPermission('access_'), isFalse);
    });
  });

  group('userHasPermission', () {
    test('a shared group grants it', () {
      expect(
        userHasPermission(
          user(
            groups: [CoreGroupSimple(name: 'BDE', id: 'g-1')],
          ),
          permission('access_booking', groups: ['g-1']),
        ),
        isTrue,
      );
    });

    test('a matching account type grants it', () {
      expect(
        userHasPermission(
          staff,
          permission('access_booking', types: [enums.AccountType.staff]),
        ),
        isTrue,
      );
    });

    test('neither a group nor an account type match denies it', () {
      expect(
        userHasPermission(
          user(
            accountType: enums.AccountType.student,
            groups: [CoreGroupSimple(name: 'BDE', id: 'g-1')],
          ),
          permission(
            'access_booking',
            groups: ['g-2'],
            types: [enums.AccountType.staff],
          ),
        ),
        isFalse,
      );
    });

    test('a group match wins over a mismatched account type', () {
      expect(
        userHasPermission(
          user(
            accountType: enums.AccountType.student,
            groups: [CoreGroupSimple(name: 'BDE', id: 'g-1')],
          ),
          permission(
            'access_booking',
            groups: ['g-1'],
            types: [enums.AccountType.staff],
          ),
        ),
        isTrue,
      );
    });

    test('a user with no groups does not crash the lookup', () {
      // `(user.groups ?? [])` - `CoreUser.groups` is nullable.
      expect(
        userHasPermission(
          CoreUser.empty(),
          permission('access_booking', groups: ['g-1']),
        ),
        isFalse,
      );
    });
  });

  group('computeUserModuleRoots', () {
    const catalog = [
      'booking.access_booking',
      'feed.access_feed',
      'amap.access_amap',
    ];

    test('an empty catalog grants nothing, however many permissions', () {
      expect(
        computeUserModuleRoots(
          user: staff,
          permissions: [
            permission('access_booking', types: [enums.AccountType.staff]),
            permission('access_feed', types: [enums.AccountType.staff]),
          ],
          permissionCatalog: const [],
        ),
        isEmpty,
      );
    });

    test('no permissions grants nothing', () {
      expect(
        computeUserModuleRoots(
          user: staff,
          permissions: const [],
          permissionCatalog: catalog,
        ),
        isEmpty,
      );
    });

    test('a permission whose name lacks "access" is ignored', () {
      expect(
        computeUserModuleRoots(
          user: staff,
          permissions: [
            permission('write_booking', types: [enums.AccountType.staff]),
          ],
          permissionCatalog: ['booking.write_booking'],
        ),
        isEmpty,
      );
    });

    test('a permission the user does not hold grants nothing', () {
      expect(
        computeUserModuleRoots(
          user: staff,
          permissions: [
            permission(
              'access_booking',
              types: [enums.AccountType.formerStudent],
            ),
          ],
          permissionCatalog: catalog,
        ),
        isEmpty,
      );
    });

    test('a Hyperion grant resolves to its own module', () {
      expect(
        computeUserModuleRoots(
          user: staff,
          permissions: [
            permission('access_booking', types: [enums.AccountType.staff]),
          ],
          permissionCatalog: catalog,
        ),
        ['booking'],
      );
    });

    test('a grant does not resolve to another module', () {
      expect(
        computeUserModuleRoots(
          user: staff,
          permissions: [
            permission('access_booking', types: [enums.AccountType.staff]),
          ],
          permissionCatalog: ['booking.access_booking', 'feed.access_feed'],
        ),
        ['booking'],
      );
    });

    test('a bare catalog entry resolves too', () {
      expect(
        computeUserModuleRoots(
          user: staff,
          permissions: [
            permission('access_booking', types: [enums.AccountType.staff]),
          ],
          permissionCatalog: ['access_booking'],
        ),
        ['booking'],
      );
    });

    test('several grants resolve to several modules', () {
      expect(
        computeUserModuleRoots(
          user: staff,
          permissions: [
            permission('access_booking', types: [enums.AccountType.staff]),
            permission('access_amap', types: [enums.AccountType.staff]),
          ],
          permissionCatalog: catalog,
        ),
        ['amap', 'booking'],
      );
    });

    test('a raffle grant resolves to the /tombola module', () {
      expect(
        computeUserModuleRoots(
          user: staff,
          permissions: [
            permission('access_raffle', types: [enums.AccountType.staff]),
          ],
          permissionCatalog: ['raffle.access_raffle'],
        ),
        ['tombola'],
      );
    });

    test('a seed library grant resolves to the /seed_library module', () {
      expect(
        computeUserModuleRoots(
          user: staff,
          permissions: [
            permission('access_seed_library', types: [enums.AccountType.staff]),
          ],
          permissionCatalog: ['seed-library.access_seed_library'],
        ),
        ['seed_library'],
      );
    });

    test('calendar and campaign grants resolve to /event and /vote', () {
      expect(
        computeUserModuleRoots(
          user: staff,
          permissions: [
            permission('access_calendar', types: [enums.AccountType.staff]),
            permission('access_campaign', types: [enums.AccountType.staff]),
          ],
          permissionCatalog: ['event.access_calendar', 'vote.access_campaign'],
        ),
        ['event', 'vote'],
      );
    });

    test('payment and adverts grants resolve to /mypayment and /advert', () {
      expect(
        computeUserModuleRoots(
          user: staff,
          permissions: [
            permission('access_payment', types: [enums.AccountType.staff]),
            permission('access_adverts', types: [enums.AccountType.staff]),
          ],
          permissionCatalog: [
            'payment.access_payment',
            'advert.access_adverts',
          ],
        ),
        ['advert', 'mypayment'],
      );
    });
  });
}
