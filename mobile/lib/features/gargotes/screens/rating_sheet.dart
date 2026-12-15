import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/auth_controller.dart';
import '../../auth/screens/login_screen.dart';
import '../data/gargotes_repository.dart';
import '../models/gargote.dart';

/// Ouvre la notation d'une gargote. Demande la connexion d'abord si besoin.
/// Retourne vrai si la note a été enregistrée ou supprimée.
Future<bool?> showRatingSheet(
  BuildContext context,
  GargoteDetail gargote,
) async {
  if (AuthController.instance.status != AuthStatus.authenticated) {
    final loggedIn = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const LoginScreen(returnToCaller: true),
      ),
    );
    if (loggedIn != true || !context.mounted) return false;
  }

  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _RatingSheet(gargote: gargote),
  );
}

class _RatingSheet extends StatefulWidget {
  const _RatingSheet({required this.gargote});

  final GargoteDetail gargote;

  @override
  State<_RatingSheet> createState() => _RatingSheetState();
}

class _RatingSheetState extends State<_RatingSheet> {
  static const _labels = ['', 'Mauvais', 'Bof', 'Correct', 'Bon', 'Excellent'];

  final _repository = GargotesRepository();
  final _commentController = TextEditingController();

  bool _loading = true;
  bool _saving = false;
  bool _hasExisting = false;
  int _stars = 0;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMine();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadMine() async {
    try {
      final mine = await _repository.myRating(widget.gargote.id);
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (mine != null) {
          _hasExisting = true;
          _stars = mine.stars;
          _commentController.text = mine.comment ?? '';
        }
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  Future<void> _save() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final comment = _commentController.text.trim();
      await _repository.rate(
        widget.gargote.id,
        stars: _stars,
        comment: comment.isEmpty ? null : comment,
      );
      if (!mounted) return;
      // Récupéré avant de fermer : après pop, ce contexte n'existe plus
      final messenger = ScaffoldMessenger.of(context);
      Navigator.of(context).pop(true);
      messenger.showSnackBar(
        const SnackBar(content: Text('Merci pour votre avis !')),
      );
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    }
  }

  Future<void> _delete() async {
    setState(() => _saving = true);
    try {
      await _repository.deleteRating(widget.gargote.id);
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = error.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // Le clavier ne doit pas masquer le champ de commentaire
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: _loading
          ? const SizedBox(
              height: 160,
              child: Center(child: CircularProgressIndicator()),
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  _hasExisting
                      ? 'Modifier votre avis'
                      : 'Noter ${widget.gargote.name}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 1; i <= 5; i++)
                      IconButton(
                        tooltip: '$i étoile${i > 1 ? 's' : ''}',
                        iconSize: 40,
                        onPressed: _saving
                            ? null
                            : () => setState(() => _stars = i),
                        icon: Icon(
                          i <= _stars
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: AppTheme.accent,
                        ),
                      ),
                  ],
                ),
                Text(
                  _labels[_stars],
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppTheme.inkSoft),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _commentController,
                  enabled: !_saving,
                  maxLength: 500,
                  maxLines: 3,
                  minLines: 2,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Un commentaire ? (facultatif)',
                  ),
                ),
                if (_error != null) ...[
                  Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                FilledButton(
                  onPressed: _stars == 0 || _saving ? null : _save,
                  child: _saving
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Publier'),
                ),
                if (_hasExisting)
                  TextButton(
                    onPressed: _saving ? null : _delete,
                    child: const Text('Supprimer mon avis'),
                  ),
              ],
            ),
    );
  }
}
