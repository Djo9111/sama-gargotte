import 'package:flutter/material.dart';

import '../../../core/format.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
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

/// Onglet « Ma gargote » : connexion, inscription de la gargote, puis
/// gestion du plat du jour, du programme et du menu.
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
  String? _error;

  @override
  void initState() {
    super.initState();
    _auth.addListener(_onAuthChanged);
    // Après la première image : setState est interdit pendant initState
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
      // Déconnexion : on oublie la gargote du compte précédent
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

  /// Exécute une action du restaurateur, signale l'erreur éventuelle,
  /// puis recharge la gargote pour afficher l'état réel du serveur.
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
      title: 'Plat du jour',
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
      title: weekdayNames[weekday],
      currentId: gargote.specialFor(weekday)?.menuItemId,
      noneLabel: 'Pas de plat prévu ce jour',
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
    await _run(() => _repository.uploadItemPhoto(item.id, path));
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
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                title,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            for (final item in gargote.detail.menuItems)
              ListTile(
                title: Text(item.name),
                subtitle: Text(formatPrice(item.priceFcfa)),
                trailing: item.id == currentId
                    ? const Icon(Icons.check, color: AppTheme.primary)
                    : null,
                onTap: () => Navigator.of(context).pop(_DishChoice(item.id)),
              ),
            if (currentId != null)
              ListTile(
                leading: const Icon(Icons.block),
                title: Text(noneLabel),
                onTap: () => Navigator.of(context).pop(const _DishChoice(null)),
              ),
          ],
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
            title: const Text('Ma gargote'),
            actions: [
              if (gargote != null) ...[
                IconButton(
                  tooltip: 'Voir comme un client',
                  icon: const Icon(Icons.visibility_outlined),
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          GargoteDetailScreen(gargoteId: gargote.detail.id),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Modifier la fiche',
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: _busy ? null : _openForm,
                ),
              ],
              const SwitchRoleButton(),
              if (_auth.status == AuthStatus.authenticated)
                PopupMenuButton<void>(
                  tooltip: 'Mon compte',
                  icon: const Icon(Icons.account_circle_outlined),
                  itemBuilder: (_) => [
                    PopupMenuItem<void>(
                      enabled: false,
                      child: Text(_auth.user?.fullName ?? ''),
                    ),
                    PopupMenuItem<void>(
                      onTap: _auth.logout,
                      child: const Text('Se déconnecter'),
                    ),
                  ],
                ),
            ],
            bottom: _busy
                ? const PreferredSize(
                    preferredSize: Size.fromHeight(3),
                    child: LinearProgressIndicator(minHeight: 3),
                  )
                : null,
          ),
          body: _body(),
        );
      },
    );
  }

  Widget _body() {
    switch (_auth.status) {
      case AuthStatus.checking:
        return const Center(child: CircularProgressIndicator());
      case AuthStatus.unauthenticated:
        return const _SignInPrompt();
      case AuthStatus.authenticated:
        break;
    }

    final gargote = _gargote;
    if (gargote == null) {
      if (!_loaded) {
        return Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : _Message(
                  text: _error!,
                  action: OutlinedButton(
                    onPressed: _load,
                    child: const Text('Réessayer'),
                  ),
                ),
        );
      }
      return _Message(
        icon: Icons.storefront,
        title: 'Inscrivez votre gargote',
        text:
            'Les clients autour de vous verront votre plat du jour, '
            'votre menu et pourront vous appeler.',
        action: FilledButton(
          onPressed: _openForm,
          child: const Text('Inscrire ma gargote'),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          _cover(gargote),
          const SizedBox(height: 12),
          Text(
            gargote.detail.name,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          ),
          Text(
            gargote.detail.quartier,
            style: const TextStyle(color: AppTheme.inkSoft),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Visible par les clients'),
            subtitle: Text(
              gargote.isPublished
                  ? 'Votre gargote apparaît dans les recherches'
                  : 'Masquée : personne ne la voit',
            ),
            value: gargote.isPublished,
            onChanged: _busy ? null : _setPublished,
          ),
          const SizedBox(height: 8),
          _TodayCard(
            special: gargote.detail.todaySpecial,
            hasMenu: gargote.detail.menuItems.isNotEmpty,
            busy: _busy,
            onStatus: _setStatus,
            onChoose: () => _chooseToday(gargote),
          ),
          const SizedBox(height: 24),
          _SectionTitle('Programme de la semaine'),
          const Text(
            'Chaque matin, le plat du jour est repris de ce programme. '
            'Il vous reste à confirmer sa disponibilité.',
            style: TextStyle(color: AppTheme.inkSoft, fontSize: 13),
          ),
          const SizedBox(height: 4),
          for (var weekday = 0; weekday < 7; weekday++)
            _weeklyRow(gargote, weekday),
          const SizedBox(height: 24),
          _SectionTitle(
            'Menu',
            trailing: TextButton.icon(
              onPressed: _busy ? null : () => _editItem(),
              icon: const Icon(Icons.add),
              label: const Text('Ajouter un plat'),
            ),
          ),
          if (gargote.detail.menuItems.isEmpty)
            const Text(
              'Ajoutez vos plats : ils servent au plat du jour et au '
              'programme de la semaine.',
              style: TextStyle(color: AppTheme.inkSoft),
            )
          else
            for (final item in gargote.detail.menuItems) _menuRow(item),
        ],
      ),
    );
  }

  Widget _cover(MyGargote gargote) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Stack(
          fit: StackFit.expand,
          children: [
            GargotePhoto(url: gargote.detail.coverPhotoUrl),
            Positioned(
              right: 10,
              bottom: 10,
              child: FilledButton.tonalIcon(
                onPressed: _busy ? null : _changeCover,
                icon: const Icon(Icons.photo_camera_outlined),
                label: Text(
                  gargote.detail.coverPhotoUrl == null
                      ? 'Ajouter une photo'
                      : 'Changer la photo',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _weeklyRow(MyGargote gargote, int weekday) {
    final special = gargote.specialFor(weekday);
    final isToday = DateTime.now().weekday - 1 == weekday;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(
        weekdayNames[weekday] + (isToday ? ' (aujourd\'hui)' : ''),
        style: TextStyle(
          fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
        ),
      ),
      subtitle: Text(special?.name ?? 'Pas de plat prévu'),
      trailing: const Icon(Icons.chevron_right),
      enabled: !_busy && gargote.detail.menuItems.isNotEmpty,
      onTap: () => _chooseWeekly(gargote, weekday),
    );
  }

  Widget _menuRow(MenuItem item) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: GestureDetector(
        onTap: _busy ? null : () => _changeItemPhoto(item),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: SizedBox(
            width: 52,
            height: 52,
            child: item.photoUrl == null
                ? Container(
                    color: AppTheme.accentSoft,
                    child: const Icon(
                      Icons.add_a_photo_outlined,
                      color: AppTheme.inkSoft,
                    ),
                  )
                : GargotePhoto(url: item.photoUrl, icon: Icons.ramen_dining),
          ),
        ),
      ),
      title: Text(item.name),
      subtitle: Text(
        item.isAvailable
            ? formatPrice(item.priceFcfa)
            : '${formatPrice(item.priceFcfa)} · indisponible',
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

  /// Null : aucun plat.
  final String? menuItemId;
}

/// Plat du jour et les trois boutons de disponibilité : l'action de tous
/// les jours, donc en haut et en gros.
class _TodayCard extends StatelessWidget {
  const _TodayCard({
    required this.special,
    required this.hasMenu,
    required this.busy,
    required this.onStatus,
    required this.onChoose,
  });

  final TodaySpecial? special;
  final bool hasMenu;
  final bool busy;
  final ValueChanged<SpecialStatus> onStatus;
  final VoidCallback onChoose;

  @override
  Widget build(BuildContext context) {
    final current = special;
    final today = weekdayNames[DateTime.now().weekday - 1];

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.accentSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'PLAT DU JOUR · ${today.toUpperCase()}',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
              color: AppTheme.primary,
            ),
          ),
          const SizedBox(height: 8),
          if (current == null) ...[
            Text(
              hasMenu
                  ? 'Aucun plat du jour aujourd\'hui.'
                  : 'Ajoutez d\'abord vos plats au menu, plus bas.',
              style: const TextStyle(fontStyle: FontStyle.italic),
            ),
            if (hasMenu) ...[
              const SizedBox(height: 10),
              FilledButton(
                onPressed: busy ? null : onChoose,
                child: const Text('Choisir le plat du jour'),
              ),
            ],
          ] else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    current.name,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                StatusBadge(special: current),
              ],
            ),
            Text(formatPrice(current.priceFcfa)),
            if (!current.isConfirmed) ...[
              const SizedBox(height: 8),
              const Text(
                'Prévu au programme. Touchez « Disponible » pour le confirmer '
                'aux clients.',
                style: TextStyle(color: AppTheme.inkSoft, fontSize: 13),
              ),
            ],
            const SizedBox(height: 12),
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
            const SizedBox(height: 4),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: busy ? null : onChoose,
                child: const Text('Changer de plat'),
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
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(Size.fromHeight(56)),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: 4),
      ),
    );
    final label = Text(
      status.label,
      textAlign: TextAlign.center,
      style: const TextStyle(fontWeight: FontWeight.w700),
    );

    if (selected) {
      return FilledButton(
        onPressed: onPressed,
        style: style.copyWith(backgroundColor: WidgetStatePropertyAll(color)),
        child: label,
      );
    }
    return OutlinedButton(
      onPressed: onPressed,
      style: style.copyWith(
        foregroundColor: WidgetStatePropertyAll(color),
        side: WidgetStatePropertyAll(BorderSide(color: color)),
      ),
      child: label,
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text, {this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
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
}

class _Message extends StatelessWidget {
  const _Message({required this.text, this.icon, this.title, this.action});

  final String text;
  final IconData? icon;
  final String? title;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) Icon(icon, size: 56, color: AppTheme.primary),
            if (title != null) ...[
              const SizedBox(height: 12),
              Text(
                title!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
            const SizedBox(height: 8),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: AppTheme.inkSoft),
            ),
            if (action != null) ...[const SizedBox(height: 20), action!],
          ],
        ),
      ),
    );
  }
}

class _SignInPrompt extends StatelessWidget {
  const _SignInPrompt();

  @override
  Widget build(BuildContext context) {
    return _Message(
      icon: Icons.storefront,
      title: 'Vous tenez une gargote ?',
      text:
          'Inscrivez-la gratuitement : les clients du quartier verront votre '
          'plat du jour et pourront vous appeler.',
      action: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const RegisterScreen(
                  returnToCaller: true,
                  intro:
                      'Créez votre compte pour inscrire votre gargote. '
                      'Le numéro sert à vous connecter.',
                ),
              ),
            ),
            child: const Text('Créer un compte'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => const LoginScreen(returnToCaller: true),
              ),
            ),
            child: const Text('J\'ai déjà un compte'),
          ),
        ],
      ),
    );
  }
}
