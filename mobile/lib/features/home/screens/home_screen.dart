import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/location/location_service.dart';
import '../../../core/storage/app_role.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/auth_controller.dart';
import '../../auth/screens/login_screen.dart';
import '../../gargotes/data/gargotes_repository.dart';
import '../../gargotes/models/gargote.dart';
import '../../gargotes/screens/gargote_detail_screen.dart';
import '../../gargotes/widgets/gargote_card.dart';
import '../../welcome/switch_role_button.dart';

/// Accueil client : les gargotes autour de soi et leur plat du jour.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const _radiusOptions = [1000, 3000, 10000];

  final _repository = GargotesRepository();
  final _searchController = TextEditingController();

  Position? _position;
  int _radiusM = 3000;
  bool _onlyAvailable = false;
  List<GargoteSummary> _gargotes = const [];
  bool _loading = true;
  String? _error;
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
        _error = error.toString();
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
      if (_onlyAvailable) {
        final special = g.todaySpecial;
        if (special == null ||
            !special.isConfirmed ||
            special.status == SpecialStatus.soldOut) {
          return false;
        }
      }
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
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: const Row(
          children: [
            BrandMark(size: 32),
            SizedBox(width: 10),
            Flexible(
              child: Text(
                'Sama Gargotte',
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: const [
          SwitchRoleButton(),
          SizedBox(width: 4),
          _AccountButton(),
          SizedBox(width: 10),
        ],
      ),
      body: RefreshIndicator(
        color: AppTheme.primary,
        onRefresh: () => _load(refreshPosition: true),
        child: CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(child: _header()),
            ..._body(),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'On mange quoi aujourd\'hui ?',
            style: TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              color: AppTheme.ink,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 14),
          DecoratedBox(
            decoration: const BoxDecoration(boxShadow: AppTheme.softShadow),
            child: TextField(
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
            itemBuilder: (_, _) => const GargoteCardSkeleton(),
          ),
        ),
      ];
    }

    if (_error != null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyStateView(
            icon: Icons.location_off_outlined,
            title: 'Localisation indisponible',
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

    return [
      if (_loading)
        const SliverToBoxAdapter(
          child: LinearProgressIndicator(minHeight: 2, color: AppTheme.primary),
        ),
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 2, 18, 8),
          child: Text(
            '${visible.length} gargote${visible.length > 1 ? 's' : ''} autour de vous',
            style: const TextStyle(
              fontSize: 12.5,
              fontWeight: FontWeight.w600,
              color: AppTheme.inkSoft,
            ),
          ),
        ),
      ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
        sliver: SliverList.separated(
          itemCount: visible.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) => GargoteCard(
            gargote: visible[index],
            onTap: () => _openGargote(visible[index]),
          ),
        ),
      ),
    ];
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
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7.5),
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
                  fontSize: 13,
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

/// Connexion ou menu du compte client, dans la barre du haut.
class _AccountButton extends StatelessWidget {
  const _AccountButton();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AuthController.instance,
      builder: (context, _) {
        final auth = AuthController.instance;
        switch (auth.status) {
          case AuthStatus.checking:
            return const SizedBox.shrink();
          case AuthStatus.unauthenticated:
            return TextButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const LoginScreen(returnToCaller: true),
                ),
              ),
              icon: const Icon(Icons.person_outline_rounded, size: 18),
              label: const Text('Connexion'),
            );
          case AuthStatus.authenticated:
            return PopupMenuButton<String>(
              tooltip: 'Mon compte',
              icon: Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppTheme.primarySoft,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppTheme.primary.withValues(alpha: 0.2),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  _initialOf(auth.user?.fullName),
                  style: const TextStyle(
                    color: AppTheme.primary,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ),
              onSelected: (value) {
                if (value == 'switch') {
                  AppRoleController.instance.choose(null);
                } else if (value == 'logout') {
                  auth.logout();
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem<String>(
                  enabled: false,
                  child: Text(
                    auth.user?.fullName ?? 'Mon compte',
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppTheme.ink,
                    ),
                  ),
                ),
                const PopupMenuDivider(),
                const PopupMenuItem<String>(
                  value: 'switch',
                  child: Row(
                    children: [
                      Icon(Icons.swap_horiz_rounded, size: 18),
                      SizedBox(width: 10),
                      Text('Changer d\'espace'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'logout',
                  child: Row(
                    children: [
                      Icon(
                        Icons.logout_rounded,
                        size: 18,
                        color: AppTheme.soldOut,
                      ),
                      SizedBox(width: 10),
                      Text(
                        'Se déconnecter',
                        style: TextStyle(color: AppTheme.soldOut),
                      ),
                    ],
                  ),
                ),
              ],
            );
        }
      },
    );
  }

  String _initialOf(String? name) {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return 'U';
    return trimmed.characters.first.toUpperCase();
  }
}
