import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as google;
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/models/pharmacy_model.dart';
import '../../data/services/osm_pharmacy_service.dart';
import '../../data/services/pharmacy_maps_service.dart';

/// Only saved pharmacies with valid coordinates may be displayed as saved markers.
List<PharmacyModel> savedPharmaciesWithCoordinates(
  Iterable<PharmacyModel> items,
) => items.where(PharmacyMapsService.hasCoordinates).toList(growable: false);

class PharmacyMapScreen extends StatefulWidget {
  const PharmacyMapScreen({
    super.key,
    required this.pharmacies,
    this.osmService,
    this.tileProvider,
  });
  final List<PharmacyModel> pharmacies;
  final OsmPharmacyService? osmService;
  final TileProvider? tileProvider;

  @override
  State<PharmacyMapScreen> createState() => _PharmacyMapScreenState();
}

class _PharmacyMapScreenState extends State<PharmacyMapScreen> {
  final _controller = MapController();
  late final _osm = widget.osmService ?? OsmPharmacyService();
  late LatLng _center;
  List<OsmPharmacy> _nearby = const [];
  LatLng? _myPosition;
  bool _busy = false;
  bool _onlyOpen24Hours = false;
  int _request = 0;
  String? _notice;

  @override
  void initState() {
    super.initState();
    final valid = savedPharmaciesWithCoordinates(widget.pharmacies);
    _center = valid.isNotEmpty
        ? LatLng(valid.first.latitude!, valid.first.longitude!)
        : const LatLng(
            23.6850,
            90.3563,
          ); // Bangladesh overview, not a user's location.
  }

  @override
  void dispose() {
    _request++;
    _controller.dispose();
    super.dispose();
  }

  Future<void> _searchArea() async {
    if (_busy) return;
    final request = ++_request;
    final searchCenter = _center;
    setState(() {
      _busy = true;
      _notice = null;
    });
    try {
      final results = await _osm.findAround(searchCenter);
      if (!mounted || request != _request) return;
      setState(() {
        _nearby = results;
        _notice = results.isEmpty
            ? 'No pharmacies mapped in this area. Try moving the map.'
            : 'Found ${results.length} OpenStreetMap pharmacies within 3 km.';
      });
    } on OsmPharmacyServiceException catch (error) {
      if (!mounted || request != _request) return;
      setState(() => _notice = error.message);
    } on DioException catch (error) {
      if (!mounted || request != _request) return;
      final status = error.response?.statusCode;
      final message = status == 429
          ? 'Pharmacy data service is rate-limited. Please try later.'
          : status == 502 || status == 503 || status == 504
          ? 'Pharmacy data service is temporarily busy. Please try later.'
          : 'Unable to connect to pharmacy data service. Try later or use external Maps.';
      setState(() => _notice = message);
    } catch (_) {
      if (!mounted || request != _request) return;
      setState(
        () => _notice = 'Could not read pharmacy locations. Try external Maps.',
      );
    } finally {
      if (mounted && request == _request) setState(() => _busy = false);
    }
  }

  Future<void> _findMyLocation() async {
    // Permission requested only after this explicit button press.
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        if (mounted) {
          setState(
            () => _notice = 'Enable device location, or move the map manually.',
          );
        }
        return;
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          setState(
            () => _notice =
                'Location not granted. You can still search the map manually.',
          );
        }
        return;
      }
      final result = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );
      if (!mounted) return;
      final pos = LatLng(result.latitude, result.longitude);
      setState(() {
        _myPosition = pos;
        _center = pos;
        _notice =
            'Location found. Tap Search this area to find nearby pharmacies.';
      });
      _controller.move(pos, 14);
    } catch (_) {
      if (mounted) {
        setState(
          () => _notice = 'Unable to locate device. Move the map manually.',
        );
      }
    }
  }

  Future<void> _searchExternalMaps() async {
    final url = PharmacyMapsService.searchPharmaciesUrl(
      open24Hours: _onlyOpen24Hours,
    );
    try {
      final opened = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        _message('Unable to open external pharmacy search.');
      }
    } catch (_) {
      if (mounted) _message('Unable to open external pharmacy search.');
    }
  }

  Future<void> _openDirections(LatLng point) async {
    final url = Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${point.latitude},${point.longitude}',
    });
    try {
      final ok = await launchUrl(url, mode: LaunchMode.externalApplication);
      if (!ok && mounted) _message('Unable to open directions.');
    } catch (_) {
      if (mounted) _message('Unable to open directions.');
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  void _showPlace({
    required String title,
    required String address,
    required String source,
    required LatLng point,
  }) {
    showModalBottomSheet<void>(
      context: context,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 6),
              Text(address),
              const SizedBox(height: 8),
              Text(source, style: Theme.of(context).textTheme.bodySmall),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  _openDirections(point);
                },
                icon: const Icon(Icons.directions),
                label: const Text('Directions'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final saved = _onlyOpen24Hours
        ? const <PharmacyModel>[]
        : savedPharmaciesWithCoordinates(widget.pharmacies);
    final nearby = _onlyOpen24Hours
        ? _nearby.where((place) => place.open24Hours).toList()
        : _nearby;
    final summary = _onlyOpen24Hours && nearby.isEmpty
        ? 'No listings tagged open 24 hours in these results.'
        : '${saved.length} saved marker(s) · ${nearby.length} nearby OSM marker(s).';
    final markers = <Marker>[
      for (final item in saved)
        Marker(
          point: LatLng(item.latitude!, item.longitude!),
          width: 48,
          height: 48,
          child: IconButton(
            tooltip: 'Saved pharmacy: ${item.name}',
            icon: const Icon(
              Icons.local_pharmacy,
              color: Colors.teal,
              size: 34,
            ),
            onPressed: () => _showPlace(
              title: item.name,
              address: item.address,
              source: 'Saved MediMate pharmacy',
              point: LatLng(item.latitude!, item.longitude!),
            ),
          ),
        ),
      for (final item in nearby)
        Marker(
          point: item.point,
          width: 48,
          height: 48,
          child: IconButton(
            tooltip: 'OpenStreetMap pharmacy: ${item.name}',
            icon: const Icon(Icons.place, color: Colors.deepOrange, size: 36),
            onPressed: () => _showPlace(
              title: item.name,
              address: item.address,
              source: item.open24Hours
                  ? 'OpenStreetMap lists this pharmacy as open 24 hours. Call ahead.'
                  : 'OpenStreetMap listing — not verified by MediMate',
              point: item.point,
            ),
          ),
        ),
      if (_myPosition != null)
        Marker(
          point: _myPosition!,
          width: 34,
          height: 34,
          child: const Icon(Icons.my_location, color: Colors.blue, size: 27),
        ),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Pharmacy Map — OpenStreetMap')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                  onPressed: _busy ? null : _searchArea,
                  icon: const Icon(Icons.search),
                  label: const Text('Search this area (3 km)'),
                ),
                OutlinedButton.icon(
                  onPressed: _findMyLocation,
                  icon: const Icon(Icons.my_location),
                  label: const Text('My location'),
                ),
                OutlinedButton.icon(
                  onPressed: _searchExternalMaps,
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Find on external Maps'),
                ),
                FilterChip(
                  label: const Text('Listed as open 24 hours'),
                  selected: _onlyOpen24Hours,
                  onSelected: (selected) =>
                      setState(() => _onlyOpen24Hours = selected),
                ),
                if (const bool.fromEnvironment('MEDIMATE_EMBEDDED_GOOGLE_MAP'))
                  OutlinedButton.icon(
                    onPressed: () => _showGoogleMap(saved, nearby),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('Google Maps view'),
                  ),
              ],
            ),
          ),
          if (_busy) const LinearProgressIndicator(),
          if (_notice != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
              child: Text(_notice!, textAlign: TextAlign.center),
            ),
          Expanded(
            child: Stack(
              children: [
                FlutterMap(
                  mapController: _controller,
                  options: MapOptions(
                    initialCenter: _center,
                    initialZoom: saved.isEmpty ? 7 : 13,
                    onPositionChanged: (camera, hasGesture) {
                      if (hasGesture) _center = camera.center;
                    },
                  ),
                  children: [
                    TileLayer(
                      tileProvider: widget.tileProvider,
                      urlTemplate:
                          'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                      userAgentPackageName: 'com.forhan.medimate_app',
                      maxZoom: 19,
                    ),
                    MarkerLayer(markers: markers),
                  ],
                ),
                Positioned(
                  bottom: 4,
                  right: 4,
                  child: Material(
                    color: Theme.of(context).colorScheme.surface
                        .withValues(alpha: 0.9),
                    borderRadius: BorderRadius.circular(4),
                    child: InkWell(
                      onTap: () => launchUrl(
                        Uri.parse('https://www.openstreetmap.org/copyright'),
                        mode: LaunchMode.externalApplication,
                      ),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: 5,
                          vertical: 3,
                        ),
                        child: Text(
                          '© OpenStreetMap contributors',
                          style: TextStyle(fontSize: 11),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: AnimatedSwitcher(
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 180),
              child: Text(
                summary,
                key: ValueKey(summary),
                style: Theme.of(context).textTheme.bodySmall,
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showGoogleMap(List<PharmacyModel> saved, List<OsmPharmacy> nearby) {
    final center = _center;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(title: const Text('Pharmacy Map — Google Maps')),
          body: google.GoogleMap(
            initialCameraPosition: google.CameraPosition(
              target: google.LatLng(center.latitude, center.longitude),
              zoom: 12,
            ),
            markers: {
              for (final item in saved)
                google.Marker(
                  markerId: google.MarkerId('saved:${item.id}'),
                  position: google.LatLng(item.latitude!, item.longitude!),
                  infoWindow: google.InfoWindow(title: item.name),
                ),
              for (final item in nearby)
                google.Marker(
                  markerId: google.MarkerId(item.id),
                  position: google.LatLng(
                    item.point.latitude,
                    item.point.longitude,
                  ),
                  infoWindow: google.InfoWindow(
                    title: item.name,
                    snippet: item.open24Hours
                        ? 'Listed as open 24 hours'
                        : null,
                  ),
                ),
            },
          ),
        ),
      ),
    );
  }
}
