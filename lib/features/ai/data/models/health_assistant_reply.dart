class HealthAssistantReply {
  const HealthAssistantReply({
    required this.answer,
    required this.disclaimer,
    required this.model,
  });

  final String answer;
  final String disclaimer;
  final String model;

  factory HealthAssistantReply.fromJson(Map<String, dynamic> json) {
    String requiredText(String key) {
      final value = json[key];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Invalid health assistant field: $key');
      }
      return value;
    }

    return HealthAssistantReply(
      answer: requiredText('answer'),
      disclaimer: requiredText('disclaimer'),
      model: requiredText('model'),
    );
  }
}
