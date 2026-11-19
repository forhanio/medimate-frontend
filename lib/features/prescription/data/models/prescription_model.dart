class PrescriptionModel {
  const PrescriptionModel({
    required this.id,
    required this.patientProfileId,
    required this.originalFilename,
    required this.mimeType,
    required this.fileSizeBytes,
    required this.createdAt,
    this.prescriptionDate,
  });

  final String id;
  final String patientProfileId;
  final String originalFilename;
  final String mimeType;
  final int fileSizeBytes;
  final DateTime createdAt;
  final DateTime? prescriptionDate;

  factory PrescriptionModel.fromJson(Map<String, dynamic> json) {
    String requiredString(String key) {
      final value = json[key];

      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Invalid prescription field: $key');
      }

      return value;
    }

    final rawSize = json['file_size_bytes'];
    final int fileSize;

    if (rawSize is int) {
      fileSize = rawSize;
    } else if (rawSize is String) {
      fileSize =
          int.tryParse(rawSize) ??
          (throw const FormatException(
            'Invalid prescription field: file_size_bytes',
          ));
    } else {
      throw const FormatException(
        'Invalid prescription field: file_size_bytes',
      );
    }

    if (fileSize < 0) {
      throw const FormatException(
        'Invalid prescription field: file_size_bytes',
      );
    }

    DateTime parseDate(String key, {bool optional = false}) {
      final value = json[key];

      if (optional && value == null) {
        throw const FormatException('Optional date is null');
      }

      if (value is! String) {
        throw FormatException('Invalid prescription field: $key');
      }

      final date = DateTime.tryParse(value);
      if (date == null) {
        throw FormatException('Invalid prescription field: $key');
      }

      return date;
    }

    final rawPrescriptionDate = json['prescription_date'];

    return PrescriptionModel(
      id: requiredString('id'),
      patientProfileId: requiredString('patient_profile_id'),
      originalFilename: requiredString('original_filename'),
      mimeType: requiredString('mime_type'),
      fileSizeBytes: fileSize,
      createdAt: parseDate('created_at'),
      prescriptionDate: rawPrescriptionDate == null
          ? null
          : parseDate('prescription_date'),
    );
  }
}
