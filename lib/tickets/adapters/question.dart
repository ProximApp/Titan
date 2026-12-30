import 'package:titan/generated/openapi.models.swagger.dart';

/// Writes the price even when null: left out of the payload, it would read as
/// "unchanged" and an emptied field would keep charging its former price.
class _QuestionUpdate extends QuestionUpdate {
  const _QuestionUpdate({
    super.question,
    super.answerType,
    super.price,
    super.required,
    super.disabled,
  });

  @override
  Map<String, dynamic> toJson() => {...super.toJson(), 'price': price};
}

extension $QuestionAdmin on QuestionAdmin {
  QuestionUpdate toQuestionUpdate() => _QuestionUpdate(
    question: question,
    answerType: answerType,
    price: price,
    required: required,
    disabled: disabled,
  );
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
