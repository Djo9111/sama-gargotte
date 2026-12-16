import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import '../models/gargote.dart';
import 'common.dart';

/// Carte d'une gargote dans la liste d'accueil : sobre, lisible et tactile.
class GargoteCard extends StatelessWidget {
  const GargoteCard({super.key, required this.gargote, required this.onTap});

  final GargoteSummary gargote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final special = gargote.todaySpecial;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.softShadow,
      ),
      child: PressableScale(
        onTap: onTap,
        borderRadius: 18,
        child: Padding(
          padding: const EdgeInsets.all(10),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: SizedBox(
                    width: 100,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 100),
                      child: GargotePhoto(
                        url: gargote.coverPhotoUrl,
                        useCoverFallback: true,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  gargote.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.ink,
                                    letterSpacing: -0.2,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              RatingLabel(
                                rating: gargote.rating,
                                compact: true,
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.near_me_outlined,
                                size: 13.5,
                                color: AppTheme.inkSoft,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '${gargote.quartier} · ${formatDistance(gargote.distanceM)}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: AppTheme.inkSoft,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      if (special == null)
                        const Text(
                          'Plat du jour non renseigné',
                          style: TextStyle(
                            color: AppTheme.inkMuted,
                            fontSize: 12.5,
                            fontStyle: FontStyle.italic,
                          ),
                        )
                      else
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.sand,
                            borderRadius: BorderRadius.circular(11),
                            border: Border.all(
                              color: AppTheme.border.withValues(alpha: 0.7),
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                special.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppTheme.ink,
                                  decoration:
                                      special.isConfirmed &&
                                          special.status ==
                                              SpecialStatus.soldOut
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Text(
                                    formatPrice(special.priceFcfa),
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.primary,
                                    ),
                                  ),
                                  const Spacer(),
                                  StatusBadge(special: special),
                                ],
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Squelette de carte pendant le chargement initial.
class GargoteCardSkeleton extends StatelessWidget {
  const GargoteCardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return ShimmerPulse(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.border),
        ),
        child: const Row(
          children: [
            SkeletonBox(width: 100, height: 102, radius: 13),
            SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: SkeletonBox(height: 16, radius: 6)),
                      SizedBox(width: 16),
                      SkeletonBox(width: 44, height: 18, radius: 6),
                    ],
                  ),
                  SizedBox(height: 8),
                  SkeletonBox(width: 130, height: 12, radius: 6),
                  SizedBox(height: 14),
                  SkeletonBox(height: 44, radius: 10),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
