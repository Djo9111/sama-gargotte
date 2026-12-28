import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import '../models/gargote.dart';
import 'common.dart';

/// Vrai quand on peut manger le plat du jour maintenant : confirmé par la
/// gargote et pas encore épuisé.
bool isReadyToServe(GargoteSummary gargote) {
  final special = gargote.todaySpecial;
  return special != null &&
      special.isConfirmed &&
      special.status != SpecialStatus.soldOut;
}

/// Grande carte : le plat prêt d'abord, la gargote ensuite.
class ReadyDishCard extends StatelessWidget {
  const ReadyDishCard({super.key, required this.gargote, required this.onTap});

  final GargoteSummary gargote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final special = gargote.todaySpecial!;

    return _CardFrame(
      radius: 24,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9.5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GargotePhoto(
                  url: special.photoUrl ?? gargote.coverPhotoUrl,
                  dishName: special.name,
                  seed: gargote.id,
                ),
                Positioned(
                  left: 12,
                  top: 12,
                  child: StatusBadge(special: special),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        special.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.title,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Padding(
                      padding: const EdgeInsets.only(top: 3),
                      child: Text(
                        formatPrice(special.priceFcfa),
                        style: AppTheme.heading.copyWith(
                          color: AppTheme.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: _PlaceLine(gargote: gargote)),
                    const SizedBox(width: 8),
                    RatingLabel(rating: gargote.rating, compact: true),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Ligne compacte : plat prévu, épuisé ou non renseigné.
class GargoteCard extends StatelessWidget {
  const GargoteCard({super.key, required this.gargote, required this.onTap});

  final GargoteSummary gargote;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final special = gargote.todaySpecial;
    final soldOut =
        special != null &&
        special.isConfirmed &&
        special.status == SpecialStatus.soldOut;

    return _CardFrame(
      radius: 18,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 92,
                height: 92,
                child: Opacity(
                  opacity: soldOut ? 0.5 : 1,
                  child: GargotePhoto(
                    url: special?.photoUrl ?? gargote.coverPhotoUrl,
                    dishName: special?.name,
                    seed: gargote.id,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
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
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      RatingLabel(rating: gargote.rating, compact: true),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${gargote.quartier}, à ${formatDistance(gargote.distanceM)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppTheme.inkSoft,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (special == null)
                    const Text(
                      'Plat du jour non renseigné',
                      style: TextStyle(color: AppTheme.inkMuted, fontSize: 14),
                    )
                  else ...[
                    Text(
                      '${special.name}, ${formatPrice(special.priceFcfa)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.ink,
                      ),
                    ),
                    const SizedBox(height: 6),
                    StatusBadge(special: special),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaceLine extends StatelessWidget {
  const _PlaceLine({required this.gargote});

  final GargoteSummary gargote;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          gargote.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AppTheme.ink,
          ),
        ),
        Text(
          '${gargote.quartier}, à ${formatDistance(gargote.distanceM)}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 14, color: AppTheme.inkSoft),
        ),
      ],
    );
  }
}

class _CardFrame extends StatelessWidget {
  const _CardFrame({
    required this.radius,
    required this.onTap,
    required this.child,
  });

  final double radius;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: onTap,
      borderRadius: radius,
      // Ink : l'ondulation du toucher reste visible au-dessus du fond
      child: Ink(
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(radius),
          border: Border.all(color: AppTheme.border),
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius - 1),
          child: child,
        ),
      ),
    );
  }
}

/// Squelette affiché pendant le premier chargement.
class GargoteCardSkeleton extends StatelessWidget {
  const GargoteCardSkeleton({super.key, this.large = false});

  final bool large;

  @override
  Widget build(BuildContext context) {
    return ShimmerPulse(
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(large ? 24 : 18),
          border: Border.all(color: AppTheme.border),
        ),
        child: large
            ? const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(height: 180, radius: 16),
                  SizedBox(height: 14),
                  SkeletonBox(width: 190, height: 24),
                  SizedBox(height: 10),
                  SkeletonBox(width: 130, height: 14),
                  SizedBox(height: 6),
                ],
              )
            : const Row(
                children: [
                  SkeletonBox(width: 92, height: 92, radius: 12),
                  SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonBox(width: 140, height: 16),
                        SizedBox(height: 10),
                        SkeletonBox(width: 100, height: 12),
                        SizedBox(height: 14),
                        SkeletonBox(height: 14),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
