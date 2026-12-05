class ReportDay {
  const ReportDay({
    required this.day,
    required this.taken,
    required this.missed,
    required this.skipped,
  });
  final String day;
  final int taken;
  final int missed;
  final int skipped;
  int get total => taken + missed + skipped;

  factory ReportDay.fromJson(Map<String, dynamic> value) => ReportDay(
    day: _date(value['day']),
    taken: _count(value['taken']),
    missed: _count(value['missed']),
    skipped: _count(value['skipped']),
  );
}

class ReportOutcomesModel {
  const ReportOutcomesModel({
    required this.patientId,
    required this.patientName,
    required this.from,
    required this.to,
    required this.taken,
    required this.missed,
    required this.skipped,
    required this.totalRecorded,
    required this.explanation,
    required this.daily,
  });
  final String patientId;
  final String patientName;
  final String from;
  final String to;
  final int taken;
  final int missed;
  final int skipped;
  final int totalRecorded;
  final String explanation;
  final List<ReportDay> daily;

  factory ReportOutcomesModel.fromJson(Map<String, dynamic> value) {
    if (value['basis'] != 'RECORDED_OUTCOMES_ONLY') {
      throw const FormatException('Unsupported report basis');
    }
    final raw = value['daily'];
    if (raw is! List) throw const FormatException('Invalid daily report');
    final days = raw
        .map((item) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException('Invalid report day');
          }
          return ReportDay.fromJson(item);
        })
        .toList(growable: false);
    final model = ReportOutcomesModel(
      patientId: _text(value['patient_id']),
      patientName: _text(value['patient_name']),
      from: _date(value['from']),
      to: _date(value['to']),
      taken: _count(value['taken']),
      missed: _count(value['missed']),
      skipped: _count(value['skipped']),
      totalRecorded: _count(value['total_recorded']),
      explanation: _text(value['explanation']),
      daily: days,
    );
    if (model.from.compareTo(model.to) > 0 ||
        model.totalRecorded != model.taken + model.missed + model.skipped ||
        days.any(
          (day) =>
              day.day.compareTo(model.from) < 0 ||
              day.day.compareTo(model.to) > 0,
        ) ||
        days.fold<int>(0, (sum, day) => sum + day.total) !=
            model.totalRecorded) {
      throw const FormatException('Inconsistent report totals');
    }
    return model;
  }
}

String _text(dynamic value) {
  if (value is! String || value.trim().isEmpty) {
    throw const FormatException('Invalid report text');
  }
  return value;
}

int _count(dynamic value) {
  if (value is! int || value < 0) {
    throw const FormatException('Invalid report count');
  }
  return value;
}

String _date(dynamic value) {
  if (value is! String || !RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(value)) {
    throw const FormatException('Invalid report date');
  }
  final parsed = DateTime.tryParse('${value}T00:00:00Z');
  if (parsed == null || parsed.toIso8601String().substring(0, 10) != value) {
    throw const FormatException('Invalid report calendar date');
  }
  return value;
}
