class PatientModel {
  const PatientModel({
    required this.id,
    required this.userId,
    required this.displayName,
    required this.relationship,
    required this.timezone,
    this.dateOfBirth,
    this.allergies,
    this.medicalConditions,
  });

  final String id;
  final String userId;
  final String displayName;
  final String relationship;
  final String timezone;
  final String? dateOfBirth;
  final String? allergies;
  final String? medicalConditions;

  factory PatientModel.fromJson(Map<String, dynamic> json) {
    String requiredString(String key) {
      final value = json[key];

      if (value is! String || value.isEmpty) {
        throw FormatException('Invalid patient field: $key');
      }

      return value;
    }

    String? optionalString(String key) {
      final value = json[key];

      if (value == null) return null;

      if (value is! String) {
        throw FormatException('Invalid patient field: $key');
      }

      return value;
    }

    return PatientModel(
      id: requiredString('id'),
      userId: requiredString('user_id'),
      displayName: requiredString('display_name'),
      relationship: requiredString('relationship'),
      timezone: requiredString('timezone'),
      dateOfBirth: optionalString('date_of_birth'),
      allergies: optionalString('allergies'),
      medicalConditions: optionalString('medical_conditions'),
    );
  }
}

/// Fields that the authenticated user may submit.
///
/// user_id is deliberately excluded: ownership is resolved by
/// the backend from the verified Firebase identity.
class PatientInput {
  const PatientInput({
    required this.displayName,
    required this.relationship,
    this.timezone = 'Asia/Dhaka',
    this.dateOfBirth,
    this.allergies,
    this.medicalConditions,
  });

  final String displayName;
  final String relationship;
  final String timezone;
  final String? dateOfBirth;
  final String? allergies;
  final String? medicalConditions;

  Map<String, dynamic> toJson() => {
    'display_name': displayName.trim(),
    'relationship': relationship,
    'timezone': timezone.trim(),
    'date_of_birth': dateOfBirth,
    'allergies': allergies,
    'medical_conditions': medicalConditions,
  };

  factory PatientInput.fromPatient(PatientModel patient) {
    return PatientInput(
      displayName: patient.displayName,
      relationship: patient.relationship,
      timezone: patient.timezone,
      dateOfBirth: patient.dateOfBirth,
      allergies: patient.allergies,
      medicalConditions: patient.medicalConditions,
    );
  }
}
