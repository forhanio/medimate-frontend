class DoseScheduleModel {
  const DoseScheduleModel({
    required this.id,
    required this.medicineId,
    required this.doseAmount,
    required this.doseUnit,
    required this.scheduledTime,
    required this.timezone,
    required this.frequencyType,
    required this.daysOfWeek,
    required this.startDate,
    required this.endDate,
    required this.isActive,
  });

  final String id;
  final String medicineId;
  final double doseAmount;
  final String doseUnit;
  final String scheduledTime;
  final String timezone;
  final String frequencyType;
  final List<int>? daysOfWeek;
  final String startDate;
  final String? endDate;
  final bool isActive;

  factory DoseScheduleModel.fromJson(Map<String, dynamic> json) {
    String requiredText(String key) {
      final value = json[key];
      if (value is! String || value.isEmpty) {
        throw FormatException('Invalid dose schedule field: $key');
      }
      return value;
    }

    final amountValue = json['dose_amount'];
    final amount = amountValue is num
        ? amountValue.toDouble()
        : double.tryParse(amountValue is String ? amountValue : '');
    final rawDays = json['days_of_week'];
    if (amount == null ||
        !amount.isFinite ||
        amount <= 0 ||
        json['is_active'] is! bool ||
        (rawDays != null && rawDays is! List)) {
      throw const FormatException('Invalid dose schedule record');
    }
    final days = rawDays == null
        ? null
        : (rawDays as List<dynamic>)
              .map((value) {
                if (value is! int || value < 1 || value > 7) {
                  throw const FormatException('Invalid schedule weekdays');
                }
                return value;
              })
              .toList(growable: false);
    final end = json['end_date'];
    if (end != null && end is! String) {
      throw const FormatException('Invalid schedule end date');
    }
    return DoseScheduleModel(
      id: requiredText('id'),
      medicineId: requiredText('medicine_id'),
      doseAmount: amount,
      doseUnit: requiredText('dose_unit'),
      scheduledTime: requiredText('scheduled_time'),
      timezone: requiredText('timezone'),
      frequencyType: requiredText('frequency_type'),
      daysOfWeek: days,
      startDate: requiredText('start_date'),
      endDate: end as String?,
      isActive: json['is_active'] as bool,
    );
  }

  String get timeHHmm =>
      scheduledTime.length >= 5 ? scheduledTime.substring(0, 5) : scheduledTime;
}

class DoseScheduleInput {
  const DoseScheduleInput({
    required this.medicineId,
    required this.doseAmount,
    required this.doseUnit,
    required this.scheduledTime,
    required this.timezone,
    required this.frequencyType,
    required this.daysOfWeek,
    required this.startDate,
    this.endDate,
  });

  final String medicineId;
  final double doseAmount;
  final String doseUnit;
  final String scheduledTime;
  final String timezone;
  final String frequencyType;
  final List<int>? daysOfWeek;
  final String startDate;
  final String? endDate;

  Map<String, dynamic> toCreateJson() => {
    'medicine_id': medicineId,
    ...toUpdateJson(),
  };

  Map<String, dynamic> toUpdateJson() => {
    'dose_amount': doseAmount,
    'dose_unit': doseUnit.trim(),
    'scheduled_time': scheduledTime,
    'timezone': timezone.trim(),
    'frequency_type': frequencyType,
    'days_of_week': frequencyType == 'WEEKLY' ? daysOfWeek : null,
    'start_date': startDate,
    'end_date': endDate,
  };
}
