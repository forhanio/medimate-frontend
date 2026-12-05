class MedicineModel {
  const MedicineModel({
    required this.id,
    required this.patientProfileId,
    required this.name,
    required this.stockQuantity,
    required this.stockUnit,
    required this.isActive,
    required this.refillNeeded,
    this.refillThreshold,
    this.strength,
    this.dosageForm,
    this.instructions,
  });

  final String id;
  final String patientProfileId;
  final String name;
  final String stockQuantity;
  final String stockUnit;
  final bool isActive;
  final String? refillThreshold;
  final bool refillNeeded;
  final String? strength;
  final String? dosageForm;
  final String? instructions;

  factory MedicineModel.fromJson(Map<String, dynamic> json) {
    String requiredString(String field) {
      final value = json[field];

      if (value is! String || value.isEmpty) {
        throw FormatException('Invalid medicine field: $field');
      }

      return value;
    }

    String? optionalString(String field) {
      final value = json[field];

      if (value == null) return null;

      if (value is! String) {
        throw FormatException('Invalid medicine field: $field');
      }

      return value;
    }

    final quantity = json['stock_quantity'];
    final active = json['is_active'];
    final threshold = optionalString('refill_threshold');
    final refillNeeded = json['refill_needed'];

    if (quantity is! String ||
        double.tryParse(quantity) == null ||
        active is! bool ||
        refillNeeded is! bool ||
        (threshold != null && double.tryParse(threshold) == null)) {
      throw const FormatException('Invalid medicine stock or active status');
    }

    return MedicineModel(
      id: requiredString('id'),
      patientProfileId: requiredString('patient_profile_id'),
      name: requiredString('name'),
      strength: optionalString('strength'),
      dosageForm: optionalString('dosage_form'),
      stockQuantity: quantity,
      stockUnit: requiredString('stock_unit'),
      instructions: optionalString('instructions'),
      isActive: active,
      refillThreshold: threshold,
      refillNeeded: refillNeeded,
    );
  }
}

class MedicineInput {
  const MedicineInput({
    required this.patientProfileId,
    required this.name,
    required this.stockUnit,
    this.strength,
    this.dosageForm,
    this.stockQuantity = 0,
    this.refillThreshold,
    this.instructions,
  });

  final String patientProfileId;
  final String name;
  final String? strength;
  final String? dosageForm;
  final num stockQuantity;
  final num? refillThreshold;
  final String stockUnit;
  final String? instructions;

  Map<String, dynamic> toCreateJson() => {
    'patient_profile_id': patientProfileId,
    'name': name.trim(),
    'strength': strength,
    'dosage_form': dosageForm,
    'stock_quantity': stockQuantity,
    'refill_threshold': refillThreshold,
    'stock_unit': stockUnit.trim(),
    'instructions': instructions,
  };

  Map<String, dynamic> toUpdateJson() => {
    'name': name.trim(),
    'strength': strength,
    'dosage_form': dosageForm,
    'stock_quantity': stockQuantity,
    'refill_threshold': refillThreshold,
    'stock_unit': stockUnit.trim(),
    'instructions': instructions,
  };
}
