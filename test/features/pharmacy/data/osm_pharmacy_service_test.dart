import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/pharmacy/data/services/osm_pharmacy_service.dart';

void main() {
  test('Overpass accepts valid JSON text with an empty locations list', () {
    expect(readOverpassElements('{"elements":[]}'), isEmpty);
  });
  test('Overpass HTML error with HTTP 200 is reported as provider failure', () {
    expect(
      () => readOverpassElements('<html><body>runtime error</body></html>'),
      throwsA(isA<OsmPharmacyServiceException>()),
    );
  });
  test(
    'Overpass rejects invalid JSON, missing elements and server remarks',
    () {
      for (final raw in [
        'not json',
        '{"other":1}',
        '{"elements":[],"remark":"Query timed out"}',
      ]) {
        expect(
          () => readOverpassElements(raw),
          throwsA(isA<OsmPharmacyServiceException>()),
        );
      }
    },
  );

  test('parses pharmacy node with a real name and address', () {
    final p = OsmPharmacy.fromElement({
      'id': 123,
      'type': 'node',
      'lat': 22.35,
      'lon': 91.83,
      'tags': {
        'amenity': 'pharmacy',
        'name': 'Example',
        'addr:street': 'Sample Road',
        'addr:city': 'Chattogram',
      },
    });
    expect(p?.id, 'node/123');
    expect(p?.name, 'Example');
    expect(p?.point.latitude, 22.35);
    expect(p?.address, 'Sample Road, Chattogram');
  });
  test('parses way center; rejects missing or invalid coordinates', () {
    final p = OsmPharmacy.fromElement({
      'id': 2,
      'type': 'way',
      'center': {'lat': 23.5, 'lon': 90.5},
      'tags': {'amenity': 'pharmacy'},
    });
    expect(p?.point.longitude, 90.5);
    expect(p?.name, 'Pharmacy (OpenStreetMap)');
    expect(
      OsmPharmacy.fromElement({
        'id': 3,
        'type': 'node',
        'lat': 100,
        'lon': 200,
        'tags': {},
      }),
      isNull,
    );
  });
}
