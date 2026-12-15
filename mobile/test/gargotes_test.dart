import 'package:flutter_test/flutter_test.dart';
import 'package:sama_gargotte/core/format.dart';
import 'package:sama_gargotte/features/gargotes/models/gargote.dart';

void main() {
  group('format', () {
    test('prix avec séparateur de milliers', () {
      expect(formatPrice(500), '500 FCFA');
      expect(formatPrice(1500), '1 500 FCFA');
      expect(formatPrice(25000), '25 000 FCFA');
    });

    test('distance en mètres arrondie, puis en km', () {
      expect(formatDistance(0), '0 m');
      expect(formatDistance(453), '450 m');
      expect(formatDistance(1240), '1,2 km');
      expect(formatDistance(12400), '12 km');
    });

    test('note avec virgule', () {
      expect(formatRating(4.5), '4,5');
      expect(formatRating(4), '4,0');
    });
  });

  group('GargoteSummary.fromJson', () {
    final json = {
      'id': 'a1',
      'name': 'Chez Awa',
      'quartier': 'Keury Kao',
      'latitude': 14.7,
      'longitude': -17.2,
      'distance_m': 150,
      'cover_photo_url': null,
      'today_special': {
        'menu_item_id': 'm1',
        'name': 'Thiéboudiène',
        'price_fcfa': 1500,
        'photo_url': null,
        'status': 'almost_gone',
        'is_confirmed': true,
      },
      'rating': {'average': 4.5, 'count': 32},
    };

    test('lit le plat du jour et la note', () {
      final gargote = GargoteSummary.fromJson(json);

      expect(gargote.todaySpecial!.status, SpecialStatus.almostGone);
      expect(gargote.rating.average, 4.5);
      expect(gargote.rating.count, 32);
    });

    test('sans plat du jour ni note', () {
      final gargote = GargoteSummary.fromJson({
        ...json,
        'today_special': null,
        'rating': {'average': null, 'count': 0},
      });

      expect(gargote.todaySpecial, isNull);
      expect(gargote.rating.average, isNull);
    });

    test('la recherche porte sur le nom, le quartier et le plat', () {
      final gargote = GargoteSummary.fromJson(json);

      expect(gargote.searchText, contains('thiéboudiène'));
      expect(gargote.searchText, contains('keury kao'));
    });

    test('statut inconnu : disponible par défaut', () {
      expect(SpecialStatus.fromApi('nouveau_statut'), SpecialStatus.available);
    });
  });
}
