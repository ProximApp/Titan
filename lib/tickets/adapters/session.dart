import 'package:titan/generated/openapi.models.swagger.dart';

/// Writes the quota even when null: left out of the payload, it would read as
/// "unchanged" and an emptied field would keep its former limit.
class _SessionUpdate extends SessionUpdate {
  const _SessionUpdate({
    super.name,
    super.startDatetime,
    super.quota,
    super.disabled,
  });

  @override
  Map<String, dynamic> toJson() => {...super.toJson(), 'quota': quota};
}

extension $SessionAdmin on SessionAdmin {
  SessionUpdate toSessionUpdate() => _SessionUpdate(
    name: name,
    startDatetime: startDatetime,
    quota: quota,
    disabled: disabled,
  );
}

extension $SessionComplete on SessionComplete {
  SessionAdmin toSessionAdmin() => SessionAdmin(
    id: id,
    eventId: eventId,
    name: name,
    startDatetime: startDatetime,
    disabled: disabled,
    quota: quota,
    ticketsInCheckout: 0,
    ticketsSold: 0,
  );
}
