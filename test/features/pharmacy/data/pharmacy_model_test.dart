import 'package:flutter_test/flutter_test.dart';
import 'package:medimate_app/features/pharmacy/data/models/pharmacy_model.dart';

void main() {
  test('pharmacy parses numeric PostgreSQL text fields', () {
    final item = PharmacyModel.fromJson({
      'id': 'e3de50aa-02a5-4b56-b57b-49f2103a9182',
      'name': 'Sample pharmacy',
      'address': 'Sample address',
      'city': 'Sample city',
      'review_count': 2,
      'average_rating': '4.50',
      'latitude': '22.3500000',
      'longitude': '91.8000000',
    });
    expect(item.reviewCount, 2);
    expect(item.averageRating, 4.5);
    expect(item.latitude, 22.35);
  });

  test('pharmacy rejects malformed records', () {
    expect(
      () => PharmacyModel.fromJson({
        'id': 'x',
        'name': '',
        'address': 'a',
        'review_count': 0,
      }),
      throwsFormatException,
    );
  });

  test('review validates rating boundaries', () {
    expect(
      () => PharmacyReviewModel.fromJson({'id': 'r1', 'rating': 6}),
      throwsFormatException,
    );
    expect(PharmacyReviewModel.fromJson({'id': 'r1', 'rating': 5}).rating, 5);
  });
}
