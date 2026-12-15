import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_theme.dart';
import '../models/gargote.dart';

/// Étoiles en lecture seule, demi-étoile comprise : 4,5 → ★★★★⯪.
class StarRow extends StatelessWidget {
  const StarRow({super.key, required this.value, this.size = 16});

  final double value;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          Icon(
            value >= i
                ? Icons.star_rounded
                : value >= i - 0.5
                ? Icons.star_half_rounded
                : Icons.star_outline_rounded,
            size: size,
            color: AppTheme.accent,
          ),
      ],
    );
  }
}

/// « ★ 4,5 (32 avis) », ou « Pas encore d'avis ».
class RatingLabel extends StatelessWidget {
  const RatingLabel({super.key, required this.rating, this.compact = false});

  final RatingSummary rating;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final average = rating.average;
    if (average == null) {
      return const Text(
        'Pas encore d\'avis',
        style: TextStyle(color: AppTheme.inkSoft, fontSize: 13),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (compact)
          const Icon(Icons.star_rounded, size: 16, color: AppTheme.accent)
        else
          StarRow(value: average),
        const SizedBox(width: 4),
        Text(
          '${formatRating(average)} (${rating.count} avis)',
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ],
    );
  }
}

Color statusColor(SpecialStatus status) => switch (status) {
  SpecialStatus.available => AppTheme.available,
  SpecialStatus.almostGone => AppTheme.almostGone,
  SpecialStatus.soldOut => AppTheme.soldOut,
};

/// Pastille de disponibilité du plat du jour.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.special});

  final TodaySpecial special;

  @override
  Widget build(BuildContext context) {
    // Plat du programme non confirmé : on ne promet pas qu'il est prêt
    final color = special.isConfirmed
        ? statusColor(special.status)
        : AppTheme.inkSoft;
    final label = special.isConfirmed ? special.status.label : 'Prévu';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Photo distante avec un fond de remplacement, pendant le chargement
/// comme en cas d'absence ou d'erreur.
class GargotePhoto extends StatelessWidget {
  const GargotePhoto({
    super.key,
    required this.url,
    this.icon = Icons.restaurant,
  });

  final String? url;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: AppTheme.accentSoft,
      alignment: Alignment.center,
      child: Icon(icon, color: AppTheme.accent, size: 36),
    );

    final link = url;
    if (link == null) return placeholder;

    return Image.network(
      link,
      fit: BoxFit.cover,
      loadingBuilder: (context, child, progress) =>
          progress == null ? child : placeholder,
      errorBuilder: (context, error, stackTrace) => placeholder,
    );
  }
}
