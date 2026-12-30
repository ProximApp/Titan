import 'package:titan/generated/openapi.enums.swagger.dart';
import 'package:titan/generated/openapi.models.swagger.dart';

/// How long the backend accepts to refund a payment.
const refundPeriod = Duration(days: 30);

/// Whether a line of the history of a store is a payment that the backend
/// accepts to refund, whether it was made by QR code or on request.
bool isRefundable(History history) =>
    (history.type == HistoryType.directTransaction ||
        history.type == HistoryType.requestTransaction) &&
    history.direction == HistoryDirection.credited &&
    history.status == TransactionStatus.confirmed &&
    history.creation.isAfter(DateTime.now().subtract(refundPeriod));
