import 'package:titan/generated/openapi.models.swagger.dart';

/// Writes an emptied price as null: left out of the payload, it would read as
/// "unchanged" and the question would keep charging its former price.
class _QuestionUpdate extends QuestionUpdate {
  const _QuestionUpdate({
    super.question,
    super.answerType,
    super.price,
    super.required,
    super.disabled,
    required this.clearsPrice,
  });

  final bool clearsPrice;

  @override
  Map<String, dynamic> toJson() => {
    ...super.toJson(),
    if (clearsPrice) 'price': null,
  };
}

extension $QuestionAdmin on QuestionAdmin {
  /// The price and the answer type are only sent when they differ from
  /// [original]: the backend refuses any update naming them once the question
  /// has been answered, even one that leaves them as they were.
  QuestionUpdate toQuestionUpdate([QuestionAdmin? original]) {
    final priceChanged = original == null || price != original.price;
    return _QuestionUpdate(
      question: question,
      answerType: answerType == original?.answerType ? null : answerType,
      price: priceChanged ? price : null,
      required: required,
      disabled: disabled,
      clearsPrice: priceChanged && price == null,
    );
  }
}

extension $Question on Question {
  QuestionAdmin toQuestionAdmin() => QuestionAdmin(
    id: id,
    eventId: eventId,
    question: question,
    answerType: answerType,
    price: price,
    required: required,
    disabled: disabled,
  );
}
