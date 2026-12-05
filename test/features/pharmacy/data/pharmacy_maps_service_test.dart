import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/pharmacy/data/models/pharmacy_model.dart';
import 'package:medimate_app/features/pharmacy/data/services/pharmacy_maps_service.dart';

const pharmacy = PharmacyModel(
  id: 'p1',
  name: 'Sample Pharmacy',
  address: 'Example Road',
  city: 'Chattogram',
  latitude: 22.3,
  longitude: 91.8,
  reviewCount: 0,
);

void main() {
  test('external pharmacy search uses HTTPS without exposing credentials', () {
    final uri = PharmacyMapsService.searchPharmaciesUrl();
    expect(uri.scheme, 'https');
    expect(uri.host, 'www.google.com');
    expect(uri.queryParameters['query'], 'pharmacies');
    expect(uri.queryParameters['api'], '1');
    expect(uri.queryParameters.containsKey('key'), isFalse);
  });

  test('external pharmacy search respects optional city', () {
    final uri = PharmacyMapsService.searchPharmaciesUrl(city: ' Chattogram ');
    expect(uri.queryParameters['query'], 'pharmacies in Chattogram');
  });

  test('coordinate-based map and directions URLs use HTTPS', () {
    final map = PharmacyMapsService.mapUrl(pharmacy);
    final directions = PharmacyMapsService.directionsUrl(pharmacy);
    expect(map.scheme, 'https');
    expect(map.host, 'www.google.com');
    expect(map.queryParameters['query'], '22.3,91.8');
    expect(directions.queryParameters['destination'], '22.3,91.8');
    expect(directions.queryParameters['api'], '1');
  });

  test('missing or invalid coordinates fall back to encoded address', () {
    const noCoordinates = PharmacyModel(
      id: 'p2',
      name: 'A & B Pharmacy',
      address: 'Road #1, Block 2',
      reviewCount: 0,
    );
    expect(PharmacyMapsService.hasCoordinates(noCoordinates), isFalse);
    expect(
      PharmacyMapsService.mapUrl(noCoordinates).queryParameters['query'],
      contains('A & B Pharmacy'),
    );
    const invalid = PharmacyModel(
      id: 'p3',
      name: 'Invalid',
      address: 'Road',
      latitude: 120,
      longitude: 190,
      reviewCount: 0,
    );
    expect(PharmacyMapsService.hasCoordinates(invalid), isFalse);
    expect(
      PharmacyMapsService.directionsUrl(invalid).queryParameters['destination'],
      contains('Invalid'),
    );
  });
}
