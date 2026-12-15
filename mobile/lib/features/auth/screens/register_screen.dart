import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../auth_controller.dart';
import 'login_screen.dart';
import 'verify_phone_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.returnToCaller = false, this.intro});

  /// Vrai quand l'inscription interrompt une démarche (un avis à publier,
  /// une gargote en favori) : l'écran rend alors la main à l'appelant au lieu
  /// de ramener à l'accueil.
  final bool returnToCaller;

  /// Pourquoi on demande un compte à ce moment-là. Sans explication,
  /// l'inscription en fin de parcours ressemble à un piège.
  final String? intro;

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isSubmitting = false;
  bool _showPassword = false;
  String? _generalError;
  Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
      _generalError = null;
      _fieldErrors = {};
    });

    final phone = _phoneController.text.trim();

    try {
      final verificationRequired = await AuthController.instance
          .startRegistration(
            phoneNumber: phone,
            fullName: _nameController.text.trim(),
            password: _passwordController.text,
          );

      if (!mounted) return;

      if (!verificationRequired) {
        _finish();
        return;
      }

      // push et non pushReplacement : remplacer cet écran rendrait tout de
      // suite un résultat à l'appelant, avant même la saisie du code.
      final verified = await Navigator.of(context).push<bool>(
        MaterialPageRoute(
          builder: (_) => VerifyPhoneScreen(
            phoneNumber: _toE164(phone),
            returnToCaller: true,
          ),
        ),
      );
      if (verified == true && mounted) _finish();
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _generalError = error.fieldErrors.isEmpty ? error.message : null;
        _fieldErrors = error.fieldErrors;
      });
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  /// Compte créé et session ouverte : AuthGate affiche déjà l'accueil
  /// sous cet écran. Soit on y revient, soit on rend la main à la
  /// démarche en cours.
  void _finish() {
    if (widget.returnToCaller) {
      Navigator.of(context).pop(true);
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _openLogin() async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const LoginScreen(returnToCaller: true),
      ),
    );
    if (done == true && mounted) _finish();
  }

  /// Le serveur attend le même format pour la vérification que pour
  /// l'inscription, quel que soit ce que l'utilisateur a tapé.
  String _toE164(String input) {
    final digits = input.replaceAll(RegExp(r'[^0-9]'), '');
    final local = digits.length > 9
        ? digits.substring(digits.length - 9)
        : digits;
    return '+221$local';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Créer un compte')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.intro != null) ...[
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppTheme.primary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        color: AppTheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Expanded(child: Text(widget.intro!)),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],
              TextField(
                controller: _nameController,
                textCapitalization: TextCapitalization.words,
                textInputAction: TextInputAction.next,
                enabled: !_isSubmitting,
                decoration: InputDecoration(
                  labelText: 'Nom complet',
                  prefixIcon: const Icon(Icons.person_outline),
                  errorText: _fieldErrors['full_name'],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                enabled: !_isSubmitting,
                decoration: InputDecoration(
                  labelText: 'Numéro de téléphone',
                  hintText: '77 123 45 67',
                  helperText: 'Un code de vérification y sera envoyé',
                  prefixIcon: const Icon(Icons.phone_outlined),
                  errorText: _fieldErrors['phone_number'],
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _passwordController,
                obscureText: !_showPassword,
                autocorrect: false,
                enableSuggestions: false,
                enabled: !_isSubmitting,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'Mot de passe',
                  helperText: '10 caractères minimum',
                  prefixIcon: const Icon(Icons.lock_outline),
                  errorText: _fieldErrors['password'],
                  suffixIcon: IconButton(
                    icon: Icon(
                      _showPassword ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () =>
                        setState(() => _showPassword = !_showPassword),
                  ),
                ),
              ),
              if (_generalError != null) ...[
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.errorContainer,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.error_outline, size: 20),
                      const SizedBox(width: 10),
                      Expanded(child: Text(_generalError!)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _isSubmitting ? null : _submit,
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('Créer mon compte'),
              ),
              const SizedBox(height: 12),
              const Text(
                "Votre numéro n'est donné qu'après vérification, à la seule "
                'personne concernée.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppTheme.inkSoft),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _isSubmitting ? null : _openLogin,
                child: const Text('Déjà un compte ? Se connecter'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
