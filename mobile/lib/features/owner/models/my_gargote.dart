import '../../gargotes/models/gargote.dart';

const weekdayNames = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];

class WeeklySpecial {
  const WeeklySpecial({
    required this.weekday,
    required this.menuItemId,
    required this.name,
  });

  /// 0 = lundi ... 6 = dimanche
  final int weekday;
  final String menuItemId;
  final String name;

  factory WeeklySpecial.fromJson(Map<String, dynamic> json) {
    return WeeklySpecial(
      weekday: json['weekday'] as int,
      menuItemId: json['menu_item_id'] as String,
      name: json['name'] as String,
    );
  }
}

/// La gargote du restaurateur connecté : la fiche publique, plus ce que
/// lui seul voit (publication, programme).
class MyGargote {
  const MyGargote({
    required this.detail,
    required this.isPublished,
    required this.weeklySpecials,
  });

  final GargoteDetail detail;
  final bool isPublished;
  final List<WeeklySpecial> weeklySpecials;

  factory MyGargote.fromJson(Map<String, dynamic> json) {
    return MyGargote(
      detail: GargoteDetail.fromJson(json),
      isPublished: json['is_published'] as bool? ?? true,
      weeklySpecials: [
        for (final item
            in json['weekly_specials'] as List<dynamic>? ?? const [])
          WeeklySpecial.fromJson(item as Map<String, dynamic>),
      ],
    );
  }

  WeeklySpecial? specialFor(int weekday) {
    for (final special in weeklySpecials) {
      if (special.weekday == weekday) return special;
    }
    return null;
  }
}

/// Champs du formulaire de la gargote, à la création comme à la modification.
class GargoteForm {
  const GargoteForm({
    required this.name,
    required this.quartier,
    required this.phoneNumber,
    required this.latitude,
    required this.longitude,
    this.whatsappNumber,
    this.openingHours,
    this.address,
    this.description,
  });

  final String name;
  final String quartier;
  final String phoneNumber;
  final double latitude;
  final double longitude;
  final String? whatsappNumber;
  final String? openingHours;
  final String? address;
  final String? description;

  Map<String, dynamic> toJson() => {
    'name': name,
    'quartier': quartier,
    'phone_number': phoneNumber,
    'latitude': latitude,
    'longitude': longitude,
    'whatsapp_number': whatsappNumber,
    'opening_hours': openingHours,
    'address': address,
    'description': description,
  };
}
