import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Bol dessiné vu du dessus, affiché tant qu'il n'y a pas de photo.
/// Le contenu suit le nom du plat (thiéboudiène, yassa, mafé…), les couleurs
/// du bol et de la nappe varient d'une gargote à l'autre.
class DishArt extends StatelessWidget {
  const DishArt({super.key, this.dishName, this.seed = ''});

  /// Null : bol vide.
  final String? dishName;

  /// Identifiant ou nom qui fixe les couleurs.
  final String seed;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: ClipRect(
          child: CustomPaint(
            size: Size.infinite,
            painter: _DishPainter(
              food: _foodFor(dishName),
              seed: _stableHash(seed.isEmpty ? dishName ?? '' : seed),
            ),
          ),
        ),
      ),
    );
  }
}

/// Riz (ou semoule), sauce et garniture d'une famille de plats.
class _Food {
  const _Food(this.grain, this.sauce, this.main, this.vegetables);

  final Color grain;
  final Color? sauce;
  final Color main;
  final List<Color> vegetables;
}

const _whiteRice = Color(0xFFF7ECD6);
const _carrot = Color(0xFFE8792B);
const _cassava = Color(0xFFF2DA9B);
const _green = Color(0xFF7F9F3F);

const _redRice = _Food(Color(0xFFCB6A30), null, Color(0xFFF6E6CF), [
  _carrot,
  _cassava,
  _green,
]);
const _yassa = _Food(_whiteRice, Color(0xFFDBA63F), Color(0xFFA9622E), [
  Color(0xFFF3D68A),
  _green,
]);
const _mafe = _Food(_whiteRice, Color(0xFF99502A), Color(0xFF5F2D19), [
  _carrot,
  _cassava,
]);
const _leaves = _Food(_whiteRice, Color(0xFF5F7C35), Color(0xFF7A3F22), [
  Color(0xFFC8402A),
]);
const _millet = _Food(Color(0xFFDDBB78), Color(0xFFB9532D), Color(0xFF6E3820), [
  _carrot,
  _green,
]);
const _stew = _Food(_whiteRice, Color(0xFFC4552E), Color(0xFF7A3A20), [
  _carrot,
  _cassava,
  _green,
]);

_Food? _foodFor(String? dishName) {
  if (dishName == null) return null;
  final name = dishName
      .toLowerCase()
      .replaceAll(RegExp('[éèêë]'), 'e')
      .replaceAll(RegExp('[àâ]'), 'a');
  bool has(List<String> words) => words.any(name.contains);

  if (has(['couscous', 'thiere', 'cere'])) return _millet;
  if (has(['yassa'])) return _yassa;
  if (has(['mafe', 'maafe'])) return _mafe;
  if (has(['kandia', 'kandja', 'mbuum', 'mboum', 'epinard', 'feuille'])) {
    return _leaves;
  }
  if (has(['thieb', 'ceeb', 'thiebou', 'riz gras', 'jollof'])) return _redRice;
  return _stew;
}

/// `String.hashCode` peut changer d'un lancement à l'autre : pas celui-ci.
int _stableHash(String value) {
  var hash = 7;
  for (final unit in value.codeUnits) {
    hash = (hash * 31 + unit) & 0x3FFFFFFF;
  }
  return hash;
}

class _DishPainter extends CustomPainter {
  const _DishPainter({required this.food, required this.seed});

  final _Food? food;
  final int seed;

  // Nappe et émail du bol, assortis deux à deux
  static const _cloths = [
    (Color(0xFFF4C66A), Color(0xFF1F5B8F)),
    (Color(0xFFE59A7C), Color(0xFF7E2D19)),
    (Color(0xFFA9CDB4), Color(0xFFB4462A)),
    (Color(0xFFA8C8DE), Color(0xFFD9922E)),
    (Color(0xFFE8B4A0), Color(0xFF247A4D)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final (cloth, enamel) = _cloths[seed % _cloths.length];
    final random = math.Random(seed);
    final r = size.shortestSide * 0.43;
    final center = size.center(Offset.zero);

    canvas.drawRect(Offset.zero & size, Paint()..color = cloth);
    _paintCloth(canvas, size, r);

    // Ombre portée puis bol émaillé
    canvas.drawCircle(
      center + Offset(r * 0.05, r * 0.12),
      r,
      Paint()
        ..color = const Color(0x402B1A14)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.09),
    );
    canvas.drawCircle(center, r, Paint()..color = enamel);
    canvas.drawCircle(
      center,
      r * 0.92,
      Paint()..color = const Color(0xFFFFFBF4),
    );
    canvas.drawCircle(
      center,
      r * 0.8,
      Paint()..color = const Color(0xFFEDE2D2),
    );

    final content = food;
    if (content == null) return;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(random.nextDouble() * math.pi * 2);
    _paintFood(canvas, content, r * 0.77, random);
    canvas.restore();
  }

  /// Motif de nappe : des anneaux réguliers, ton sur ton.
  void _paintCloth(Canvas canvas, Size size, double r) {
    final step = r * 0.62;
    final paint = Paint()
      ..color = const Color(0x38FFFFFF)
      ..style = PaintingStyle.stroke
      ..strokeWidth = r * 0.07;
    var row = 0;
    for (var y = 0.0; y < size.height + step; y += step) {
      final shift = row.isEven ? 0.0 : step / 2;
      for (var x = shift; x < size.width + step; x += step) {
        canvas.drawCircle(Offset(x, y), r * 0.17, paint);
      }
      row++;
    }
  }

  void _paintFood(Canvas canvas, _Food food, double r, math.Random random) {
    canvas.drawCircle(Offset.zero, r, Paint()..color = food.grain);

    // Grains
    final light = Paint()
      ..color = const Color(0x59FFFFFF)
      ..strokeWidth = r * 0.035
      ..strokeCap = StrokeCap.round;
    final dark = Paint()
      ..color = const Color(0x24522A10)
      ..strokeWidth = r * 0.035
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 150; i++) {
      final angle = random.nextDouble() * math.pi * 2;
      final distance = math.sqrt(random.nextDouble()) * r * 0.93;
      final at = Offset.fromDirection(angle, distance);
      final half = Offset.fromDirection(
        random.nextDouble() * math.pi,
        r * 0.025,
      );
      canvas.drawLine(at - half, at + half, i.isEven ? light : dark);
    }

    final sauce = food.sauce;
    if (sauce != null) {
      final path = Path();
      for (var i = 0; i <= 40; i++) {
        final angle = i / 40 * math.pi * 2;
        final wave = 0.6 + 0.05 * math.sin(angle * 3) + 0.03 * math.cos(angle * 5);
        final at = Offset.fromDirection(angle, r * wave) + Offset(r * 0.12, 0);
        i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
      }
      canvas.drawPath(path..close(), Paint()..color = sauce);
    }

    // Légumes en couronne autour de la pièce principale
    for (var i = 0; i < 5; i++) {
      final color = food.vegetables[i % food.vegetables.length];
      final angle = 0.7 + i * math.pi * 2 / 5;
      _paintPiece(
        canvas,
        Offset.fromDirection(angle, r * 0.52) + Offset(r * 0.06, 0),
        Size(r * 0.42, r * 0.19),
        angle + 1.2,
        color,
      );
    }
    _paintPiece(
      canvas,
      Offset(r * 0.06, 0),
      Size(r * 0.72, r * 0.4),
      0.35,
      food.main,
    );
  }

  void _paintPiece(
    Canvas canvas,
    Offset at,
    Size size,
    double angle,
    Color color,
  ) {
    canvas.save();
    canvas.translate(at.dx, at.dy);
    canvas.rotate(angle);
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: size.width,
      height: size.height,
    );
    final radius = Radius.circular(size.height * 0.48);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect.shift(Offset(size.height * 0.06, size.height * 0.14)),
        radius,
      ),
      Paint()..color = const Color(0x33401A08),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, radius),
      Paint()..color = color,
    );
    // Reflet
    canvas.drawLine(
      Offset(-size.width * 0.26, -size.height * 0.2),
      Offset(size.width * 0.12, -size.height * 0.2),
      Paint()
        ..color = const Color(0x47FFFFFF)
        ..strokeWidth = size.height * 0.13
        ..strokeCap = StrokeCap.round,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _DishPainter oldDelegate) =>
      oldDelegate.food != food || oldDelegate.seed != seed;
}
