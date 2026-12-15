import 'package:flutter_test/flutter_test.dart';
import 'package:sama_gargotte/features/owner/models/my_gargote.dart';

void main() {
  final json = {
    'id': 'g1',
    'name': 'Chez Awa',
    'description': null,
    'quartier': 'Keury Kao',
    'address': null,
    'phone_number': '+221771234567',
    'whatsapp_number': null,
    'opening_hours': 'Lun-Sam, 11h-15h',
    'latitude': 14.77,
    'longitude': -17.28,
    'cover_photo_url': null,
    'menu_items': [
      {
        'id': 'm1',
        'name': 'Thiéboudiène',
        'description': null,
        'price_fcfa': 1500,
        'is_available': true,
        'photo_url': null,
      },
    ],
    'today_special': null,
    'rating': {'average': null, 'count': 0},
    'is_published': false,
    'created_at': '2026-12-15T10:00:00Z',
    'weekly_specials': [
      {
        'weekday': 4,
        'weekday_name': 'vendredi',
        'menu_item_id': 'm1',
        'name': 'Thiéboudiène',
        'price_fcfa': 1500,
      },
    ],
  };

  test('lit la gargote du restaurateur et son programme', () {
    final gargote = MyGargote.fromJson(json);

    expect(gargote.detail.name, 'Chez Awa');
    expect(gargote.isPublished, isFalse);
    expect(gargote.detail.menuItems.single.priceFcfa, 1500);
    expect(gargote.specialFor(4)!.name, 'Thiéboudiène');
    expect(gargote.specialFor(0), isNull);
  });

  test('le formulaire envoie les champs attendus par l\'API', () {
    const form = GargoteForm(
      name: 'Chez Awa',
      quartier: 'Keury Kao',
      phoneNumber: '77 123 45 67',
      latitude: 14.77,
      longitude: -17.28,
    );

    expect(form.toJson(), {
      'name': 'Chez Awa',
      'quartier': 'Keury Kao',
      'phone_number': '77 123 45 67',
      'latitude': 14.77,
      'longitude': -17.28,
      'whatsapp_number': null,
      'opening_hours': null,
      'address': null,
      'description': null,
    });
  });

  test('sept jours, du lundi au dimanche', () {
    expect(weekdayNames, hasLength(7));
    expect(weekdayNames.first, 'Lundi');
  });
}
