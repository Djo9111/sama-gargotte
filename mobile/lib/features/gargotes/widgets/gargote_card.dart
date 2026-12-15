import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_theme.dart';
import '../models/gargote.dart';
import 'common.dart';

/// Carte de l'accueil : photo, nom, distance, plat du jour et note.
class GargoteCard extends StatelessWidget {
  const GargoteCard({super.key, required this.gargote, required this.onTap});

  final GargoteSummary gargote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final special = gargote.todaySpecial;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        // La photo prend toute la hauteur de la carte, quelle que soit
        // la longueur du texte à côté
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: 104,
                child: GargotePhoto(url: gargote.coverPhotoUrl),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        gargote.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${gargote.quartier} · ${formatDistance(gargote.distanceM)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppTheme.inkSoft,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (special == null)
                        const Text(
                          'Plat du jour non renseigné',
                          style: TextStyle(
                            color: AppTheme.inkSoft,
                            fontSize: 13,
                            fontStyle: FontStyle.italic,
                          ),
                        )
                      else ...[
                        Text(
                          '${special.name} · ${formatPrice(special.priceFcfa)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                            decoration:
                                special.isConfirmed &&
                                    special.status == SpecialStatus.soldOut
                                ? TextDecoration.lineThrough
                                : null,
                          ),
                        ),
                        const SizedBox(height: 4),
                        StatusBadge(special: special),
                      ],
                      const SizedBox(height: 6),
                      RatingLabel(rating: gargote.rating, compact: true),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
