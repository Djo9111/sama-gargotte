import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/location/location_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../gargotes/data/gargotes_repository.dart';
import '../../gargotes/models/gargote.dart';
import '../../gargotes/screens/gargote_detail_screen.dart';
import '../../gargotes/widgets/gargote_card.dart';
import 'account_tab.dart';

/// Espace client : les gargotes autour de soi, et le compte.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        body: SafeArea(
          bottom: false,
          child: IndexedStack(
            index: _tab,
            children: const [_NearbyTab(), AccountTab()],
          ),
        ),
        bottomNavigationBar: DecoratedBox(
          decoration: const BoxDecoration(
            border: Border(top: BorderSide(color: AppTheme.border)),
          ),
          child: NavigationBar(
            selectedIndex: _tab,
            onDestinationSelected: (index) => setState(() => _tab = index),
            destinations: const [
              NavigationDestination(
                icon: Icon(Icons.restaurant_rounded),
                label: 'Manger',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Mon compte',
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Les gargotes à proximité : d'abord les plats prêts, puis les autres.
class _NearbyTab extends StatefulWidget {
  const _NearbyTab();

  @override
  State<_NearbyTab> createState() => _NearbyTabState();
}

class _NearbyTabState extends State<_NearbyTab> {
  static const _radiusOptions = [1000, 3000, 10000];

  final _repository = GargotesRepository();
  final _searchController = TextEditingController();

  Position? _position;
  int _radiusM = 3000;
  bool _onlyAvailable = false;
  List<GargoteSummary> _gargotes = const [];
  bool _loading = true;
  String? _error;
  bool _locationFailed = false;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _load(refreshPosition: true);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load({bool refreshPosition = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      if (refreshPosition || _position == null) {
        _position = await LocationService.currentPosition();
      }
      final position = _position!;
      final gargotes = await _repository.nearby(
        latitude: position.latitude,
        longitude: position.longitude,
        radiusM: _radiusM,
      );
      if (!mounted) return;
      setState(() {
        _gargotes = gargotes;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _locationFailed =
            error is LocationFailure || error is TimeoutException;
        _error = error is TimeoutException
            ? 'Votre position n\'a pas pu être trouvée. '
                  'Placez-vous à découvert, puis réessayez.'
            : error.toString();
        _loading = false;
      });
    }
  }

  void _setRadius(int radius) {
    if (radius == _radiusM) return;
    _radiusM = radius;
    _load();
  }

  List<GargoteSummary> get _visible {
    final query = _query.trim().toLowerCase();
    return _gargotes.where((g) {
      if (_onlyAvailable && !isReadyToServe(g)) return false;
      if (query.isEmpty) return true;
      return g.searchText.contains(query);
    }).toList();
  }

  Future<void> _openGargote(GargoteSummary gargote) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GargoteDetailScreen(
          gargoteId: gargote.id,
          distanceM: gargote.distanceM,
        ),
      ),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: () => _load(refreshPosition: true),
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        slivers: [
          SliverToBoxAdapter(child: _header()),
          ..._body(),
        ],
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              BrandMark(size: 36),
              SizedBox(width: 10),
              Expanded(child: Text('Sama Gargotte', style: AppTheme.heading)),
            ],
          ),
          const SizedBox(height: 22),
          const Text('On mange quoi aujourd\'hui ?', style: AppTheme.display),
          const SizedBox(height: 18),
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Plat, gargote ou quartier…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Effacer',
                      icon: const Icon(Icons.close_rounded, size: 20),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final radius in _radiusOptions) ...[
                  _FilterPill(
                    icon: radius == _radiusM ? Icons.near_me_rounded : null,
                    label: '${radius ~/ 1000} km',
                    selected: radius == _radiusM,
                    enabled: !_loading,
                    onTap: () => _setRadius(radius),
                  ),
                  const SizedBox(width: 8),
                ],
                Container(
                  width: 1,
                  height: 20,
                  margin: const EdgeInsets.only(right: 8),
                  color: AppTheme.borderStrong,
                ),
                _FilterPill(
                  icon: Icons.check_circle_outline_rounded,
                  label: 'Plat prêt',
                  selected: _onlyAvailable,
                  selectedColor: AppTheme.available,
                  enabled: true,
                  onTap: () => setState(() => _onlyAvailable = !_onlyAvailable),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _body() {
    if (_loading && _gargotes.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
          sliver: SliverList.separated(
            itemCount: 4,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (_, index) => GargoteCardSkeleton(large: index == 0),
          ),
        ),
      ];
    }

    if (_error != null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyStateView(
            icon: _locationFailed
                ? Icons.location_off_outlined
                : Icons.cloud_off_outlined,
            title: _locationFailed
                ? 'Position introuvable'
                : 'Chargement impossible',
            message: _error!,
            action: OutlinedButton.icon(
              onPressed: () => _load(refreshPosition: true),
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Réessayer'),
            ),
          ),
        ),
      ];
    }

    final visible = _visible;
    if (visible.isEmpty) {
      final nothingAround = _gargotes.isEmpty;
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyStateView(
            icon: Icons.restaurant_outlined,
            title: nothingAround
                ? 'Aucune gargote à proximité'
                : 'Aucun résultat',
            message: nothingAround
                ? 'Aucune gargote trouvée dans un rayon de ${_radiusM ~/ 1000} km.'
                : _onlyAvailable
                ? 'Aucune gargote avec un plat confirmé disponible pour ce filtre.'
                : 'Aucun résultat pour « ${_query.trim()} ».',
            action: nothingAround && _radiusM < _radiusOptions.last
                ? OutlinedButton.icon(
                    onPressed: () => _setRadius(_radiusOptions.last),
                    icon: const Icon(Icons.radar_rounded, size: 18),
                    label: const Text('Élargir à 10 km'),
                  )
                : _onlyAvailable
                ? TextButton(
                    onPressed: () => setState(() => _onlyAvailable = false),
                    child: const Text('Voir toutes les gargotes'),
                  )
                : null,
          ),
        ),
      ];
    }

    final ready = visible.where(isReadyToServe).toList();
    final others = visible.where((g) => !isReadyToServe(g)).toList();

    return [
      if (_loading)
        const SliverToBoxAdapter(
          child: LinearProgressIndicator(minHeight: 2, color: AppTheme.primary),
        ),
      if (ready.isNotEmpty) ...[
        _sectionTitle('Prêt à servir', ready.length),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.separated(
            itemCount: ready.length,
            separatorBuilder: (_, _) => const SizedBox(height: 16),
            itemBuilder: (context, index) => ReadyDishCard(
              gargote: ready[index],
              onTap: () => _openGargote(ready[index]),
            ),
          ),
        ),
      ],
      if (others.isNotEmpty) ...[
        _sectionTitle(
          ready.isEmpty ? 'Autour de vous' : 'Autres gargotes',
          others.length,
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          sliver: SliverList.separated(
            itemCount: others.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (context, index) => GargoteCard(
              gargote: others[index],
              onTap: () => _openGargote(others[index]),
            ),
          ),
        ),
      ],
      const SliverToBoxAdapter(child: SizedBox(height: 28)),
    ];
  }

  Widget _sectionTitle(String title, int count) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 18, 16, 2),
        child: SectionHeader(title: title, count: count),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    this.icon,
    required this.label,
    required this.selected,
    this.selectedColor = AppTheme.primary,
    required this.enabled,
    required this.onTap,
  });

  final IconData? icon;
  final String label;
  final bool selected;
  final Color selectedColor;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final bg = selected ? selectedColor : AppTheme.surface;
    final fg = selected ? Colors.white : AppTheme.ink;
    final border = selected ? selectedColor : AppTheme.border;

    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(24),
        side: BorderSide(color: border),
      ),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(24),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(
                  icon,
                  size: 15,
                  color: selected ? Colors.white : AppTheme.inkSoft,
                ),
                const SizedBox(width: 5),
              ],
              Text(
                label,
                style: TextStyle(
                  color: fg,
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
