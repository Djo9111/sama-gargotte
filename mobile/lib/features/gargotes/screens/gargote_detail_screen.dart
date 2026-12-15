import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/format.dart';
import '../../../core/theme/app_theme.dart';
import '../data/gargotes_repository.dart';
import '../models/gargote.dart';
import '../widgets/common.dart';
import 'rating_sheet.dart';

/// Fiche d'une gargote : plat du jour, contact, menu et avis.
class GargoteDetailScreen extends StatefulWidget {
  const GargoteDetailScreen({
    super.key,
    required this.gargoteId,
    this.distanceM,
  });

  final String gargoteId;

  /// Connue depuis l'accueil ; la fiche seule ne la calcule pas.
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
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(_error!, textAlign: TextAlign.center),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: _load,
                        child: const Text('Réessayer'),
                      ),
                    ],
                  ),
                ),
        ),
      );
    }

    return Scaffold(
      body: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(
          slivers: [
            SliverAppBar(
              expandedHeight: 220,
              pinned: true,
              flexibleSpace: FlexibleSpaceBar(
                background: GargotePhoto(url: gargote.coverPhotoUrl),
              ),
            ),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              sliver: SliverList.list(
                children: [
                  _identity(gargote),
                  const SizedBox(height: 16),
                  _contactButtons(gargote),
                  const SizedBox(height: 20),
                  _TodaySpecialCard(special: gargote.todaySpecial),
                  const SizedBox(height: 24),
                  _sectionTitle('Menu'),
                  if (gargote.menuItems.isEmpty)
                    const Text(
                      'Le menu n\'est pas encore renseigné.',
                      style: TextStyle(color: AppTheme.inkSoft),
                    )
                  else
                    for (final item in gargote.menuItems) _MenuRow(item: item),
                  const SizedBox(height: 24),
                  _reviewsSection(gargote),
                ],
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
          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 4),
        Text(
          [
            gargote.quartier,
            if (distance != null) formatDistance(distance),
          ].join(' · '),
          style: const TextStyle(color: AppTheme.inkSoft),
        ),
        const SizedBox(height: 8),
        RatingLabel(rating: gargote.rating),
        if (gargote.openingHours != null) ...[
          const SizedBox(height: 8),
          _infoLine(Icons.schedule, gargote.openingHours!),
        ],
        if (gargote.address != null) ...[
          const SizedBox(height: 4),
          _infoLine(Icons.place_outlined, gargote.address!),
        ],
        if (gargote.description != null) ...[
          const SizedBox(height: 12),
          Text(gargote.description!),
        ],
      ],
    );
  }

  Widget _infoLine(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: AppTheme.inkSoft),
        const SizedBox(width: 6),
        Expanded(
          child: Text(text, style: const TextStyle(color: AppTheme.inkSoft)),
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
            icon: Icons.call,
            label: 'Appeler',
            onPressed: () =>
                _open(Uri(scheme: 'tel', path: gargote.phoneNumber)),
          ),
        ),
        if (whatsapp != null) ...[
          const SizedBox(width: 8),
          Expanded(
            child: _ContactButton(
              icon: Icons.chat,
              label: 'WhatsApp',
              // wa.me attend le numéro sans « + »
              onPressed: () => _open(
                Uri.parse('https://wa.me/${whatsapp.replaceAll('+', '')}'),
              ),
            ),
          ),
        ],
        const SizedBox(width: 8),
        Expanded(
          child: _ContactButton(
            icon: Icons.directions,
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

  Widget _sectionTitle(String text, {Widget? trailing}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  Widget _reviewsSection(GargoteDetail gargote) {
    final reviews = _reviews?.items ?? const <Review>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle(
          'Avis',
          trailing: TextButton.icon(
            onPressed: _rate,
            icon: const Icon(Icons.star_outline_rounded),
            label: const Text('Noter'),
          ),
        ),
        if (reviews.isEmpty)
          const Text(
            'Pas encore d\'avis. Soyez le premier à noter cette gargote.',
            style: TextStyle(color: AppTheme.inkSoft),
          )
        else
          for (final review in reviews) _ReviewTile(review: review),
      ],
    );
  }
}

class _ContactButton extends StatelessWidget {
  const _ContactButton({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(64),
        padding: const EdgeInsets.symmetric(horizontal: 4),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 12)),
        ],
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

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.accentSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: current == null
          ? const Text(
              'Plat du jour non renseigné aujourd\'hui.',
              style: TextStyle(fontStyle: FontStyle.italic),
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'PLAT DU JOUR',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                    color: AppTheme.primary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  current.name,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    Text(
                      formatPrice(current.priceFcfa),
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(width: 10),
                    StatusBadge(special: current),
                  ],
                ),
                if (!current.isConfirmed) ...[
                  const SizedBox(height: 8),
                  const Text(
                    'Plat prévu au programme, pas encore confirmé aujourd\'hui. '
                    'Appelez pour vous en assurer.',
                    style: TextStyle(color: AppTheme.inkSoft, fontSize: 13),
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
      opacity: dimmed ? 0.5 : 1,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            if (item.photoUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 52,
                  height: 52,
                  child: GargotePhoto(
                    url: item.photoUrl,
                    icon: Icons.ramen_dining,
                  ),
                ),
              ),
              const SizedBox(width: 12),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.name,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (item.description != null)
                    Text(
                      item.description!,
                      style: const TextStyle(
                        color: AppTheme.inkSoft,
                        fontSize: 13,
                      ),
                    ),
                  if (dimmed)
                    const Text(
                      'Indisponible',
                      style: TextStyle(color: AppTheme.soldOut, fontSize: 12),
                    ),
                ],
              ),
            ),
            Text(
              formatPrice(item.priceFcfa),
              style: const TextStyle(fontWeight: FontWeight.w600),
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

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                review.authorName,
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(width: 8),
              StarRow(value: review.stars.toDouble(), size: 14),
              const Spacer(),
              Text(
                dateText,
                style: const TextStyle(color: AppTheme.inkSoft, fontSize: 12),
              ),
            ],
          ),
          if (review.comment != null) ...[
            const SizedBox(height: 4),
            Text(review.comment!),
          ],
        ],
      ),
    );
  }
}
