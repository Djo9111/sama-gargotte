import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import '../data/gargotes_repository.dart';
import '../models/gargote.dart';
import '../widgets/common.dart';
import 'rating_sheet.dart';

/// Fiche complète d'une gargote : plat du jour, contact, menu et avis.
class GargoteDetailScreen extends StatefulWidget {
  const GargoteDetailScreen({
    super.key,
    required this.gargoteId,
    this.distanceM,
  });

  final String gargoteId;
  final int? distanceM;

  @override
  State<GargoteDetailScreen> createState() => _GargoteDetailScreenState();
}

class _GargoteDetailScreenState extends State<GargoteDetailScreen> {
  final _repository = GargotesRepository();

  GargoteDetail? _gargote;
  ReviewPage? _reviews;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final results = await Future.wait([
        _repository.detail(widget.gargoteId),
        _repository.reviews(widget.gargoteId),
      ]);
      if (!mounted) return;
      setState(() {
        _gargote = results[0] as GargoteDetail;
        _reviews = results[1] as ReviewPage;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    }
  }

  Future<void> _open(Uri uri) async {
    final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Impossible d\'ouvrir ce lien')),
      );
    }
  }

  void _share(GargoteDetail gargote) {
    final special = gargote.todaySpecial;
    final specialLine = special != null
        ? '\nPlat du jour : ${special.name} (${formatPrice(special.priceFcfa)})'
        : '';
    final mapsUrl =
        'https://www.google.com/maps/search/?api=1&query=${gargote.latitude},${gargote.longitude}';
    SharePlus.instance.share(
      ShareParams(
        text:
            '${gargote.name} — ${gargote.quartier}$specialLine\n'
            'Tél : ${gargote.phoneNumber}\n$mapsUrl',
      ),
    );
  }

  Future<void> _rate() async {
    final gargote = _gargote;
    if (gargote == null) return;

    final changed = await showRatingSheet(context, gargote);
    if (changed == true) _load();
  }

  @override
  Widget build(BuildContext context) {
    final gargote = _gargote;

    if (gargote == null) {
      return Scaffold(
        appBar: AppBar(),
        body: _error == null
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.primary),
              )
            : EmptyStateView(
                icon: Icons.cloud_off_outlined,
                title: 'Chargement impossible',
                message: _error!,
                action: OutlinedButton.icon(
                  onPressed: _load,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Réessayer'),
                ),
              ),
      );
    }

    return Scaffold(
      body: RefreshIndicator(
        color: AppTheme.primary,
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            _buildSliverAppBar(gargote),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 18, 16, 36),
              sliver: SliverList.list(
                children: [
                  _identity(gargote),
                  const SizedBox(height: 18),
                  _contactButtons(gargote),
                  const SizedBox(height: 22),
                  _TodaySpecialCard(special: gargote.todaySpecial),
                  const SizedBox(height: 26),
                  SectionHeader(
                    title: 'Menu',
                    count: gargote.menuItems.length,
                  ),
                  _menuSection(gargote.menuItems),
                  const SizedBox(height: 26),
                  _reviewsSection(gargote),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSliverAppBar(GargoteDetail gargote) {
    return SliverAppBar(
      expandedHeight: 230,
      pinned: true,
      leadingWidth: 56,
      leading: Padding(
        padding: const EdgeInsets.only(left: 12),
        child: Center(
          child: _GlassCircleButton(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Retour',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 12),
          child: Center(
            child: _GlassCircleButton(
              icon: Icons.share_outlined,
              tooltip: 'Partager',
              onPressed: () => _share(gargote),
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            GargotePhoto(
              url: gargote.coverPhotoUrl,
              useCoverFallback: true,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x59000000),
                    Colors.transparent,
                    Color(0x38000000),
                  ],
                  stops: [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _identity(GargoteDetail gargote) {
    final distance = widget.distanceM;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          gargote.name,
          style: const TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w800,
            color: AppTheme.ink,
            letterSpacing: -0.5,
          ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.near_me_outlined,
                  size: 15,
                  color: AppTheme.inkSoft,
                ),
                const SizedBox(width: 4),
                Text(
                  [
                    gargote.quartier,
                    if (distance != null) formatDistance(distance),
                  ].join(' · '),
                  style: const TextStyle(
                    color: AppTheme.inkSoft,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const Text('·', style: TextStyle(color: AppTheme.inkMuted)),
            InkWell(
              onTap: _rate,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: RatingLabel(rating: gargote.rating),
              ),
            ),
          ],
        ),
        if (gargote.openingHours != null || gargote.address != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppTheme.border),
            ),
            child: Column(
              children: [
                if (gargote.openingHours != null)
                  _infoLine(Icons.schedule_rounded, gargote.openingHours!),
                if (gargote.openingHours != null && gargote.address != null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(),
                  ),
                if (gargote.address != null)
                  _infoLine(Icons.place_outlined, gargote.address!),
              ],
            ),
          ),
        ],
        if (gargote.description != null &&
            gargote.description!.trim().isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            gargote.description!,
            style: const TextStyle(
              color: AppTheme.inkSoft,
              fontSize: 14,
              height: 1.45,
            ),
          ),
        ],
      ],
    );
  }

  Widget _infoLine(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 17, color: AppTheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppTheme.ink,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _contactButtons(GargoteDetail gargote) {
    final whatsapp = gargote.whatsappNumber;
    return Row(
      children: [
        Expanded(
          child: _ContactButton(
            icon: Icons.call_rounded,
            label: 'Appeler',
            primary: true,
            onPressed: () =>
                _open(Uri(scheme: 'tel', path: gargote.phoneNumber)),
          ),
        ),
        if (whatsapp != null && whatsapp.trim().isNotEmpty) ...[
          const SizedBox(width: 10),
          Expanded(
            child: _ContactButton(
              icon: Icons.forum_outlined,
              label: 'WhatsApp',
              iconColor: AppTheme.available,
              onPressed: () => _open(
                Uri.parse('https://wa.me/${whatsapp.replaceAll('+', '')}'),
              ),
            ),
          ),
        ],
        const SizedBox(width: 10),
        Expanded(
          child: _ContactButton(
            icon: Icons.directions_outlined,
            label: 'Itinéraire',
            onPressed: () => _open(
              Uri.https('www.google.com', '/maps/dir/', {
                'api': '1',
                'destination': '${gargote.latitude},${gargote.longitude}',
              }),
            ),
          ),
        ),
      ],
    );
  }

  Widget _menuSection(List<MenuItem> items) {
    if (items.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppTheme.border),
        ),
        child: const Text(
          'Le menu n\'est pas encore renseigné.',
          style: TextStyle(color: AppTheme.inkSoft),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.softShadow,
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(indent: 16, endIndent: 16),
            _MenuRow(item: items[i]),
          ],
        ],
      ),
    );
  }

  Widget _reviewsSection(GargoteDetail gargote) {
    final reviews = _reviews?.items ?? const <Review>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Avis',
          count: gargote.rating.count,
          trailing: TextButton.icon(
            onPressed: _rate,
            icon: const Icon(Icons.star_outline_rounded, size: 18),
            label: const Text('Donner mon avis'),
          ),
        ),
        if (reviews.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppTheme.border),
            ),
            child: const Text(
              'Pas encore d\'avis. Soyez le premier à partager votre expérience.',
              style: TextStyle(color: AppTheme.inkSoft),
            ),
          )
        else
          Column(
            children: [
              for (var i = 0; i < reviews.length; i++) ...[
                if (i > 0) const SizedBox(height: 10),
                _ReviewTile(review: reviews[i]),
              ],
            ],
          ),
      ],
    );
  }
}

class _GlassCircleButton extends StatelessWidget {
  const _GlassCircleButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.92),
        foregroundColor: AppTheme.ink,
        minimumSize: const Size(38, 38),
      ),
      icon: Icon(icon, size: 20),
    );
  }
}

class _ContactButton extends StatelessWidget {
  const _ContactButton({
    required this.icon,
    required this.label,
    required this.onPressed,
    this.primary = false,
    this.iconColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;
  final bool primary;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    final fg = primary ? Colors.white : AppTheme.ink;
    return Material(
      color: primary ? AppTheme.primary : AppTheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: primary ? AppTheme.primary : AppTheme.border,
        ),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: 20,
                color: primary ? Colors.white : (iconColor ?? AppTheme.primary),
              ),
              const SizedBox(height: 5),
              Text(
                label,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TodaySpecialCard extends StatelessWidget {
  const _TodaySpecialCard({required this.special});

  final TodaySpecial? special;

  @override
  Widget build(BuildContext context) {
    final current = special;

    if (current == null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.surfaceMuted,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.border),
        ),
        child: const Row(
          children: [
            Icon(
              Icons.restaurant_menu_rounded,
              size: 20,
              color: AppTheme.inkSoft,
            ),
            SizedBox(width: 10),
            Expanded(
              child: Text(
                'Plat du jour non renseigné aujourd\'hui.',
                style: TextStyle(color: AppTheme.inkSoft),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.accent.withValues(alpha: 0.45)),
        boxShadow: AppTheme.softShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppTheme.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.local_fire_department_rounded,
                      size: 13,
                      color: AppTheme.primary,
                    ),
                    SizedBox(width: 4),
                    Text(
                      'PLAT DU JOUR',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.8,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              StatusBadge(special: current),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              if (current.photoUrl != null) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: SizedBox(
                    width: 60,
                    height: 60,
                    child: GargotePhoto(url: current.photoUrl),
                  ),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      current.name,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.ink,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      formatPrice(current.priceFcfa),
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.primary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (!current.isConfirmed) ...[
            const SizedBox(height: 12),
            const AlertBanner(
              tone: BannerTone.warning,
              message:
                  'Plat prévu au programme, pas encore confirmé aujourd\'hui. '
                  'Appelez pour vous en assurer.',
            ),
          ],
        ],
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.item});

  final MenuItem item;

  @override
  Widget build(BuildContext context) {
    final dimmed = !item.isAvailable;
    return Opacity(
      opacity: dimmed ? 0.55 : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(11),
              child: SizedBox(
                width: 50,
                height: 50,
                child: GargotePhoto(
                  url: item.photoUrl,
                  icon: Icons.dinner_dining_outlined,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: AppTheme.ink,
                    ),
                  ),
                  if (item.description != null &&
                      item.description!.trim().isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      item.description!,
                      style: const TextStyle(
                        color: AppTheme.inkSoft,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                  if (dimmed) ...[
                    const SizedBox(height: 3),
                    const Text(
                      'Indisponible',
                      style: TextStyle(
                        color: AppTheme.soldOut,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              formatPrice(item.priceFcfa),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 14,
                color: AppTheme.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReviewTile extends StatelessWidget {
  const _ReviewTile({required this.review});

  final Review review;

  @override
  Widget build(BuildContext context) {
    final date = review.updatedAt;
    final dateText =
        '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
    final initial = review.authorName.trim().isEmpty
        ? 'C'
        : review.authorName.trim().characters.first.toUpperCase();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppTheme.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 15,
                backgroundColor: AppTheme.accentSoft,
                child: Text(
                  initial,
                  style: const TextStyle(
                    color: AppTheme.primaryDark,
                    fontWeight: FontWeight.w800,
                    fontSize: 12.5,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      review.authorName,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    StarRow(value: review.stars.toDouble(), size: 13.5),
                  ],
                ),
              ),
              Text(
                dateText,
                style: const TextStyle(color: AppTheme.inkMuted, fontSize: 12),
              ),
            ],
          ),
          if (review.comment != null && review.comment!.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              review.comment!,
              style: const TextStyle(color: AppTheme.ink, height: 1.4),
            ),
          ],
        ],
      ),
    );
  }
}
