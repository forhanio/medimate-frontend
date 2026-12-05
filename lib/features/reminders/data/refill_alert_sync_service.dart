import '../../auth/data/services/firebase_auth_service.dart';
import '../../medicines/data/models/medicine_model.dart';
import 'android_dose_notifications.dart';

class RefillAlertSyncService {
  RefillAlertSyncService({
    this.authService,
    AndroidDoseNotifications? notifications,
  }) : _notifications = notifications ?? const AndroidDoseNotifications();

  final FirebaseAuthService? authService;
  final AndroidDoseNotifications _notifications;

  Future<int> synchronize({
    required String patientId,
    required Iterable<MedicineModel> medicines,
  }) async {
    if (!_notifications.isSupported) return 0;

    final owner = (authService ?? FirebaseAuthService()).currentUser?.uid;
    if (owner == null || owner.trim().isEmpty) {
      throw StateError(
        'A signed-in Firebase user is required for refill alerts',
      );
    }

    final lowStockIds = medicines
        .where(
          (medicine) =>
              medicine.patientProfileId == patientId &&
              medicine.isActive &&
              medicine.refillNeeded,
        )
        .map((medicine) => medicine.id)
        .toList(growable: false);

    return _notifications.synchronizeRefillAlerts(
      owner: owner,
      patientId: patientId,
      medicineIds: lowStockIds,
    );
  }
}
