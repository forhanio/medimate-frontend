import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/pharmacy/data/models/pharmacy_model.dart';
import 'package:medimate_app/features/pharmacy/data/services/pharmacy_api_service.dart';
import 'package:medimate_app/features/pharmacy/presentation/screens/pharmacy_details_screen.dart';

class FakePharmacyApiService implements PharmacyApiService {
  FakePharmacyApiService({this.reviewError});

  final Object? reviewError;
  final reviewSubmissions = <(int, String?)>[];
  List<PharmacyReviewModel> reviews = const [];
  int detailLoads = 0;

  @override
  Future<PharmacyModel> getPharmacy(String id) async {
    detailLoads++;
    return PharmacyModel(
      id: 'pharmacy-1',
      name: 'Test Pharmacy',
      address: 'Example Road',
      reviewCount: reviews.length,
      averageRating: reviews.isEmpty
          ? null
          : reviews.fold<int>(0, (sum, review) => sum + review.rating) /
                reviews.length,
    );
  }

  @override
  Future<List<PharmacyReviewModel>> listReviews(String id) async => reviews;

  @override
  Future<PharmacyReviewModel> addReview(
    String id, {
    required int rating,
    String? text,
  }) async {
    if (reviewError != null) throw reviewError!;
    reviewSubmissions.add((rating, text));
    final review = PharmacyReviewModel(
      id: 'review-1',
      rating: rating,
      reviewText: text?.trim(),
    );
    reviews = [review];
    return review;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets(
    'reloads the aggregate on a rating event and cancels on dispose',
    (tester) async {
      final api = FakePharmacyApiService();
      final events = StreamController<String>();
      late CancelToken cancel;
      await tester.pumpWidget(
        MaterialApp(
          home: PharmacyDetailsScreen(
            pharmacyId: 'pharmacy-1',
            apiService: api,
            ratingEvents: (id, token) {
              expect(id, 'pharmacy-1');
              cancel = token;
              return events.stream;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Rating: Not rated · 0 reviews'), findsOneWidget);
      api.reviews = [const PharmacyReviewModel(id: 'synthetic', rating: 4)];
      events.add('rating-changed');
      await tester.pumpAndSettle();
      expect(find.text('Rating: 4.0 · 1 reviews'), findsOneWidget);
      expect(api.detailLoads, 2);
      await tester.pumpWidget(const SizedBox.shrink());
      expect(cancel.isCancelled, isTrue);
      unawaited(events.close());
      await tester.pump();
    },
  );

  testWidgets('submits a pharmacy rating and refreshes the review list', (
    tester,
  ) async {
    final api = FakePharmacyApiService();
    await tester.pumpWidget(
      MaterialApp(
        home: PharmacyDetailsScreen(pharmacyId: 'pharmacy-1', apiService: api),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Test Pharmacy'), findsOneWidget);
    expect(find.text('No reviews yet.'), findsOneWidget);
    await tester.tap(find.text('Add Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(DropdownButtonFormField<int>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('4 stars').last);
    await tester.pumpAndSettle();
    await tester.enterText(
      find.widgetWithText(TextField, 'Review (optional)'),
      '  Helpful service  ',
    );
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(api.reviewSubmissions, [(4, '  Helpful service  ')]);
    expect(api.detailLoads, 2);
    expect(find.text('4/5 stars'), findsOneWidget);
    expect(find.text('Helpful service'), findsOneWidget);
  });

  testWidgets('shows a clear message when the account already reviewed', (
    tester,
  ) async {
    final request = RequestOptions(path: '/api/pharmacies/pharmacy-1/reviews');
    final api = FakePharmacyApiService(
      reviewError: DioException(
        requestOptions: request,
        response: Response<dynamic>(requestOptions: request, statusCode: 409),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: PharmacyDetailsScreen(pharmacyId: 'pharmacy-1', apiService: api),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit'));
    await tester.pumpAndSettle();

    expect(
      find.text('Review already exists or account needs synchronization.'),
      findsOneWidget,
    );
    expect(api.detailLoads, 1);
  });
}
