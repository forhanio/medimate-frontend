import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:medimate_app/features/pharmacy/data/models/pharmacy_model.dart';
import 'package:medimate_app/features/pharmacy/data/services/osm_pharmacy_service.dart';
import 'package:medimate_app/features/pharmacy/presentation/screens/pharmacy_map_screen.dart';

class _FixtureTiles extends TileProvider {
  int requestedTiles = 0;

  @override
  ImageProvider getImage(TileCoordinates coordinates, TileLayer options) {
    requestedTiles++;
    return MemoryImage(TileProvider.transparentImage);
  }
}

class _FixturePharmacies extends OsmPharmacyService {
  LatLng? searchedCenter;

  @override
  Future<List<OsmPharmacy>> findAround(LatLng center) async {
    searchedCenter = center;
    return [
      OsmPharmacy(
        id: 'synthetic-24-hour',
        name: 'Synthetic 24-hour listing',
        point: LatLng(center.latitude + 0.004, center.longitude),
        address: 'Synthetic fixture',
        open24Hours: true,
      ),
      OsmPharmacy(
        id: 'synthetic-unverified',
        name: 'Synthetic listing with unknown hours',
        point: LatLng(center.latitude, center.longitude + 0.004),
        address: 'Synthetic fixture',
      ),
    ];
  }
}

void main() {
  testWidgets('embedded OSM map shows markers and filters hours', (
    tester,
  ) async {
    final tiles = _FixtureTiles();
    final osm = _FixturePharmacies();
    const point = LatLng(23.685, 90.3563);
    await tester.pumpWidget(
      MaterialApp(
        home: PharmacyMapScreen(
          pharmacies: const [
            PharmacyModel(
              id: 'synthetic-saved',
              name: 'Synthetic saved pharmacy',
              address: 'Synthetic fixture',
              latitude: 23.685,
              longitude: 90.3563,
              reviewCount: 0,
            ),
          ],
          osmService: osm,
          tileProvider: tiles,
        ),
      ),
    );
    await tester.pumpAndSettle();
    final map = find.byType(FlutterMap);
    final markerLayer = find.descendant(
      of: map,
      matching: find.byType(MarkerLayer),
    );
    expect(map, findsOneWidget);
    expect(
      tester.widget<TileLayer>(find.byType(TileLayer)).urlTemplate,
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    );
    expect(tiles.requestedTiles, greaterThan(0));
    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
    expect(tester.widget<MarkerLayer>(markerLayer).markers, hasLength(1));

    await tester.tap(find.text('Search this area (3 km)'));
    await tester.pumpAndSettle();
    expect(osm.searchedCenter, point);
    expect(tester.widget<MarkerLayer>(markerLayer).markers, hasLength(3));

    await tester.tap(find.text('Listed as open 24 hours'));
    await tester.pumpAndSettle();
    final filtered = tester.widget<MarkerLayer>(markerLayer).markers;
    expect(filtered, hasLength(1));
    expect(filtered.single.point, const LatLng(23.689, 90.3563));
    expect(
      find.text('0 saved marker(s) · 1 nearby OSM marker(s).'),
      findsOneWidget,
    );
  });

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
