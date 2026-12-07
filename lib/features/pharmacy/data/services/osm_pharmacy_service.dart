import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/network/api_client.dart';

/// Public OpenStreetMap data: NOT verified MediMate pharmacy records.
class OsmPharmacy {
  const OsmPharmacy({
    required this.id,
    required this.name,
    required this.point,
    required this.address,
    this.open24Hours = false,
  });
  final String id;
  final String name;
  final LatLng point;
  final String address;
  final bool open24Hours;

  static OsmPharmacy? fromElement(Object? raw) {
    if (raw is! Map) return null;
    final id = raw['id'];
    final type = raw['type'];
    final tags = raw['tags'];
    if (id is! num || type is! String || tags is! Map) return null;
    final center = raw['center'];
    final latRaw = raw['lat'] ?? (center is Map ? center['lat'] : null);
    final lonRaw = raw['lon'] ?? (center is Map ? center['lon'] : null);
    if (latRaw is! num || lonRaw is! num) return null;
    final lat = latRaw.toDouble();
    final lon = lonRaw.toDouble();
    if (!lat.isFinite ||
        !lon.isFinite ||
        lat < -90 ||
        lat > 90 ||
        lon < -180 ||
        lon > 180) {
      return null;
    }
    final name = (tags['name:en'] ?? tags['name'])?.toString().trim();
    final parts = <String>[
      if (tags['addr:housenumber'] != null) tags['addr:housenumber'].toString(),
      if (tags['addr:street'] != null) tags['addr:street'].toString(),
      if (tags['addr:city'] != null) tags['addr:city'].toString(),
    ];
    return OsmPharmacy(
      id: '$type/$id',
      name: name == null || name.isEmpty ? 'Pharmacy (OpenStreetMap)' : name,
      point: LatLng(lat, lon),
      address: parts.isEmpty
          ? 'Address not listed on OpenStreetMap'
          : parts.join(', '),
      open24Hours:
          tags['opening_hours'] is String &&
          (tags['opening_hours'] as String).trim() == '24/7',
    );
  }
}

/// A public OSM discovery provider failed; this is not a device GPS error.
class OsmPharmacyServiceException implements Exception {
  const OsmPharmacyServiceException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Accept valid Overpass JSON only. Some overloaded servers return HTML with HTTP 200.
List<dynamic> readOverpassElements(Object? body) {
  Object? decoded = body;
  if (body is String) {
    final trimmed = body.trimLeft();
    if (trimmed.startsWith('<')) {
      throw const OsmPharmacyServiceException(
        'Pharmacy data provider returned an error page. Try later or use external Maps.',
      );
    }
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      throw const OsmPharmacyServiceException(
        'Pharmacy data provider sent an invalid response. Try later.',
      );
    }
  }
  if (decoded is! Map) {
    throw const OsmPharmacyServiceException(
      'Pharmacy data provider response is not JSON object data.',
    );
  }
  final remark = decoded['remark'];
  if (remark is String && remark.trim().isNotEmpty) {
    throw const OsmPharmacyServiceException(
      'Pharmacy data provider reported a query/resource error. Try later.',
    );
  }
  final elements = decoded['elements'];
  if (elements is! List) {
    throw const OsmPharmacyServiceException(
      'Pharmacy data provider returned no valid locations list.',
    );
  }
  return elements;
}

/// Converts only backend-normalized, public OpenStreetMap records to map markers.
/// Do not treat these as verified/saved MediMate pharmacies.
OsmPharmacy? osmPharmacyFromBackendRecord(Object? raw) {
  if (raw is! Map) return null;
  final id = raw['id'];
  final latitude = raw['latitude'];
  final longitude = raw['longitude'];
  if (id is! String ||
      !RegExp(r'^(node|way|relation)/[0-9]+$').hasMatch(id) ||
      latitude is! num ||
      longitude is! num) {
    return null;
  }
  final lat = latitude.toDouble();
  final lon = longitude.toDouble();
  if (!lat.isFinite ||
      !lon.isFinite ||
      lat < -90 ||
      lat > 90 ||
      lon < -180 ||
      lon > 180 ||
      raw['source'] != 'openstreetmap') {
    return null;
  }
  final rawName = raw['name'];
  final rawAddress = raw['address'];
  return OsmPharmacy(
    id: id,
    name: rawName is String && rawName.trim().isNotEmpty
        ? rawName.trim()
        : 'Pharmacy (OpenStreetMap)',
    point: LatLng(lat, lon),
    address: rawAddress is String && rawAddress.trim().isNotEmpty
        ? rawAddress.trim()
        : 'Address not listed on OpenStreetMap',
    open24Hours: raw['open24Hours'] == true,
  );
}

/// Validate the actual MediMate backend envelope, not the Overpass API format.
List<OsmPharmacy> readBackendPharmacies(Object? body) {
  Object? parsed = body;
  if (body is String) {
    try {
      parsed = jsonDecode(body);
    } on FormatException {
      throw const OsmPharmacyServiceException(
        'Pharmacy backend returned an invalid response. Use external Maps.',
      );
    }
  }
  if (parsed is! Map || parsed['success'] != true || parsed['data'] is! List) {
    throw const OsmPharmacyServiceException(
      'Pharmacy backend returned unexpected data. Use external Maps.',
    );
  }
  final unique = <String, OsmPharmacy>{};
  for (final raw in parsed['data'] as List) {
    final pharmacy = osmPharmacyFromBackendRecord(raw);
    if (pharmacy != null) unique[pharmacy.id] = pharmacy;
    if (unique.length >= 100) break;
  }
  return unique.values.toList(growable: false);
}

/// Manual searches only. Backend owns provider cooldown, stale cache, and polling limits.
class OsmPharmacyService {
  OsmPharmacyService({Dio? dio}) : _dio = dio ?? Dio();
  final Dio _dio;
  static const int searchRadiusMeters = 3000;
  final Map<String, (DateTime, List<OsmPharmacy>)> _cache = {};

  static String get _apiBaseUrl {
    const configured = String.fromEnvironment('MEDIMATE_API_BASE_URL');
    return resolveApiBaseUrl(configured: configured, isDebug: kDebugMode);
  }

  Future<List<OsmPharmacy>> findAround(LatLng center) async {
    if (!center.latitude.isFinite ||
        !center.longitude.isFinite ||
        center.latitude.abs() > 90 ||
        center.longitude.abs() > 180) {
      throw const FormatException('Invalid map center');
    }
    final key =
        '${center.latitude.toStringAsFixed(3)},${center.longitude.toStringAsFixed(3)}';
    final now = DateTime.now();
    final saved = _cache[key];
    if (saved != null &&
        now.difference(saved.$1) < const Duration(minutes: 3)) {
      return saved.$2;
    }

    final response = await _dio.get<Object?>(
      '${_apiBaseUrl.replaceAll(RegExp(r"/$"), "")}/api/pharmacy-discovery/nearby',
      queryParameters: {
        'lat': center.latitude.toStringAsFixed(3),
        'lon': center.longitude.toStringAsFixed(3),
      },
      options: Options(
        responseType: ResponseType.json,
        sendTimeout: const Duration(seconds: 12),
        receiveTimeout: const Duration(seconds: 30),
        headers: {'Accept': 'application/json'},
      ),
    );
    final result = readBackendPharmacies(response.data);
    _cache[key] = (DateTime.now(), result);
    return result;
  }
}
