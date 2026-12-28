import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../gargotes/models/gargote.dart';
import '../data/owner_repository.dart';

/// Ajout ou modification d'un plat. Retourne vrai si le menu a changé.
Future<bool?> showMenuItemSheet(BuildContext context, {MenuItem? item}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _MenuItemSheet(item: item),
  );
}

class _MenuItemSheet extends StatefulWidget {
  const _MenuItemSheet({this.item});

  final MenuItem? item;

  @override
  State<_MenuItemSheet> createState() => _MenuItemSheetState();
}

class _MenuItemSheetState extends State<_MenuItemSheet> {
  final _formKey = GlobalKey<FormState>();
  final _repository = OwnerRepository();

  late final _name = TextEditingController(text: widget.item?.name);
  late final _price = TextEditingController(
    text: widget.item?.priceFcfa.toString(),
  );
  late final _description = TextEditingController(
    text: widget.item?.description,
  );

  bool _saving = false;
  String? _error;

  bool get _isNew => widget.item == null;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    _description.dispose();
    super.dispose();
  }

  String? _validatePrice(String? value) {
    final price = int.tryParse(value ?? '');
    if (price == null) return 'Indiquez le prix';
    if (price < 50 || price > 50000) return 'Entre 50 et 50 000 FCFA';
    return null;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final description = _description.text.trim();
    final data = {
      'name': _name.text.trim(),
      'price_fcfa': int.parse(_price.text),
      'description': description.isEmpty ? null : description,
    };
    await _submit(
      () => _isNew
          ? _repository.addItem(data)
          : _repository.updateItem(widget.item!.id, data),
    );
  }

  Future<void> _delete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Supprimer « ${widget.item!.name} » ?'),
        content: const Text(
          'Ce plat sera retiré du menu ainsi que du programme de la semaine s\'il y figure.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Annuler'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.soldOut),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _submit(() => _repository.deleteItem(widget.item!.id));
  }

  Future<void> _submit(Future<Object?> Function() action) async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await action();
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
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isNew ? 'Nouveau plat' : 'Modifier le plat',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: AppTheme.fontDisplay,
                fontSize: 20,
                fontWeight: FontWeight.w800,
                color: AppTheme.ink,
                letterSpacing: -0.3,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              enabled: !_saving,
              autofocus: _isNew,
              maxLength: 80,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Nom du plat',
                hintText: 'Thiéboudiène',
                prefixIcon: Icon(Icons.dinner_dining_outlined),
                counterText: '',
              ),
              validator: (value) => (value == null || value.trim().isEmpty)
                  ? 'Obligatoire'
                  : null,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _price,
              enabled: !_saving,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(
                labelText: 'Prix',
                prefixIcon: Icon(Icons.payments_outlined),
                suffixText: 'FCFA',
              ),
              validator: _validatePrice,
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _description,
              enabled: !_saving,
              maxLength: 300,
              maxLines: 2,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Description (facultatif)',
                hintText: 'Riz au poisson, légumes frais',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 6),
              AlertBanner(message: _error!),
              const SizedBox(height: 12),
            ],
            const SizedBox(height: 6),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Text(_isNew ? 'Ajouter au menu' : 'Enregistrer'),
            ),
            if (!_isNew) ...[
              const SizedBox(height: 4),
              TextButton.icon(
                onPressed: _saving ? null : _delete,
                style: TextButton.styleFrom(foregroundColor: AppTheme.soldOut),
                icon: const Icon(Icons.delete_outline_rounded, size: 18),
                label: const Text('Supprimer ce plat'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
