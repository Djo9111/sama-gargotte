/// Modèles des gargotes, tels que renvoyés par l'API.
library;

enum SpecialStatus {
  available('available', 'Disponible'),
  almostGone('almost_gone', 'Presque fini'),
  soldOut('sold_out', 'Épuisé');

  const SpecialStatus(this.apiValue, this.label);

  final String apiValue;
  final String label;

  static SpecialStatus fromApi(String? value) =>
      SpecialStatus.values.firstWhere(
        (status) => status.apiValue == value,
        orElse: () => SpecialStatus.available,
      );
}

class TodaySpecial {
  const TodaySpecial({
    required this.menuItemId,
    required this.name,
    required this.priceFcfa,
    required this.photoUrl,
    required this.status,
    required this.isConfirmed,
  });

  final String menuItemId;
  final String name;
  final int priceFcfa;
  final String? photoUrl;
  final SpecialStatus status;

  /// Faux : plat du programme, pas encore confirmé aujourd'hui par la gargote.
  final bool isConfirmed;

  static TodaySpecial? fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return null;
    return TodaySpecial(
      menuItemId: json['menu_item_id'] as String,
      name: json['name'] as String,
      priceFcfa: json['price_fcfa'] as int,
      photoUrl: json['photo_url'] as String?,
      status: SpecialStatus.fromApi(json['status'] as String?),
      isConfirmed: json['is_confirmed'] as bool? ?? false,
    );
  }
}

class RatingSummary {
  const RatingSummary({required this.average, required this.count});

  final double? average;
  final int count;

  static const empty = RatingSummary(average: null, count: 0);

  factory RatingSummary.fromJson(Object? json) {
    if (json is! Map<String, dynamic>) return empty;
    return RatingSummary(
      average: (json['average'] as num?)?.toDouble(),
      count: json['count'] as int? ?? 0,
    );
  }
}

/// Gargote dans la liste de l'accueil.
class GargoteSummary {
  const GargoteSummary({
    required this.id,
    required this.name,
    required this.quartier,
    required this.latitude,
    required this.longitude,
    required this.distanceM,
    required this.coverPhotoUrl,
    required this.todaySpecial,
    required this.rating,
  });

  final String id;
  final String name;
  final String quartier;
  final double latitude;
  final double longitude;
  final int distanceM;
  final String? coverPhotoUrl;
  final TodaySpecial? todaySpecial;
  final RatingSummary rating;

  factory GargoteSummary.fromJson(Map<String, dynamic> json) {
    return GargoteSummary(
      id: json['id'] as String,
      name: json['name'] as String,
      quartier: json['quartier'] as String,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      distanceM: json['distance_m'] as int,
      coverPhotoUrl: json['cover_photo_url'] as String?,
      todaySpecial: TodaySpecial.fromJson(json['today_special']),
      rating: RatingSummary.fromJson(json['rating']),
    );
  }

  /// Texte sur lequel porte la recherche de l'accueil.
  String get searchText =>
      '$name $quartier ${todaySpecial?.name ?? ''}'.toLowerCase();
}

class MenuItem {
  const MenuItem({
    required this.id,
    required this.name,
    required this.description,
    required this.priceFcfa,
    required this.isAvailable,
    required this.photoUrl,
  });

  final String id;
  final String name;
  final String? description;
  final int priceFcfa;
  final bool isAvailable;
  final String? photoUrl;

  factory MenuItem.fromJson(Map<String, dynamic> json) {
    return MenuItem(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      priceFcfa: json['price_fcfa'] as int,
      isAvailable: json['is_available'] as bool? ?? true,
      photoUrl: json['photo_url'] as String?,
    );
  }
}

/// Fiche complète d'une gargote.
class GargoteDetail {
  const GargoteDetail({
    required this.id,
    required this.name,
    required this.description,
    required this.quartier,
    required this.address,
    required this.phoneNumber,
    required this.whatsappNumber,
    required this.openingHours,
    required this.latitude,
    required this.longitude,
    required this.coverPhotoUrl,
    required this.menuItems,
    required this.todaySpecial,
    required this.rating,
  });

  final String id;
  final String name;
  final String? description;
  final String quartier;
  final String? address;
  final String phoneNumber;
  final String? whatsappNumber;
  final String? openingHours;
  final double latitude;
  final double longitude;
  final String? coverPhotoUrl;
  final List<MenuItem> menuItems;
  final TodaySpecial? todaySpecial;
  final RatingSummary rating;

  factory GargoteDetail.fromJson(Map<String, dynamic> json) {
    return GargoteDetail(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String?,
      quartier: json['quartier'] as String,
      address: json['address'] as String?,
      phoneNumber: json['phone_number'] as String,
      whatsappNumber: json['whatsapp_number'] as String?,
      openingHours: json['opening_hours'] as String?,
      latitude: (json['latitude'] as num).toDouble(),
      longitude: (json['longitude'] as num).toDouble(),
      coverPhotoUrl: json['cover_photo_url'] as String?,
      menuItems: [
        for (final item in json['menu_items'] as List<dynamic>? ?? const [])
          MenuItem.fromJson(item as Map<String, dynamic>),
      ],
      todaySpecial: TodaySpecial.fromJson(json['today_special']),
      rating: RatingSummary.fromJson(json['rating']),
    );
  }
}

class Review {
  const Review({
    required this.authorName,
    required this.stars,
    required this.comment,
    required this.updatedAt,
  });

  final String authorName;
  final int stars;
  final String? comment;
  final DateTime updatedAt;

  factory Review.fromJson(Map<String, dynamic> json) {
    return Review(
      authorName: json['author_name'] as String,
      stars: json['stars'] as int,
      comment: json['comment'] as String?,
      updatedAt: DateTime.parse(json['updated_at'] as String).toLocal(),
    );
  }
}

class ReviewPage {
  const ReviewPage({required this.summary, required this.items});

  final RatingSummary summary;
  final List<Review> items;

  factory ReviewPage.fromJson(Map<String, dynamic> json) {
    return ReviewPage(
      summary: RatingSummary.fromJson(json['summary']),
      items: [
        for (final item in json['items'] as List<dynamic>? ?? const [])
          Review.fromJson(item as Map<String, dynamic>),
      ],
    );
  }
}

class MyRating {
  const MyRating({required this.stars, required this.comment});

  final int stars;
  final String? comment;

  factory MyRating.fromJson(Map<String, dynamic> json) {
    return MyRating(
      stars: json['stars'] as int,
      comment: json['comment'] as String?,
    );
  }
}
