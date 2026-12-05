import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/pharmacy/data/models/pharmacy_model.dart';
import 'package:medimate_app/features/pharmacy/presentation/screens/pharmacy_map_screen.dart';

void main() {
  test(
    'savedPharmaciesWithCoordinates skips invalid and missing positions',
    () {
      const items = [
        PharmacyModel(
          id: 'valid',
          name: 'Valid',
          address: 'A',
          latitude: 22.35,
          longitude: 91.83,
          reviewCount: 0,
        ),
        PharmacyModel(
          id: 'missing',
          name: 'Missing',
          address: 'B',
          reviewCount: 0,
        ),
        PharmacyModel(
          id: 'bad',
          name: 'Bad',
          address: 'C',
          latitude: 500,
          longitude: 91.83,
          reviewCount: 0,
        ),
      ];
      final result = savedPharmaciesWithCoordinates(items);
      expect(result, hasLength(1));
      expect(result.single.id, 'valid');
    },
  );
}
