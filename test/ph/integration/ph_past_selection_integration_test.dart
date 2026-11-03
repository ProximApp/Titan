import 'package:chopper/chopper.dart' as chopper;

import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:mocktail/mocktail.dart';
import 'package:titan/generated/openapi.models.swagger.dart';
import 'package:titan/ph/providers/selected_year_list_provider.dart';
import 'package:titan/ph/router.dart';
import 'package:titan/ph/ui/pages/past_ph_selection_page/ph_card.dart';

import '../../shared/app_scaffold.dart';

/// A valid 1x1 PNG: PhCard renders the cover bytes as an Image.memory, and
/// invalid image data crashes the codec.
final coverPng = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==',
);

void main() {
  late IntegrationScaffold scaffold;

  setUp(() {
    scaffold = IntegrationScaffold();
    scaffold.shellSetUp();
  });

  testWidgets(
    'deep link to /ph/past_ph_selection renders the journal grid for the selected year',
    (tester) async {
      final container = scaffold.makeContainer();
      addTearDown(container.dispose);
      scaffold.setWideSurface(tester);
      // Relative to the run date, so the boundary between past and future
      // never rots: one journal 30 days ago, one 30 days ahead.
      final now = DateTime.now();
      final past = now.subtract(const Duration(days: 30));
      final future = now.add(const Duration(days: 30));
      final selectedYears = container.read(selectedYearListProvider.notifier);
      selectedYears.removeYear(now.year);
      selectedYears.addYear(past.year);
      PaperComplete paper(String id, String name, DateTime releaseDate) =>
          PaperComplete.empty().copyWith(
            id: id,
            name: name,
            releaseDate: releaseDate,
          );
      when(() => scaffold.repository.phGet()).thenAnswer(
        (_) async => chopperListResponse([
          // In the past: shown. In the future: filtered out by the list.
          paper('p1', 'Journal passed', past),
          paper('p2', 'Journal upcoming', future),
        ]),
      );
      // Each card auto-loads its cover and renders the bytes directly.
      when(
        () => scaffold.repository.phPaperIdCoverGet(
          paperId: any(named: 'paperId'),
        ),
      ).thenAnswer(
        (_) async => chopper.Response<List<int>>(
          http.Response.bytes(coverPng, 200),
          coverPng,
        ),
      );

      await scaffold.pumpApp(
        tester,
        container,
        initialPath: '${PhRouter.root}${PhRouter.past_ph_selection}',
        pumpAndSettle: false,
      );
      await settle(tester);

      // The grid shows the year chip and only past journals of that year;
      // the cards are cover-image-only (the name is the download filename).
      expect(find.text('${past.year}'), findsOneWidget);
      expect(find.byType(PhCard), findsOneWidget);
    },
  );
}
