import 'package:titan/generated/openapi.swagger.dart';

import '../shared/repository_stubs.dart';
import '../shared/repository_test_support.dart';

AdvertComplete advertDetailFixture({
  String id = 'a-1',
  String title = 'Garage sale',
  String content = 'Everything must go this weekend',
  String advertiserId = 'asso-1',
}) => AdvertComplete.empty().copyWith(
  id: id,
  title: title,
  content: content,
  advertiserId: advertiserId,
  date: DateTime(2026, 5, 1),
);

void stubAdvertDetail(
  MockOpenapi repository, {
  AdvertComplete? advert,
  String associationName = 'BDE',
}) {
  final target = advert ?? advertDetailFixture();
  when(() => repository.advertAdvertsAdvertIdGet(advertId: target.id))
      .thenAnswer((_) async => chopperResponse(target));
  when(() => repository.associationsGet()).thenAnswer(
    (_) async => chopperListResponse([
      Association.empty().copyWith(
        id: target.advertiserId,
        name: associationName,
      ),
    ]),
  );
  when(
    () => repository.associationsAssociationIdLogoGet(
      associationId: any(named: 'associationId'),
    ),
  ).thenAnswer((_) async => fileNotFound());
  when(
    () => repository.advertAdvertsAdvertIdPictureGet(
      advertId: any(named: 'advertId'),
    ),
  ).thenAnswer((_) async => fileNotFound());
}
