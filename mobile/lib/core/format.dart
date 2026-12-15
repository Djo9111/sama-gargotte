/// Mise en forme des nombres pour l'affichage.
library;

/// 1500 → « 1 500 FCFA » (espace insécable fine, comme en français).
String formatPrice(int fcfa) {
  final digits = fcfa.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < digits.length; i++) {
    if (i > 0 && (digits.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(digits[i]);
  }
  return '$buffer FCFA';
}

/// 450 → « 450 m », 1240 → « 1,2 km », 12400 → « 12 km ».
String formatDistance(int meters) {
  if (meters < 1000) {
    // Arrondi à 10 m : « 453 m » donne une fausse impression de précision
    return '${(meters / 10).round() * 10} m';
  }
  final km = meters / 1000;
  final text = km < 10
      ? km.toStringAsFixed(1).replaceAll('.', ',')
      : km.round().toString();
  return '$text km';
}

/// 4.5 → « 4,5 ».
String formatRating(double value) =>
    value.toStringAsFixed(1).replaceAll('.', ',');
