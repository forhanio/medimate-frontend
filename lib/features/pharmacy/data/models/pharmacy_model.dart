class PharmacyModel {
  const PharmacyModel({
    required this.id,
    required this.name,
    required this.address,
    this.city,
    this.phone,
    this.latitude,
    this.longitude,
    required this.reviewCount,
    this.averageRating,
  });

  final String id;
  final String name;
  final String address;
  final String? city;
  final String? phone;
  final double? latitude;
  final double? longitude;
  final int reviewCount;
  final double? averageRating;

  factory PharmacyModel.fromJson(Map<String, dynamic> json) {
    String requiredString(String field) {
      final value = json[field];
      if (value is! String || value.trim().isEmpty) {
        throw FormatException('Invalid pharmacy $field');
      }
      return value;
    }

    double? decimal(Object? value) {
      if (value == null) return null;
      final parsed = value is num
          ? value.toDouble()
          : double.tryParse('$value');
      if (parsed == null || !parsed.isFinite) {
        throw const FormatException('Invalid pharmacy coordinate or rating');
      }
      return parsed;
    }

    final count = json['review_count'];
    final parsedCount = count is int ? count : int.tryParse('$count');
    if (parsedCount == null || parsedCount < 0) {
      throw const FormatException('Invalid pharmacy review count');
    }
    return PharmacyModel(
      id: requiredString('id'),
      name: requiredString('name'),
      address: requiredString('address'),
      city: json['city'] is String ? json['city'] as String : null,
      phone: json['phone'] is String ? json['phone'] as String : null,
      latitude: decimal(json['latitude']),
      longitude: decimal(json['longitude']),
      reviewCount: parsedCount,
      averageRating: decimal(json['average_rating']),
    );
  }
}

class PharmacyReviewModel {
  const PharmacyReviewModel({
    required this.id,
    required this.rating,
    this.reviewText,
  });
  final String id;
  final int rating;
  final String? reviewText;

  factory PharmacyReviewModel.fromJson(Map<String, dynamic> json) {
    final id = json['id'];
    final rating = json['rating'];
    if (id is! String ||
        id.isEmpty ||
        rating is! int ||
        rating < 1 ||
        rating > 5) {
      throw const FormatException('Invalid pharmacy review');
    }
    return PharmacyReviewModel(
      id: id,
      rating: rating,
      reviewText: json['review_text'] is String
          ? json['review_text'] as String
          : null,
    );
  }
}
