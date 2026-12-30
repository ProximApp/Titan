import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tickets/adapters/category.dart';
import 'package:titan/tickets/adapters/question.dart';
import 'package:titan/tickets/adapters/session.dart';
import 'package:titan/tickets/adapters/ticket_event.dart';

/// What the PATCH endpoints actually receive. The backend updates the keys it
/// is sent and nothing else, so an absent key and a null one are different
/// requests — a difference the typed models cannot show.
Map<String, dynamic> wire(Object body) =>
    jsonDecode(jsonEncode(body)) as Map<String, dynamic>;

void main() {
  test('an absent quota is sent as null, so that it is lifted', () {
    for (final body in [
      EventAdmin.empty().toEventUpdate(),
      CategoryAdmin.empty().toCategoryUpdate(),
      SessionAdmin.empty().toSessionUpdate(),
    ]) {
      final json = wire(body);
      expect(json, contains('quota'), reason: '${body.runtimeType}');
      expect(json['quota'], isNull);
    }
  });

  test('a quota is sent as typed', () {
    expect(
      wire(EventAdmin.empty().copyWith(quota: 50).toEventUpdate())['quota'],
      50,
    );
    expect(
      wire(CategoryAdmin.empty().copyWith(quota: 0).toCategoryUpdate()),
      containsPair('quota', 0),
    );
    expect(
      wire(SessionAdmin.empty().copyWith(quota: 5).toSessionUpdate())['quota'],
      5,
    );
  });

  test('a question without a price is sent as free', () {
    final json = wire(QuestionAdmin.empty().toQuestionUpdate());
    expect(json, contains('price'));
    expect(json['price'], isNull);
    expect(
      wire(QuestionAdmin.empty().copyWith(price: 230).toQuestionUpdate()),
      containsPair('price', 230),
    );
  });
}
