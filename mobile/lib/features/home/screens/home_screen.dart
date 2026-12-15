import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';

import '../../../core/location/location_service.dart';
import '../../../core/theme/app_theme.dart';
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
    if (query.isEmpty) return _gargotes;
    return _gargotes.where((g) => g.searchText.contains(query)).toList();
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
    // Une note a pu être donnée sur la fiche : la moyenne a changé
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sama Gargotte'),
        actions: const [SwitchRoleButton(), _AccountButton()],
      ),
      body: RefreshIndicator(
        onRefresh: () => _load(refreshPosition: true),
        child: CustomScrollView(
          // Toujours défilable, pour que le geste « tirer pour actualiser »
          // marche aussi quand la liste est vide ou en erreur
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
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'On mange quoi aujourd\'hui ?',
            style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _query = value),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Plat, gargote, quartier...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _query.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Effacer',
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _query = '');
                      },
                    ),
            ),
          ),
          const SizedBox(height: 12),
          // Wrap et non Row : sur un écran étroit, les rayons passent à la
          // ligne au lieu de déborder
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Padding(
                padding: EdgeInsets.only(right: 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.near_me, size: 18, color: AppTheme.primary),
                    SizedBox(width: 6),
                    Text(
                      'Autour de moi',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
              for (final radius in _radiusOptions)
                ChoiceChip(
                  label: Text('${radius ~/ 1000} km'),
                  selected: radius == _radiusM,
                  showCheckmark: false,
                  visualDensity: VisualDensity.compact,
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                  onSelected: _loading ? null : (_) => _setRadius(radius),
                ),
            ],
          ),
        ],
      ),
    );
  }

  List<Widget> _body() {
    if (_loading && _gargotes.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: CircularProgressIndicator()),
        ),
      ];
    }

    if (_error != null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _Message(
            icon: Icons.location_off_outlined,
            text: _error!,
            action: 'Réessayer',
            onAction: () => _load(refreshPosition: true),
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
          child: _Message(
            icon: Icons.restaurant_outlined,
            text: nothingAround
                ? 'Aucune gargote dans un rayon de ${_radiusM ~/ 1000} km.'
                : 'Aucun résultat pour « ${_query.trim()} ».',
            action: nothingAround && _radiusM < _radiusOptions.last
                ? 'Chercher plus loin'
                : null,
            onAction: () => _setRadius(_radiusOptions.last),
          ),
        ),
      ];
    }

    return [
      if (_loading)
        const SliverToBoxAdapter(child: LinearProgressIndicator(minHeight: 2)),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        sliver: SliverList.separated(
          itemCount: visible.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, index) => GargoteCard(
            gargote: visible[index],
            onTap: () => _openGargote(visible[index]),
          ),
        ),
      ),
    ];
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.text,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 48, color: AppTheme.inkSoft),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppTheme.inkSoft),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onAction, child: Text(action!)),
          ],
        ],
      ),
    );
  }
}

/// Connexion ou déconnexion, dans la barre du haut.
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
            return TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => const LoginScreen(returnToCaller: true),
                ),
              ),
              child: const Text('Se connecter'),
            );
          case AuthStatus.authenticated:
            return PopupMenuButton<String>(
              tooltip: 'Mon compte',
              icon: const Icon(Icons.account_circle_outlined),
              onSelected: (_) => auth.logout(),
              itemBuilder: (_) => [
                PopupMenuItem<String>(
                  enabled: false,
                  child: Text(auth.user?.fullName ?? ''),
                ),
                const PopupMenuItem<String>(
                  value: 'logout',
                  child: Text('Se déconnecter'),
                ),
              ],
            );
        }
      },
    );
  }
}
