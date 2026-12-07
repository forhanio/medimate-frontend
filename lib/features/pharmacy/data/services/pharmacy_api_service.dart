import 'package:dio/dio.dart';

import '../../../../core/network/api_client.dart';
import '../../../../core/network/event_frames.dart';
import '../models/pharmacy_model.dart';

class PharmacyApiService {
  const PharmacyApiService(this._client);
  final ApiClient _client;

  static Map<String, dynamic> _body(Object? response) {
    if (response is! Map<String, dynamic> || response['success'] != true) {
      throw const FormatException('Invalid pharmacy API response');
    }
    return response;
  }

  static Map<String, dynamic> _record(Object? item) {
    if (item is! Map<String, dynamic>) {
      throw const FormatException('Invalid pharmacy API record');
    }
    return item;
  }

  Future<List<PharmacyModel>> listPharmacies({
    String? search,
    String? city,
  }) async {
    final params = <String, String>{'limit': '50', 'offset': '0'};
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }
    if (city != null && city.trim().isNotEmpty) params['city'] = city.trim();
    final query = Uri(queryParameters: params).query;
    final body = _body((await _client.get('/api/pharmacies?$query')).data);
    final data = body['data'];
    if (data is! List) throw const FormatException('Invalid pharmacy list');
    return data
        .map((item) => PharmacyModel.fromJson(_record(item)))
        .toList(growable: false);
  }

  Future<PharmacyModel> getPharmacy(String id) async {
    final body = _body(
      (await _client.get('/api/pharmacies/${Uri.encodeComponent(id)}')).data,
    );
    return PharmacyModel.fromJson(_record(body['data']));
  }

  Future<List<PharmacyReviewModel>> listReviews(String id) async {
    final body = _body(
      (await _client.get(
        '/api/pharmacies/${Uri.encodeComponent(id)}/reviews?limit=50&offset=0',
      )).data,
    );
    final data = body['data'];
    if (data is! List) {
      throw const FormatException('Invalid pharmacy reviews list');
    }
    return data
        .map((item) => PharmacyReviewModel.fromJson(_record(item)))
        .toList(growable: false);
  }

  Future<PharmacyReviewModel> addReview(
    String id, {
    required int rating,
    String? text,
  }) async {
    if (rating < 1 || rating > 5) throw ArgumentError.value(rating, 'rating');
    final data = <String, Object>{'rating': rating};
    if (text != null && text.trim().isNotEmpty) {
      data['review_text'] = text.trim();
    }
    final body = _body(
      (await _client.post(
        '/api/pharmacies/${Uri.encodeComponent(id)}/reviews',
        data: data,
      )).data,
    );
    return PharmacyReviewModel.fromJson(_record(body['data']));
  }

  /// A reconnect or rating event invalidates the current detail snapshot.
  Stream<String> watchRatings(String id, CancelToken cancel) async* {
    var retries = 0;
    final path = '/api/pharmacies/${Uri.encodeComponent(id)}/rating-events';
    while (!cancel.isCancelled) {
      try {
        final response = await _client.getEventStream(
          path,
          cancelToken: cancel,
        );
        final contentType = response.headers.value('content-type');
        if (response.data == null ||
            contentType?.startsWith('text/event-stream') != true) {
          return;
        }
        await for (final event in parseEventFrames(
          response.data!.stream,
          const {'ready', 'rating-changed'},
        )) {
          if (cancel.isCancelled) return;
          retries = 0;
          yield event;
        }
      } on DioException catch (error) {
        final status = error.response?.statusCode;
        if (cancel.isCancelled ||
            (status != null && status >= 400 && status < 500)) {
          return;
        }
      } on FormatException {
        return;
      }
      retries = retries < 5 ? retries + 1 : 5;
      await Future.any<void>([
        Future<void>.delayed(Duration(seconds: 1 << (retries - 1))),
        cancel.whenCancel.then((_) {}),
      ]);
    }
  }
}
