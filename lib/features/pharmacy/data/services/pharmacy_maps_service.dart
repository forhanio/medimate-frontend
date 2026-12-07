import 'package:url_launcher/url_launcher.dart';

import '../models/pharmacy_model.dart';

/// Only uses HTTPS Google Maps URLs. No key or app location permission needed.
class PharmacyMapsService {
  const PharmacyMapsService();

  static bool hasCoordinates(PharmacyModel pharmacy) {
    final lat = pharmacy.latitude;
    final lng = pharmacy.longitude;
    return lat != null &&
        lng != null &&
        lat.isFinite &&
        lng.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180;
  }

  static String _destination(PharmacyModel pharmacy) => hasCoordinates(pharmacy)
      ? '${pharmacy.latitude},${pharmacy.longitude}'
      : [pharmacy.name, pharmacy.address, pharmacy.city]
            .whereType<String>()
            .where((text) => text.trim().isNotEmpty)
            .join(', ');

  /// External Google Maps search; no database record or device permission needed.
  /// If the user supplies a city, use it explicitly. Otherwise Google Maps may
  /// determine the vicinity using its own location settings.
  static Uri searchPharmaciesUrl({String? city, bool open24Hours = false}) {
    final place = city?.trim() ?? '';
    final pharmacies = open24Hours ? '24 hour pharmacies' : 'pharmacies';
    final query = place.isEmpty ? pharmacies : '$pharmacies in $place';
    return Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': query,
    });
  }

  Future<bool> searchPharmacies({String? city}) => launchUrl(
    searchPharmaciesUrl(city: city),
    mode: LaunchMode.externalApplication,
  );

  static Uri mapUrl(PharmacyModel pharmacy) => Uri.https(
    'www.google.com',
    '/maps/search/',
    {'api': '1', 'query': _destination(pharmacy)},
  );

  static Uri directionsUrl(PharmacyModel pharmacy) => Uri.https(
    'www.google.com',
    '/maps/dir/',
    {'api': '1', 'destination': _destination(pharmacy)},
  );

  Future<bool> openMap(PharmacyModel pharmacy) =>
      launchUrl(mapUrl(pharmacy), mode: LaunchMode.externalApplication);

  Future<bool> openDirections(PharmacyModel pharmacy) =>
      launchUrl(directionsUrl(pharmacy), mode: LaunchMode.externalApplication);
}
