import 'package:flutter/material.dart';

import '../../../core/location/location_service.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/auth_controller.dart';
import '../../gargotes/models/gargote.dart';
import '../data/owner_repository.dart';
import '../models/my_gargote.dart';

/// Inscription de la gargote, ou modification de sa fiche.
/// Retourne la gargote enregistrée.
class GargoteFormScreen extends StatefulWidget {
  const GargoteFormScreen({super.key, this.existing});

  final MyGargote? existing;

  @override
  State<GargoteFormScreen> createState() => _GargoteFormScreenState();
}

class _GargoteFormScreenState extends State<GargoteFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _repository = OwnerRepository();

  late final _name = TextEditingController(text: _initial?.name);
  late final _quartier = TextEditingController(text: _initial?.quartier);
  late final _phone = TextEditingController(
    text: _initial?.phoneNumber ?? AuthController.instance.user?.phoneNumber,
  );
  late final _whatsapp = TextEditingController(
    text: _initial == null
        ? AuthController.instance.user?.phoneNumber
        : _initial!.whatsappNumber,
  );
  late final _hours = TextEditingController(text: _initial?.openingHours);
  late final _address = TextEditingController(text: _initial?.address);
  late final _description = TextEditingController(text: _initial?.description);

  late double? _latitude = _initial?.latitude;
  late double? _longitude = _initial?.longitude;
  double? _accuracyM;
  bool _locating = false;
  bool _locationChanged = false;
  bool _saving = false;
  String? _error;

  bool get _isNew => widget.existing == null;

  GargoteDetail? get _initial => widget.existing?.detail;

  @override
  void dispose() {
    for (final controller in [
      _name,
      _quartier,
      _phone,
      _whatsapp,
      _hours,
      _address,
      _description,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _locate() async {
    setState(() {
      _locating = true;
      _error = null;
    });
    try {
      final position = await LocationService.currentPosition();
      if (!mounted || position == null) return;
      setState(() {
        _latitude = position.latitude;
        _longitude = position.longitude;
        _accuracyM = position.accuracy;
        _locationChanged = true;
      });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _locating = false);
    }
  }

  String? _optional(TextEditingController controller) {
    final value = controller.text.trim();
    return value.isEmpty ? null : value;
  }

  String? _required(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Obligatoire' : null;

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_latitude == null || _longitude == null) {
      setState(
        () => _error = 'Relevez la position de la gargote pour que les clients la trouvent.',
      );
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final MyGargote saved;
      if (_isNew) {
        saved = await _repository.create(
          GargoteForm(
            name: _name.text.trim(),
            quartier: _quartier.text.trim(),
            phoneNumber: _phone.text.trim(),
            latitude: _latitude!,
            longitude: _longitude!,
            whatsappNumber: _optional(_whatsapp),
            openingHours: _optional(_hours),
            address: _optional(_address),
            description: _optional(_description),
          ),
        );
      } else {
        saved = await _repository.update({
          'name': _name.text.trim(),
          'quartier': _quartier.text.trim(),
          'phone_number': _phone.text.trim(),
          'whatsapp_number': _optional(_whatsapp),
          'opening_hours': _optional(_hours),
          'address': _optional(_address),
          'description': _optional(_description),
          if (_locationChanged) ...{
            'latitude': _latitude,
            'longitude': _longitude,
          },
        });
      }
      if (mounted) Navigator.of(context).pop(saved);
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
    return Scaffold(
      appBar: AppBar(
        title: Text(_isNew ? 'Inscrire ma gargote' : 'Modifier ma gargote'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            TextFormField(
              controller: _name,
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nom de la gargote',
                hintText: 'Chez Awa',
              ),
              validator: _required,
            ),
            TextFormField(
              controller: _quartier,
              maxLength: 80,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Quartier',
                hintText: 'Keury Kao',
              ),
              validator: _required,
            ),
            const SizedBox(height: 8),
            _locationCard(),
            const SizedBox(height: 20),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Téléphone pour les clients',
                hintText: '77 123 45 67',
              ),
              validator: _required,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _whatsapp,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'WhatsApp (facultatif)',
                hintText: 'Laisser vide si pas de WhatsApp',
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _hours,
              maxLength: 100,
              decoration: const InputDecoration(
                labelText: 'Horaires (facultatif)',
                hintText: 'Lun-Sam, 11h-15h',
              ),
            ),
            TextFormField(
              controller: _address,
              maxLength: 200,
              decoration: const InputDecoration(
                labelText: 'Repère ou adresse (facultatif)',
                hintText: 'En face de la pharmacie',
              ),
            ),
            TextFormField(
              controller: _description,
              maxLength: 500,
              minLines: 2,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Présentation (facultatif)',
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _saving || _locating ? null : _submit,
              child: _saving
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(_isNew ? 'Inscrire ma gargote' : 'Enregistrer'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _locationCard() {
    final located = _latitude != null;
    final accuracy = _accuracyM;

    final String status;
    if (!located) {
      status = 'Position pas encore relevée';
    } else if (_locationChanged && accuracy != null) {
      status = 'Position relevée (précision ± ${accuracy.round()} m)';
    } else {
      status = 'Position enregistrée';
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppTheme.accentSoft,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                located ? Icons.location_on : Icons.location_off_outlined,
                color: located ? AppTheme.available : AppTheme.inkSoft,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  status,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Text(
            'Faites-le depuis votre gargote : les clients la trouvent et '
            's\'y rendent grâce à cette position.',
            style: TextStyle(color: AppTheme.inkSoft, fontSize: 13),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _locating || _saving ? null : _locate,
            icon: _locating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location),
            label: Text(
              located
                  ? 'Je suis à la gargote : relever à nouveau'
                  : 'Je suis à la gargote : relever la position',
            ),
          ),
        ],
      ),
    );
  }
}
