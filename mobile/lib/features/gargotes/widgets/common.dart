import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/dish_art.dart';
import '../models/gargote.dart';

/// Étoiles vectorielles en lecture seule, demi-étoile comprise.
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

/// Note moyenne et nombre d'avis, ou mention discrète quand il n'y en a pas.
class RatingLabel extends StatelessWidget {
  const RatingLabel({super.key, required this.rating, this.compact = false});

  final RatingSummary rating;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final average = rating.average;
    if (average == null) {
      if (compact) {
        return Container(
          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
          decoration: BoxDecoration(
            color: AppTheme.surfaceMuted,
            borderRadius: BorderRadius.circular(8),
          ),
          child: const Text(
            'Nouveau',
            style: TextStyle(
              color: AppTheme.inkSoft,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
      }
      return const Text(
        'Pas encore d\'avis',
        style: TextStyle(color: AppTheme.inkSoft, fontSize: 14),
      );
    }

    if (compact) {
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: AppTheme.accentSoft,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.star_rounded, size: 14, color: AppTheme.accent),
            const SizedBox(width: 3),
            Text(
              formatRating(average),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
              ),
            ),
          ],
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        StarRow(value: average),
        const SizedBox(width: 6),
        Text(
          '${formatRating(average)} (${rating.count} avis)',
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppTheme.ink,
          ),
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

Color statusSoftColor(SpecialStatus status) => switch (status) {
  SpecialStatus.available => AppTheme.availableSoft,
  SpecialStatus.almostGone => AppTheme.almostGoneSoft,
  SpecialStatus.soldOut => AppTheme.soldOutSoft,
};

IconData statusIcon(SpecialStatus status) => switch (status) {
  SpecialStatus.available => Icons.check_circle_rounded,
  SpecialStatus.almostGone => Icons.timelapse_rounded,
  SpecialStatus.soldOut => Icons.remove_circle_outline_rounded,
};

/// Pastille de disponibilité du plat du jour avec icône vectorielle.
class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.special});

  final TodaySpecial special;

  @override
  Widget build(BuildContext context) {
    final confirmed = special.isConfirmed;
    final fg = confirmed ? statusColor(special.status) : AppTheme.inkSoft;
    final bg = confirmed
        ? statusSoftColor(special.status)
        : AppTheme.surfaceMuted;
    final icon = confirmed
        ? statusIcon(special.status)
        : Icons.schedule_rounded;
    final label = confirmed ? special.status.label : 'Prévu';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: fg),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

/// Photo distante avec fondu ; sans photo, un bol dessiné selon le plat.
class GargotePhoto extends StatelessWidget {
  const GargotePhoto({
    super.key,
    required this.url,
    this.dishName,
    this.seed = '',
  });

  final String? url;

  /// Plat à dessiner s'il n'y a pas de photo (null : bol vide).
  final String? dishName;

  /// Identifiant de la gargote ou du plat : fixe les couleurs du dessin.
  final String seed;

  @override
  Widget build(BuildContext context) {
    final fallback = DishArt(dishName: dishName, seed: seed);

    final link = url;
    if (link == null || link.isEmpty) return fallback;

    return Image.network(
      link,
      fit: BoxFit.cover,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) {
        if (wasSynchronouslyLoaded) return child;
        return AnimatedOpacity(
          opacity: frame == null ? 0 : 1,
          duration: const Duration(milliseconds: 260),
          child: child,
        );
      },
      errorBuilder: (_, _, _) => fallback,
    );
  }
}
