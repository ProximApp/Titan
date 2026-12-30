import 'package:titan/generated/openapi.models.swagger.dart';

/// The generated models leave null fields out of the payload, which the backend
/// reads as "unchanged": the quota is written even when null, so that emptying
/// the field really lifts it.
class _CategoryUpdate extends CategoryUpdate {
  const _CategoryUpdate({
    super.name,
    super.price,
    super.quota,
    super.requiredMembership,
    super.disabled,
  });

  @override
  Map<String, dynamic> toJson() => {...super.toJson(), 'quota': quota};
}

extension $CategoryAdmin on CategoryAdmin {
  double get priceInEuros => price / 100;

  /// The price is only sent when it differs from [original]: the backend refuses
  /// any update naming it once the category has been bought into, even one that
  /// leaves it as it was.
  CategoryUpdate toCategoryUpdate([CategoryAdmin? original]) => _CategoryUpdate(
    name: name,
    price: price == original?.price ? null : price,
    quota: quota,
    requiredMembership: requiredMembership,
    disabled: disabled,
  );
}

extension $CategoryPublic on CategoryPublic {
  double get priceInEuros => price / 100;
}

extension $CategoryComplete on CategoryComplete {
  CategoryAdmin toCategoryAdmin() => CategoryAdmin(
    id: id,
    eventId: eventId,
    name: name,
    price: price,
    requiredMembership: requiredMembership,
    disabled: disabled,
    quota: quota,
    ticketsInCheckout: 0,
    ticketsSold: 0,
  );
}
