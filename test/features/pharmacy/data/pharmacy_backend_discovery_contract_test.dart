import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/pharmacy/data/services/osm_pharmacy_service.dart';

void main() {
  test('accepts normalized backend pharmacy with coordinates', () {
    final result = readBackendPharmacies({
      'success': true,
      'data': [
        {
          'id': 'node/123',
          'name': 'Sample Pharmacy',
          'address': 'Sample Road',
          'latitude': 22.35,
          'longitude': 91.83,
          'source': 'openstreetmap',
        },
      ],
      'meta': {'cached': false, 'stale': false},
    });
    expect(result, hasLength(1));
    expect(result.single.id, 'node/123');
    expect(result.single.point.latitude, 22.35);
    expect(result.single.address, 'Sample Road');
  });

  test('accepts valid empty backend data without inventing pharmacies', () {
    expect(readBackendPharmacies({'success': true, 'data': []}), isEmpty);
  });

  test('rejects error envelopes and malformed records', () {
    expect(
      () => readBackendPharmacies({
        'success': false,
        'error': {'code': 'OSM_PROVIDER_UNAVAILABLE'},
      }),
      throwsA(isA<OsmPharmacyServiceException>()),
    );
    expect(
      readBackendPharmacies({
        'success': true,
        'data': [
          {
            'id': 'node/77',
            'name': 'Invalid',
            'latitude': 190,
            'longitude': 91,
            'source': 'openstreetmap',
          },
        ],
      }),
      isEmpty,
    );
  });
}
