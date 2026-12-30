import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:titan/generated/openapi.swagger.dart';
import 'package:titan/tools/repository/repository.dart';

class AdvertByIdNotifier extends AsyncNotifier<AdvertComplete> {
  AdvertByIdNotifier(this._id);

  final String _id;

  Openapi get repository => ref.watch(repositoryProvider);

  @override
  Future<AdvertComplete> build() async {
    final response = await repository.advertAdvertsAdvertIdGet(advertId: _id);
    return response.body!;
  }
}

final advertByIdProvider =
    AsyncNotifierProvider.family<AdvertByIdNotifier, AdvertComplete, String>(
      AdvertByIdNotifier.new,
    );
