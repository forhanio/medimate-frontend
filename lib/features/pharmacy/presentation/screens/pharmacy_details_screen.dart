import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../../../../core/network/api_client.dart';
import '../../../auth/data/services/firebase_auth_service.dart';
import '../../data/models/pharmacy_model.dart';
import '../../data/services/pharmacy_api_service.dart';
import '../../data/services/pharmacy_maps_service.dart';

class PharmacyDetailsScreen extends StatefulWidget {
  const PharmacyDetailsScreen({
    super.key,
    required this.pharmacyId,
    this.apiService,
  });
  final String pharmacyId;
  final PharmacyApiService? apiService;

  @override
  State<PharmacyDetailsScreen> createState() => _PharmacyDetailsScreenState();
}

class _PharmacyDetailsScreenState extends State<PharmacyDetailsScreen> {
  late final PharmacyApiService _api =
      widget.apiService ??
      PharmacyApiService(ApiClient(authService: FirebaseAuthService()));
  PharmacyModel? _pharmacy;
  List<PharmacyReviewModel> _reviews = const [];
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _generation++;
    super.dispose();
  }

  Future<void> _load() async {
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final pharmacy = await _api.getPharmacy(widget.pharmacyId);
      final reviews = await _api.listReviews(widget.pharmacyId);
      if (!mounted || generation != _generation) return;
      setState(() {
        _pharmacy = pharmacy;
        _reviews = reviews;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(
        () => _error = e is DioException
            ? 'Unable to load pharmacy. Check your connection.'
            : 'Unable to read pharmacy details.',
      );
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _openGoogleMaps({required bool directions}) async {
    final pharmacy = _pharmacy;
    if (pharmacy == null) return;
    try {
      final service = const PharmacyMapsService();
      final opened = directions
          ? await service.openDirections(pharmacy)
          : await service.openMap(pharmacy);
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

  Future<void> _addReview() async {
    int rating = 5;
    String reviewText = '';
    final result = await showDialog<(int, String)?>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, refresh) => AlertDialog(
          title: const Text('Review pharmacy'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<int>(
                initialValue: rating,
                decoration: const InputDecoration(labelText: 'Rating'),
                items: [1, 2, 3, 4, 5]
                    .map(
                      (number) => DropdownMenuItem(
                        value: number,
                        child: Text('$number star${number == 1 ? '' : 's'}'),
                      ),
                    )
                    .toList(),
                onChanged: (value) => refresh(() => rating = value ?? rating),
              ),
              const SizedBox(height: 12),
              TextField(
                maxLines: 3,
                maxLength: 1000,
                decoration: const InputDecoration(
                  labelText: 'Review (optional)',
                ),
                onChanged: (value) => reviewText = value,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, (rating, reviewText)),
              child: const Text('Submit'),
            ),
          ],
        ),
      ),
    );
    if (result == null || !mounted) return;
    setState(() => _submitting = true);
    try {
      await _api.addReview(
        widget.pharmacyId,
        rating: result.$1,
        text: result.$2,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Review submitted successfully')),
      );
      await _load();
    } on DioException catch (e) {
      if (!mounted) return;
      final message = switch (e.response?.statusCode) {
        401 => 'Please sign in again.',
        403 => 'Email verification is required.',
        409 => 'Review already exists or account needs synchronization.',
        404 => 'Pharmacy is no longer available.',
        422 => 'Please check your rating and review.',
        _ => 'Unable to submit review. Please retry.',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Unable to submit review.')));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Pharmacy Details'),
      actions: [
        IconButton(
          onPressed: _loading ? null : _load,
          icon: const Icon(Icons.refresh),
          tooltip: 'Refresh details',
        ),
      ],
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_error!),
                OutlinedButton(onPressed: _load, child: const Text('Retry')),
              ],
            ),
          )
        : _pharmacy == null
        ? const Center(child: Text('Pharmacy not found'))
        : ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Text(
                _pharmacy!.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(_pharmacy!.address),
              if (_pharmacy!.city?.isNotEmpty == true)
                Text('City: ${_pharmacy!.city}'),
              if (_pharmacy!.phone?.isNotEmpty == true)
                Text('Phone: ${_pharmacy!.phone}'),
              const SizedBox(height: 12),
              Text(
                'Rating: ${_pharmacy!.averageRating?.toStringAsFixed(1) ?? 'Not rated'} · '
                '${_pharmacy!.reviewCount} reviews',
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: () => _openGoogleMaps(directions: false),
                    icon: const Icon(Icons.map_outlined),
                    label: const Text('View on Google Maps'),
                  ),
                  FilledButton.icon(
                    onPressed: () => _openGoogleMaps(directions: true),
                    icon: const Icon(Icons.directions_outlined),
                    label: const Text('Directions'),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Reviews',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  FilledButton.icon(
                    onPressed: _submitting ? null : _addReview,
                    icon: const Icon(Icons.rate_review_outlined),
                    label: const Text('Add Review'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (_reviews.isEmpty) const Text('No reviews yet.'),
              for (final review in _reviews)
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.star_outline),
                    title: Text('${review.rating}/5 stars'),
                    subtitle: review.reviewText?.isNotEmpty == true
                        ? Text(review.reviewText!)
                        : null,
                  ),
                ),
            ],
          ),
  );
}
