import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/app_role.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/auth_controller.dart';
import '../../auth/screens/login_screen.dart';
import '../../auth/screens/register_screen.dart';
import '../../gargotes/models/gargote.dart';
import '../../gargotes/screens/gargote_detail_screen.dart';
import '../../gargotes/widgets/common.dart';
import '../../welcome/switch_role_button.dart';
import '../data/owner_repository.dart';
import '../models/my_gargote.dart';
import 'gargote_form_screen.dart';
import 'menu_item_sheet.dart';
import 'photo_picker.dart';
import '../../auth/widgets/google_sign_in_button.dart';

/// Espace restaurateur : inscription de la gargote, gestion du plat du jour,
/// du programme hebdomadaire et du menu.
class OwnerScreen extends StatefulWidget {
  const OwnerScreen({super.key});

  @override
  State<OwnerScreen> createState() => _OwnerScreenState();
}

class _OwnerScreenState extends State<OwnerScreen> {
  final _auth = AuthController.instance;
  final _repository = OwnerRepository();

  MyGargote? _gargote;
  bool _loaded = false;
  bool _loading = false;
  bool _busy = false;
  int _tab = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onAuthChanged();
    });
  }

  @override
  void dispose() {
    _auth.removeListener(_onAuthChanged);
    super.dispose();
  }

  void _onAuthChanged() {
    if (_auth.status == AuthStatus.authenticated) {
      if (!_loaded && !_loading) _load();
    } else {
      setState(() {
        _gargote = null;
        _loaded = false;
      });
    }
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final gargote = await _repository.fetch();
      if (!mounted) return;
      setState(() {
        _gargote = gargote;
        _loaded = true;
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(Future<void> Function() action, {String? done}) async {
    setState(() => _busy = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await action();
      if (done != null) {
        messenger.showSnackBar(SnackBar(content: Text(done)));
      }
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      await _load();
      if (mounted) setState(() => _busy = false);
    }
  }

  // ---------------------------------------------------------------------------
  // Actions
  // ---------------------------------------------------------------------------

  Future<void> _openForm() async {
    final saved = await Navigator.of(context).push<MyGargote>(
      MaterialPageRoute(builder: (_) => GargoteFormScreen(existing: _gargote)),
    );
    if (saved != null && mounted) setState(() => _gargote = saved);
  }

  Future<void> _changeCover() async {
    final path = await pickPhoto(context);
    if (path == null) return;
    await _run(() => _repository.uploadCover(path), done: 'Photo mise à jour');
  }

  Future<void> _setPublished(bool value) => _run(
    () => _repository.update({'is_published': value}),
    done: value
        ? 'Votre gargote est visible par les clients'
        : 'Votre gargote est masquée',
  );

  Future<void> _setStatus(SpecialStatus status) => _run(
    () => _repository.setToday(status: status),
    done: 'Plat du jour : ${status.label.toLowerCase()}',
  );

  Future<void> _chooseToday(MyGargote gargote) async {
    final choice = await _pickDish(
      gargote,
      title: 'Choisir le plat du jour',
      currentId: gargote.detail.todaySpecial?.menuItemId,
      noneLabel: 'Pas de plat du jour aujourd\'hui',
    );
    if (choice == null) return;
    final id = choice.menuItemId;
    await _run(
      () => id == null
          ? _repository.clearToday()
          : _repository.setToday(
              menuItemId: id,
              status: SpecialStatus.available,
            ),
    );
  }

  Future<void> _chooseWeekly(MyGargote gargote, int weekday) async {
    final choice = await _pickDish(
      gargote,
      title: 'Plat du ${weekdayNames[weekday].toLowerCase()}',
      currentId: gargote.specialFor(weekday)?.menuItemId,
      noneLabel: 'Aucun plat prévu ce jour',
    );
    if (choice == null) return;
    final id = choice.menuItemId;
    await _run(
      () => id == null
          ? _repository.clearWeekly(weekday)
          : _repository.setWeekly(weekday, id),
    );
  }

  Future<void> _editItem([MenuItem? item]) async {
    final changed = await showMenuItemSheet(context, item: item);
    if (changed == true) await _load();
  }

  Future<void> _changeItemPhoto(MenuItem item) async {
    final path = await pickPhoto(context);
    if (path == null) return;
    await _run(
      () => _repository.uploadItemPhoto(item.id, path),
      done: 'Photo du plat mise à jour',
    );
  }

  Future<void> _setItemAvailable(MenuItem item, bool value) =>
      _run(() => _repository.updateItem(item.id, {'is_available': value}));

  Future<_DishChoice?> _pickDish(
    MyGargote gargote, {
    required String title,
    required String? currentId,
    required String noneLabel,
  }) {
    return showModalBottomSheet<_DishChoice>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontFamily: AppTheme.fontDisplay,
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink,
                    letterSpacing: -0.3,
                  ),
                ),
              ),
              for (final item in gargote.detail.menuItems)
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  leading: ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: SizedBox(
                      width: 44,
                      height: 44,
                      child: GargotePhoto(
                        url: item.photoUrl,
                        dishName: item.name,
                        seed: item.id,
                      ),
                    ),
                  ),
                  title: Text(
                    item.name,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: Text(
                    formatPrice(item.priceFcfa),
                    style: const TextStyle(color: AppTheme.inkSoft),
                  ),
                  trailing: item.id == currentId
                      ? const Icon(
                          Icons.check_circle_rounded,
                          color: AppTheme.primary,
                        )
                      : null,
                  onTap: () => Navigator.of(context).pop(_DishChoice(item.id)),
                ),
              if (currentId != null) ...[
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                  child: Divider(),
                ),
                ListTile(
                  contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                  leading: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppTheme.soldOutSoft,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    alignment: Alignment.center,
                    child: const Icon(
                      Icons.remove_circle_outline_rounded,
                      color: AppTheme.soldOut,
                    ),
                  ),
                  title: Text(
                    noneLabel,
                    style: const TextStyle(
                      color: AppTheme.soldOut,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () =>
                      Navigator.of(context).pop(const _DishChoice(null)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Affichage
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _auth,
      builder: (context, _) {
        final gargote = _gargote;
        return Scaffold(
          appBar: AppBar(
            titleSpacing: 16,
            title: Text(
              gargote?.detail.name ?? 'Ma gargote',
              overflow: TextOverflow.ellipsis,
            ),
            actions: [
              if (gargote != null)
                IconButton(
                  tooltip: 'Voir comme un client',
                  icon: const Icon(Icons.visibility_outlined, size: 22),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          GargoteDetailScreen(gargoteId: gargote.detail.id),
                    ),
                  ),
                ),
              if (_auth.status == AuthStatus.unauthenticated)
                const SwitchRoleButton(),
              if (_auth.status == AuthStatus.authenticated)
                PopupMenuButton<String>(
                  tooltip: 'Mon compte',
                  icon: Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: AppTheme.primarySoft,
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.primary.withValues(alpha: 0.2),
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _initialOf(_auth.user?.fullName),
                      style: const TextStyle(
                        color: AppTheme.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 14,
                      ),
                    ),
                  ),
                  onSelected: (value) {
                    if (value == 'edit') {
                      _openForm();
                    } else if (value == 'switch') {
                      AppRoleController.instance.choose(null);
                    } else if (value == 'logout') {
                      _auth.logout();
                    }
                  },
                  itemBuilder: (_) => [
                    PopupMenuItem<String>(
                      enabled: false,
                      child: Text(
                        _auth.user?.fullName ?? 'Mon compte',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.ink,
                        ),
                      ),
                    ),
                    const PopupMenuDivider(),
                    if (gargote != null)
                      PopupMenuItem<String>(
                        value: 'edit',
                        enabled: !_busy,
                        child: const Row(
                          children: [
                            Icon(Icons.edit_outlined, size: 18),
                            SizedBox(width: 10),
                            Text('Modifier la fiche'),
                          ],
                        ),
                      ),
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
                ),
              const SizedBox(width: 8),
            ],
            bottom: _busy
                ? const PreferredSize(
                    preferredSize: Size.fromHeight(3),
                    child: LinearProgressIndicator(
                      minHeight: 3,
                      color: AppTheme.primary,
                    ),
                  )
                : null,
          ),
          body: _body(),
          floatingActionButton:
              gargote != null &&
                  _tab == 2 &&
                  gargote.detail.menuItems.isNotEmpty
              ? FloatingActionButton.extended(
                  onPressed: _busy ? null : () => _editItem(),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Ajouter un plat'),
                )
              : null,
          bottomNavigationBar: gargote == null ? null : _navigation(),
        );
      },
    );
  }

  String _initialOf(String? name) {
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty) return 'R';
    return trimmed.characters.first.toUpperCase();
  }

  Widget _body() {
    switch (_auth.status) {
      case AuthStatus.checking:
        return const Center(
          child: CircularProgressIndicator(color: AppTheme.primary),
        );
      case AuthStatus.unauthenticated:
        return const _OwnerOnboardingCard(isAuthenticated: false);
      case AuthStatus.authenticated:
        break;
    }

    final gargote = _gargote;
    if (gargote == null) {
      if (!_loaded) {
        return _error == null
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
              );
      }
      return _OwnerOnboardingCard(
        isAuthenticated: true,
        onCreateGargote: _openForm,
      );
    }

    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: _load,
      child: ListView(
        // Une clé par onglet : chacun garde sa position de défilement
        key: PageStorageKey('owner-tab-$_tab'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(16, 8, 16, _tab == 2 ? 96 : 32),
        children: switch (_tab) {
          0 => _todayTab(gargote),
          1 => _weekTab(gargote),
          _ => _menuTab(gargote),
        },
      ),
    );
  }

  Widget _navigation() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: AppTheme.border)),
      ),
      child: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_rounded),
            label: 'Aujourd\'hui',
          ),
          NavigationDestination(
            icon: Icon(Icons.date_range_rounded),
            label: 'Semaine',
          ),
          NavigationDestination(
            icon: Icon(Icons.restaurant_menu_rounded),
            label: 'Menu',
          ),
        ],
      ),
    );
  }

  List<Widget> _todayTab(MyGargote gargote) => [
    _TodayCard(
      special: gargote.detail.todaySpecial,
      hasMenu: gargote.detail.menuItems.isNotEmpty,
      busy: _busy,
      onStatus: _setStatus,
      onChoose: () => _chooseToday(gargote),
      onOpenMenu: () => setState(() => _tab = 2),
    ),
    const SizedBox(height: 28),
    const SectionHeader(title: 'Ce que voient les clients'),
    _headerCard(gargote),
  ];

  List<Widget> _weekTab(MyGargote gargote) => [
    const Text('Programme de la semaine', style: AppTheme.title),
    const SizedBox(height: 8),
    Text(
      gargote.detail.menuItems.isEmpty
          ? 'Ajoutez d\'abord vos plats dans l\'onglet Menu.'
          : 'Chaque matin, le plat prévu s\'affiche automatiquement. '
                'Il vous suffit de confirmer qu\'il est disponible.',
      style: const TextStyle(color: AppTheme.inkSoft, fontSize: 16),
    ),
    const SizedBox(height: 18),
    _weeklyCard(gargote),
  ];

  List<Widget> _menuTab(MyGargote gargote) => [
    const Text('Mon menu', style: AppTheme.title),
    const SizedBox(height: 8),
    if (gargote.detail.menuItems.isNotEmpty) ...[
      const Text(
        'Touchez un plat pour le modifier, ou sa photo pour la changer.',
        style: TextStyle(color: AppTheme.inkSoft, fontSize: 16),
      ),
      const SizedBox(height: 18),
    ],
    _menuCard(gargote.detail.menuItems),
  ];

  Widget _headerCard(MyGargote gargote) {
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.softShadow,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(
            aspectRatio: 16 / 8.5,
            child: Stack(
              fit: StackFit.expand,
              children: [
                GargotePhoto(
                  url: gargote.detail.coverPhotoUrl,
                  dishName: gargote.detail.todaySpecial?.name,
                  seed: gargote.detail.id,
                ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Colors.transparent, Color(0x55000000)],
                      stops: [0.45, 1.0],
                    ),
                  ),
                ),
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: Material(
                    color: Colors.white.withValues(alpha: 0.94),
                    borderRadius: BorderRadius.circular(24),
                    child: InkWell(
                      onTap: _busy ? null : _changeCover,
                      borderRadius: BorderRadius.circular(24),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 7.5,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.photo_camera_outlined,
                              size: 17,
                              color: AppTheme.ink,
                            ),
                            const SizedBox(width: 6),
                            Text(
                              gargote.detail.coverPhotoUrl == null
                                  ? 'Ajouter une photo'
                                  : 'Modifier la photo',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        gargote.detail.name,
                        style: const TextStyle(
                          fontFamily: AppTheme.fontDisplay,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          const Icon(
                            Icons.place_outlined,
                            size: 14,
                            color: AppTheme.inkSoft,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              gargote.detail.quartier,
                              style: const TextStyle(
                                color: AppTheme.inkSoft,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                RatingLabel(rating: gargote.detail.rating, compact: true),
              ],
            ),
          ),
          const Divider(indent: 16, endIndent: 16),
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            title: Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: gargote.isPublished
                        ? AppTheme.available
                        : AppTheme.inkMuted,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 8),
                const Text(
                  'Visible par les clients',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ],
            ),
            subtitle: Text(
              gargote.isPublished
                  ? 'Votre gargote apparaît dans les recherches'
                  : 'Masquée temporairement',
              style: const TextStyle(fontSize: 12, color: AppTheme.inkSoft),
            ),
            value: gargote.isPublished,
            onChanged: _busy ? null : _setPublished,
          ),
        ],
      ),
    );
  }

  Widget _weeklyCard(MyGargote gargote) {
    final enabled = !_busy && gargote.detail.menuItems.isNotEmpty;
    return Container(
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppTheme.border),
        boxShadow: AppTheme.softShadow,
      ),
      child: Column(
        children: [
          for (var weekday = 0; weekday < 7; weekday++) ...[
            if (weekday > 0) const Divider(indent: 16, endIndent: 16),
            _weeklyRow(gargote, weekday, enabled: enabled),
          ],
        ],
      ),
    );
  }

  Widget _weeklyRow(MyGargote gargote, int weekday, {required bool enabled}) {
    final special = gargote.specialFor(weekday);
    final isToday = DateTime.now().weekday - 1 == weekday;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      enabled: enabled,
      onTap: () => _chooseWeekly(gargote, weekday),
      leading: Container(
        width: 52,
        height: 52,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: isToday ? AppTheme.primary : AppTheme.surfaceMuted,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          weekdayNames[weekday].substring(0, 3),
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
            color: isToday ? Colors.white : AppTheme.ink,
          ),
        ),
      ),
      title: Text(
        special?.name ?? 'Aucun plat prévu',
        style: TextStyle(
          color: special != null ? AppTheme.ink : AppTheme.inkMuted,
          fontWeight: special != null ? FontWeight.w700 : FontWeight.w500,
          fontSize: 16,
        ),
      ),
      subtitle: Text(
        isToday ? '${weekdayNames[weekday]}, aujourd\'hui' : weekdayNames[weekday],
        style: const TextStyle(color: AppTheme.inkSoft, fontSize: 14),
      ),
      trailing: Icon(
        special == null ? Icons.add_rounded : Icons.chevron_right_rounded,
        color: AppTheme.inkMuted,
      ),
    );
  }

  Widget _menuCard(List<MenuItem> items) {
    if (items.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: AppTheme.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppTheme.border),
        ),
        child: Column(
          children: [
            const Icon(
              Icons.restaurant_menu_rounded,
              size: 28,
              color: AppTheme.inkMuted,
            ),
            const SizedBox(height: 8),
            const Text(
              'Ajoutez vos plats habituels : ils serviront à définir le plat du jour et le programme de la semaine.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.inkSoft, fontSize: 14),
            ),
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _editItem(),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Ajouter mon premier plat'),
            ),
          ],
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
            _menuRow(items[i]),
          ],
        ],
      ),
    );
  }

  Widget _menuRow(MenuItem item) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      leading: GestureDetector(
        onTap: _busy ? null : () => _changeItemPhoto(item),
        child: Stack(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 52,
                height: 52,
                child: item.photoUrl == null
                    ? Container(
                        color: AppTheme.surfaceMuted,
                        alignment: Alignment.center,
                        child: const Icon(
                          Icons.add_a_photo_outlined,
                          color: AppTheme.inkSoft,
                          size: 20,
                        ),
                      )
                    : GargotePhoto(
                        url: item.photoUrl,
                        dishName: item.name,
                        seed: item.id,
                      ),
              ),
            ),
            if (item.photoUrl != null)
              Positioned(
                right: 2,
                bottom: 2,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.photo_camera_outlined,
                    size: 11,
                    color: AppTheme.ink,
                  ),
                ),
              ),
          ],
        ),
      ),
      title: Text(
        item.name,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
      ),
      subtitle: Text(
        item.isAvailable
            ? formatPrice(item.priceFcfa)
            : '${formatPrice(item.priceFcfa)} · Indisponible',
        style: TextStyle(
          color: item.isAvailable ? AppTheme.inkSoft : AppTheme.soldOut,
          fontSize: 14,
          fontWeight: FontWeight.w500,
        ),
      ),
      trailing: Switch(
        value: item.isAvailable,
        onChanged: _busy ? null : (value) => _setItemAvailable(item, value),
      ),
      onTap: _busy ? null : () => _editItem(item),
    );
  }
}

class _DishChoice {
  const _DishChoice(this.menuItemId);
  final String? menuItemId;
}

/// Contrôle quotidien du plat du jour et de sa disponibilité en un geste.
class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.special,
    required this.hasMenu,
    required this.busy,
    required this.onStatus,
    required this.onChoose,
    required this.onOpenMenu,
  });

  final TodaySpecial? special;
  final bool hasMenu;
  final bool busy;
  final ValueChanged<SpecialStatus> onStatus;
  final VoidCallback onChoose;
  final VoidCallback onOpenMenu;

  @override
  Widget build(BuildContext context) {
    final current = special;
    final today = weekdayNames[DateTime.now().weekday - 1];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.board,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Plat du jour, ${today.toLowerCase()}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.boardSoft,
                  ),
                ),
              ),
              if (current != null) StatusBadge(special: current),
            ],
          ),
          const SizedBox(height: 12),
          if (current == null) ...[
            Text(
              hasMenu
                  ? 'Que servez-vous aujourd\'hui ?'
                  : 'Commencez par ajouter vos plats au menu',
              style: AppTheme.title.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: busy ? null : (hasMenu ? onChoose : onOpenMenu),
              icon: const Icon(Icons.restaurant_menu_rounded, size: 20),
              label: Text(
                hasMenu ? 'Choisir le plat du jour' : 'Ouvrir mon menu',
              ),
            ),
          ] else ...[
            Text(
              current.name,
              style: AppTheme.display.copyWith(color: Colors.white),
            ),
            const SizedBox(height: 6),
            Text(
              formatPrice(current.priceFcfa),
              style: AppTheme.title.copyWith(color: AppTheme.boardPrice),
            ),
            if (!current.isConfirmed) ...[
              const SizedBox(height: 10),
              const AlertBanner(
                tone: BannerTone.warning,
                message: 'Prévu au programme. Touchez « Disponible » dès qu\'il est prêt.',
              ),
            ],
            const SizedBox(height: 18),
            Row(
              children: [
                for (final status in SpecialStatus.values) ...[
                  if (status != SpecialStatus.values.first)
                    const SizedBox(width: 8),
                  Expanded(
                    child: _StatusButton(
                      status: status,
                      selected: current.isConfirmed && current.status == status,
                      onPressed: busy ? null : () => onStatus(status),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: Colors.white,
                  disabledForegroundColor: AppTheme.boardSoft,
                ),
                onPressed: busy ? null : onChoose,
                icon: const Icon(Icons.swap_vert_rounded, size: 18),
                label: const Text('Changer de plat'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusButton extends StatelessWidget {
  const _StatusButton({
    required this.status,
    required this.selected,
    required this.onPressed,
  });

  final SpecialStatus status;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final color = statusColor(status);
    final icon = statusIcon(status);

    return Material(
      color: selected ? color : const Color(0x14FFFFFF),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? color : const Color(0x3DFFFFFF),
        ),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 24, color: Colors.white),
              const SizedBox(height: 4),
              Text(
                status.label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Écran d'accueil sobre et éditorial de l'espace restaurateur (avant connexion
/// ou avant création de la fiche gargote).
class _OwnerOnboardingCard extends StatelessWidget {
  const _OwnerOnboardingCard({
    required this.isAuthenticated,
    this.onCreateGargote,
  });

  final bool isAuthenticated;
  final VoidCallback? onCreateGargote;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Container(
            decoration: BoxDecoration(
              color: AppTheme.surface,
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: AppTheme.border),
              boxShadow: AppTheme.softShadow,
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      Image.asset(
                        AppTheme.heroAsset,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          color: AppTheme.primarySoft,
                          alignment: Alignment.center,
                          child: const Icon(
                            Icons.storefront_rounded,
                            size: 48,
                            color: AppTheme.primary,
                          ),
                        ),
                      ),
                      const DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0x7718222D)],
                          ),
                        ),
                      ),
                      Positioned(
                        left: 16,
                        bottom: 14,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.storefront_rounded,
                                size: 14,
                                color: AppTheme.primary,
                              ),
                              SizedBox(width: 5),
                              Text(
                                'Espace restaurateur',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.ink,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(22),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        isAuthenticated
                            ? 'Inscrivez votre gargote'
                            : 'Faites connaître votre gargote',
                        style: const TextStyle(
                          fontFamily: AppTheme.fontDisplay,
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                          letterSpacing: -0.4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Affichez votre plat du jour et recevez directement les appels des clients autour de vous.',
                        style: TextStyle(color: AppTheme.inkSoft, height: 1.45),
                      ),
                      const SizedBox(height: 18),
                      const _BenefitRow(
                        icon: Icons.bolt_rounded,
                        text: 'Disponibilité du plat mise à jour en un geste',
                      ),
                      const SizedBox(height: 10),
                      const _BenefitRow(
                        icon: Icons.near_me_outlined,
                        text: 'Visible par les clients de votre quartier',
                      ),
                      const SizedBox(height: 10),
                      const _BenefitRow(
                        icon: Icons.call_outlined,
                        text: 'Contact direct par téléphone et WhatsApp',
                      ),
                      const SizedBox(height: 24),
                      if (isAuthenticated)
                        FilledButton.icon(
                          onPressed: onCreateGargote,
                          icon: const Icon(Icons.add_business_outlined),
                          label: const Text('Inscrire ma gargote'),
                        )
                      else ...[
                        // En premier : un seul geste, rien à retenir
                        const GoogleSignInSection(separatorFirst: false),
                        FilledButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const RegisterScreen(
                                returnToCaller: true,
                                intro:
                                    'Créez votre compte pour inscrire votre gargote. '
                                    'Votre numéro sert à vous connecter.',
                              ),
                            ),
                          ),
                          child: const Text('Créer mon compte gratuit'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  const LoginScreen(returnToCaller: true),
                            ),
                          ),
                          child: const Text('J\'ai déjà un compte'),
                        ),
                      ],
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

class _BenefitRow extends StatelessWidget {
  const _BenefitRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 30,
          height: 30,
          decoration: BoxDecoration(
            color: AppTheme.primarySoft,
            borderRadius: BorderRadius.circular(9),
          ),
          alignment: Alignment.center,
          child: Icon(icon, size: 16, color: AppTheme.primary),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: AppTheme.ink,
            ),
          ),
        ),
      ],
    );
  }
}
