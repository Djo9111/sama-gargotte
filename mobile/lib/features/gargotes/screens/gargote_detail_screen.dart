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
      bottomNavigationBar: _ContactBar(gargote: gargote, onOpen: _open),
      body: RefreshIndicator(
        color: AppTheme.primary,
        onRefresh: _load,
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            _buildSliverAppBar(gargote),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
              sliver: SliverList.list(
                children: [
                  _identity(gargote),
                  const SizedBox(height: 20),
                  TodayBoard(special: gargote.todaySpecial),
                  ..._practicalInfo(gargote),
                  const SizedBox(height: 28),
                  SectionHeader(title: 'Menu', count: gargote.menuItems.length),
                  _menuSection(gargote.menuItems),
                  const SizedBox(height: 28),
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
      expandedHeight: 300,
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
      // Le contenu remonte sur la photo avec un bord arrondi
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(26),
        child: Container(
          height: 27,
          decoration: const BoxDecoration(
            color: AppTheme.sand,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
        ),
      ),
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            GargotePhoto(
              url: gargote.coverPhotoUrl ?? gargote.todaySpecial?.photoUrl,
              dishName: gargote.todaySpecial?.name,
              seed: gargote.id,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x59000000),
                    Colors.transparent,
                    Colors.transparent,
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
        Text(gargote.name, style: AppTheme.display),
        const SizedBox(height: 6),
        Wrap(
          spacing: 16,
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
                  distance == null
                      ? gargote.quartier
                      : '${gargote.quartier}, à ${formatDistance(distance)}',
                  style: const TextStyle(
                    color: AppTheme.inkSoft,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            InkWell(
              onTap: _rate,
              borderRadius: BorderRadius.circular(8),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: RatingLabel(rating: gargote.rating),
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// Horaires, adresse et présentation, sous le plat du jour.
  List<Widget> _practicalInfo(GargoteDetail gargote) {
    final hours = gargote.openingHours;
    final address = gargote.address;
    final description = gargote.description?.trim() ?? '';
    return [
      if (hours != null) ...[
        const SizedBox(height: 18),
        _infoLine(Icons.schedule_rounded, hours),
      ],
      if (address != null) ...[
        const SizedBox(height: 12),
        _infoLine(Icons.place_outlined, address),
      ],
      if (description.isNotEmpty) ...[
        const SizedBox(height: 16),
        Text(
          description,
          style: const TextStyle(
            color: AppTheme.inkSoft,
            fontSize: 16,
            height: 1.45,
          ),
        ),
      ],
    ];
  }

  Widget _infoLine(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 20, color: AppTheme.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppTheme.ink,
              fontSize: 14,
              fontWeight: FontWeight.w500,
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
        minimumSize: const Size(44, 44),
      ),
      icon: Icon(icon, size: 20),
    );
  }
}

/// Contact toujours sous le pouce : appeler, écrire, y aller.
class _ContactBar extends StatelessWidget {
  const _ContactBar({required this.gargote, required this.onOpen});

  static const _padding = EdgeInsets.symmetric(horizontal: 10);

  final GargoteDetail gargote;
  final ValueChanged<Uri> onOpen;

  void _directions() => onOpen(
    Uri.https('www.google.com', '/maps/dir/', {
      'api': '1',
      'destination': '${gargote.latitude},${gargote.longitude}',
    }),
  );

  Widget _label(String text) =>
      Text(text, maxLines: 1, overflow: TextOverflow.ellipsis);

  @override
  Widget build(BuildContext context) {
    final whatsapp = gargote.whatsappNumber?.trim() ?? '';

    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppTheme.surface,
        border: Border(top: BorderSide(color: AppTheme.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(padding: _padding),
                  onPressed: () =>
                      onOpen(Uri(scheme: 'tel', path: gargote.phoneNumber)),
                  icon: const Icon(Icons.call_rounded, size: 20),
                  label: _label('Appeler'),
                ),
              ),
              const SizedBox(width: 10),
              if (whatsapp.isEmpty)
                Expanded(
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(padding: _padding),
                    onPressed: _directions,
                    icon: const Icon(Icons.directions_outlined, size: 20),
                    label: _label('Itinéraire'),
                  ),
                )
              else ...[
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      padding: _padding,
                      backgroundColor: AppTheme.available,
                    ),
                    onPressed: () => onOpen(
                      Uri.parse(
                        'https://wa.me/${whatsapp.replaceAll('+', '')}',
                      ),
                    ),
                    icon: const Icon(Icons.forum_rounded, size: 20),
                    label: _label('WhatsApp'),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton(
                  tooltip: 'Itinéraire',
                  onPressed: _directions,
                  style: IconButton.styleFrom(
                    foregroundColor: AppTheme.ink,
                    fixedSize: const Size(52, 52),
                    side: const BorderSide(color: AppTheme.borderStrong),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  icon: const Icon(Icons.directions_outlined, size: 22),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// L'ardoise : le plat du jour écrit en grand, comme à l'entrée du resto.
class TodayBoard extends StatelessWidget {
  const TodayBoard({super.key, required this.special});

  final TodaySpecial? special;

  @override
  Widget build(BuildContext context) {
    final current = special;

    if (current == null) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.surfaceMuted,
          borderRadius: BorderRadius.circular(20),
        ),
        child: const Text(
          'Le plat du jour n\'est pas encore renseigné. '
          'Appelez la gargote pour savoir ce qu\'elle sert.',
          style: TextStyle(color: AppTheme.inkSoft, fontSize: 16),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.board,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Plat du jour',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.boardSoft,
                  ),
                ),
              ),
              StatusBadge(special: current),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      current.name,
                      style: AppTheme.display.copyWith(color: Colors.white),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      formatPrice(current.priceFcfa),
                      style: AppTheme.title.copyWith(
                        color: AppTheme.boardPrice,
                      ),
                    ),
                  ],
                ),
              ),
              if (current.photoUrl != null) ...[
                const SizedBox(width: 14),
                ClipOval(
                  child: SizedBox(
                    width: 84,
                    height: 84,
                    child: GargotePhoto(
                      url: current.photoUrl,
                      dishName: current.name,
                      seed: current.menuItemId,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (!current.isConfirmed) ...[
            const SizedBox(height: 16),
            const AlertBanner(
              tone: BannerTone.warning,
              message:
                  'Prévu au programme, pas encore confirmé aujourd\'hui. '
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
                width: 64,
                height: 64,
                child: GargotePhoto(
                  url: item.photoUrl,
                  dishName: item.name,
                  seed: item.id,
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
                      fontSize: 16,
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
                        fontSize: 12,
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
                    fontSize: 12,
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
