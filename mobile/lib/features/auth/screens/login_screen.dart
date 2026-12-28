import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import '../auth_controller.dart';
import 'register_screen.dart';
import '../widgets/google_sign_in_button.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.returnToCaller = false});

  /// Vrai quand la connexion interrompt une démarche (un avis à publier,
  /// une gargote à gérer) : l'écran rend alors la main à l'appelant au lieu
  /// de ramener à l'accueil.
  final bool returnToCaller;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isSubmitting = false;
  bool _showPassword = false;
  String? _generalError;
  Map<String, String> _fieldErrors = {};

  @override
  void dispose() {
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

    try {
      await AuthController.instance.login(
        phoneNumber: _phoneController.text,
        password: _passwordController.text,
      );
      if (mounted) _finish();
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

  void _finish() {
    if (widget.returnToCaller) {
      Navigator.of(context).pop(true);
    } else {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  Future<void> _openRegister() async {
    final done = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => const RegisterScreen(returnToCaller: true),
      ),
    );
    if (done == true && mounted) _finish();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Align(
                    alignment: Alignment.centerLeft,
                    child: BrandMark(size: 56),
                  ),
                  const SizedBox(height: 22),
                  const Text('Bon retour', style: AppTheme.display),
                  const SizedBox(height: 6),
                  const Text(
                    'Connectez-vous avec votre numéro de téléphone.',
                    style: TextStyle(color: AppTheme.inkSoft, fontSize: 16),
                  ),
                  const SizedBox(height: 28),
                  TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    enabled: !_isSubmitting,
                    decoration: InputDecoration(
                      labelText: 'Numéro de téléphone',
                      hintText: '77 123 45 67',
                      prefixIcon: const Icon(Icons.phone_outlined),
                      errorText: _fieldErrors['phone_number'],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _passwordController,
                    obscureText: !_showPassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    enabled: !_isSubmitting,
                    onSubmitted: (_) => _submit(),
                    decoration: InputDecoration(
                      labelText: 'Mot de passe',
                      prefixIcon: const Icon(Icons.lock_outline_rounded),
                      errorText: _fieldErrors['password'],
                      suffixIcon: IconButton(
                        tooltip: _showPassword
                            ? 'Masquer'
                            : 'Afficher le mot de passe',
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                        onPressed: () => setState(
                          () => _showPassword = !_showPassword,
                        ),
                      ),
                    ),
                  ),
                  if (_generalError != null) ...[
                    const SizedBox(height: 16),
                    AlertBanner(message: _generalError!),
                  ],
                  const SizedBox(height: 20),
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
                        : const Text('Se connecter'),
                  ),
                  GoogleSignInSection(
                    onSignedIn: _finish,
                    enabled: !_isSubmitting,
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: _isSubmitting ? null : _openRegister,
                    child: const Text("Pas encore de compte ? S'inscrire"),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
