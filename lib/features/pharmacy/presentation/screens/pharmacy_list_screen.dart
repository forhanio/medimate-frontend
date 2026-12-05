import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/routing/app_routes.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/models/pharmacy_model.dart';
import '../../data/services/pharmacy_api_service.dart';
import '../../data/services/pharmacy_maps_service.dart';
import 'pharmacy_map_screen.dart';

class PharmacyListScreen extends StatefulWidget {
  const PharmacyListScreen({super.key, this.apiService});
  final PharmacyApiService? apiService;

  @override
  State<PharmacyListScreen> createState() => _PharmacyListScreenState();
}

class _PharmacyListScreenState extends State<PharmacyListScreen> {
  late final PharmacyApiService _api =
      widget.apiService ??
      PharmacyApiService(ApiClient(authService: FirebaseAuthService()));
  final _search = TextEditingController();
  final _city = TextEditingController();
  bool _loading = true;
  String? _error;
  List<PharmacyModel> _items = const [];
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _request++;
    _search.dispose();
    _city.dispose();
    super.dispose();
  }

  Future<void> _findOnGoogleMaps() async {
    try {
      final opened = await const PharmacyMapsService().searchPharmacies(
        city: _city.text,
      );
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open Google Maps.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to open Google Maps.')),
        );
      }
    }
  }

  void _openPharmacyMap() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => PharmacyMapScreen(pharmacies: _items),
      ),
    );
  }

  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await _api.listPharmacies(
        search: _search.text,
        city: _city.text,
      );
      if (!mounted || request != _request) return;
      setState(() => _items = items);
    } catch (e) {
      if (!mounted || request != _request) return;
      setState(
        () => _error = e is DioException
            ? 'Unable to load pharmacies. Check your connection and retry.'
            : 'Unable to read pharmacy records.',
      );
    } finally {
      if (mounted && request == _request) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Pharmacies'),
      // Shows saved pharmacy markers when coordinates are available.
      // Without an API key the screen offers external Google Maps search.

      actions: [
        IconButton(
          onPressed: _openPharmacyMap,
          tooltip: 'View pharmacy map',
          icon: const Icon(Icons.map_outlined),
        ),
        IconButton(
          onPressed: _loading ? null : _load,
          tooltip: 'Refresh pharmacies',
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                controller: _search,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _load(),
                decoration: const InputDecoration(
                  labelText: 'Search name or address',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _city,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _load(),
                      decoration: const InputDecoration(
                        labelText: 'City (optional)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: _loading ? null : _load,
                    child: const Text('Search'),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _load,
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              : _items.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.local_pharmacy_outlined, size: 52),
                        const SizedBox(height: 12),
                        const Text(
                          'No saved pharmacies found.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Search Google Maps to discover pharmacies. External results are not saved or reviewed by MediMate.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _findOnGoogleMaps,
                          icon: const Icon(Icons.map_outlined),
                          label: const Text('Find on Google Maps'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    itemCount: _items.length,
                    itemBuilder: (context, index) {
                      final pharmacy = _items[index];
                      return ListTile(
                        leading: const Icon(Icons.local_pharmacy_outlined),
                        title: Text(pharmacy.name),
                        subtitle: Text(
                          [pharmacy.city, pharmacy.address]
                              .where((item) => item != null && item.isNotEmpty)
                              .join(' · '),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.push(
                          AppRoutes.pharmacyDetails(pharmacy.id),
                        ),
                      );
                    },
                  ),
                ),
        ),
      ],
    ),
  );
}
