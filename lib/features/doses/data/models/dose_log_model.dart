class DoseLogModel {
  const DoseLogModel({
    required this.id,
    required this.scheduleId,
    required this.scheduledFor,
    required this.status,
    this.takenAt,
  });

  final String id;
  final String scheduleId;
  final DateTime scheduledFor;
  final String status;
  final DateTime? takenAt;

  factory DoseLogModel.fromJson(Map<String, dynamic> json) {
    String text(String key) {
      final value = json[key];
      if (value is! String || value.isEmpty) {
        throw FormatException('Invalid dose log field: $key');
      }
      return value;
    }

    final taken = json['taken_at'];
    if (taken != null && taken is! String) {
      throw const FormatException('Invalid taken_at');
    }
    final status = text('status');
    if (!const {'TAKEN', 'MISSED', 'SKIPPED'}.contains(status)) {
      throw const FormatException('Unknown dose outcome');
    }
    return DoseLogModel(
      id: text('id'),
      scheduleId: text('dose_schedule_id'),
      scheduledFor: DateTime.parse(text('scheduled_for')).toUtc(),
      status: status,
      takenAt: taken == null ? null : DateTime.parse(taken).toUtc(),
    );
  }
}

/// The API requires exactly three millisecond digits and a trailing Z.
String doseOccurrenceUtc(DateTime instant) {
  final utc = DateTime.fromMillisecondsSinceEpoch(
    instant.toUtc().millisecondsSinceEpoch,
    isUtc: true,
  );
  return utc.toIso8601String();
}
