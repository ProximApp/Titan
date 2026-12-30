import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:titan/advert/router.dart';
import 'package:titan/amap/router.dart';
import 'package:titan/booking/router.dart';
import 'package:titan/cinema/router.dart';
import 'package:titan/event/router.dart';
import 'package:titan/home/router.dart';
import 'package:titan/loan/router.dart';
import 'package:titan/ph/router.dart';
import 'package:titan/phonebook/router.dart';
import 'package:titan/purchases/router.dart';
import 'package:titan/raffle/router.dart';
import 'package:titan/seed-library/router.dart';
import 'package:titan/tickets/router.dart';
import 'package:titan/tools/deep_link.dart';
import 'package:titan/vote/router.dart';

void main() {
  test('custom scheme link maps host and path to an app route', () {
    expect(
      routePathFromAppLink(Uri.parse('titan.dev://advert/detail/a-1')),
      '/advert/detail/a-1',
    );
  });

  test('web link maps its path to an app route', () {
    expect(
      routePathFromAppLink(Uri.parse('https://myemapp.com/advert/detail/a-1')),
      '/advert/detail/a-1',
    );
  });

  test('custom scheme link with only a host maps to the module root', () {
    expect(
      routePathFromAppLink(Uri.parse('titan.dev://mypayment?code=succeeded')),
      '/mypayment',
    );
  });

  test('custom scheme tickets return link maps to the tickets page', () {
    final uri = Uri.parse('titan.dev://tickets?code=succeeded');

    expect(routePathFromAppLink(uri), '/tickets');
    expect(uri.queryParameters['code'], 'succeeded');
  });

  test('custom scheme module detail links map to their detail routes', () {
    final links = <String, String>{
      'titan.dev://advert/detail/a-1': AdvertRouter.detailPath('a-1'),
      'titan.dev://cinema/detail/s-1': CinemaRouter.detailPath('s-1'),
      'titan.dev://event/detail/e-1': EventRouter.detailPath('e-1'),
      'titan.dev://home/detail/e-1': HomeRouter.detailPath('e-1'),
      'titan.dev://booking/detail/b-1': BookingRouter.detailPath('b-1'),
      'titan.dev://loan/detail/l-1': LoanRouter.detailPath('l-1'),
      'titan.dev://tombola/detail/r-1': RaffleRouter.detailPath('r-1'),
      'titan.dev://vote/detail/v-1': VoteRouter.detailPath('v-1'),
      'titan.dev://phonebook/association_detail/a-1':
          PhonebookRouter.associationDetailPath('a-1'),
      'titan.dev://phonebook/member_detail/u-1':
          PhonebookRouter.memberDetailPath('u-1'),
      'titan.dev://seed_library/plants/plant_detail/p-1':
          SeedLibraryRouter.plantDetailPath('p-1'),
      'titan.dev://seed_library/stock/plant_detail/p-1':
          SeedLibraryRouter.stockPlantDetailPath('p-1'),
      'titan.dev://ph/past_ph_selection/view_ph/ph-1': PhRouter.viewPhPath(
        'ph-1',
      ),
      'titan.dev://amap/detail_order/o-1': AmapRouter.orderDetailPath('o-1'),
      'titan.dev://purchases/history/purchase/pu-1':
          PurchasesRouter.purchaseDetailPath('pu-1'),
    };

    for (final entry in links.entries) {
      final route = routePathFromAppLink(Uri.parse(entry.key));
      expect(route, entry.value, reason: entry.key);
      expect(route, isNot('/'), reason: entry.key);
    }
  });

  test('custom scheme tickets booking link keeps the event query', () {
    final uri = Uri.parse('titan.dev://tickets/book?ticketEventId=te-1');

    expect(
      routePathFromAppLink(uri),
      '${TicketsRouter.root}${TicketsRouter.book}',
    );
    expect(uri.queryParameters['ticketEventId'], 'te-1');
  });

  test('main and debug manifests accept every module app-link host', () {
    const expectedHosts = {
      'advert',
      'mypayment',
      'tickets',
      'feed',
      'home',
      'cinema',
      'event',
      'booking',
      'loan',
      'tombola',
      'vote',
      'phonebook',
      'purchases',
      'amap',
      'seed_library',
      'ph',
      'recommendation',
      'centralisation',
      'centralassociation',
      'flappybird',
    };

    for (final path in [
      'android/app/src/main/AndroidManifest.xml',
      'android/app/src/debug/AndroidManifest.xml',
    ]) {
      final manifest = File(path).readAsStringSync();
      final dataTags = RegExp(r'<data\b[^>]*>')
          .allMatches(manifest)
          .map((match) => match.group(0)!);

      for (final host in expectedHosts) {
        expect(
          dataTags.any(
            (tag) =>
                tag.contains('android:scheme="@string/flavor_url_scheme"') &&
                tag.contains('android:host="$host"'),
          ),
          isTrue,
          reason: '$path must declare scheme://$host',
        );
      }
    }
  });
}
