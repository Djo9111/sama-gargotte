import 'package:flutter/material.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import '../auth_controller.dart';
import 'login_screen.dart';
import 'verify_phone_screen.dart';
import '../widgets/google_sign_in_button.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key, this.returnToCaller = false, this.intro});

  final bool returnToCaller;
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
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (widget.intro != null) ...[
                    AlertBanner(
                      message: widget.intro!,
                      tone: BannerTone.info,
                      icon: Icons.verified_user_outlined,
                    ),
                    const SizedBox(height: 18),
                  ],
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppTheme.surface,
                      borderRadius: BorderRadius.circular(22),
                      border: Border.all(color: AppTheme.border),
                      boxShadow: AppTheme.softShadow,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        TextField(
                          controller: _nameController,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          enabled: !_isSubmitting,
                          decoration: InputDecoration(
                            labelText: 'Nom complet',
                            prefixIcon: const Icon(
                              Icons.person_outline_rounded,
                            ),
                            errorText: _fieldErrors['full_name'],
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          textInputAction: TextInputAction.next,
                          enabled: !_isSubmitting,
                          decoration: InputDecoration(
                            labelText: 'Numéro de téléphone',
                            hintText: '77 123 45 67',
                            helperText: 'Il vous servira à vous connecter',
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
                            helperText: '10 caractères minimum',
                            prefixIcon: const Icon(Icons.lock_outline_rounded),
                            errorText: _fieldErrors['password'],
                            suffixIcon: IconButton(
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
                        const SizedBox(height: 22),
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
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        Icons.shield_outlined,
                        size: 16,
                        color: AppTheme.inkSoft,
                      ),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          "Votre numéro sert uniquement à vous connecter : "
                          "il n'est jamais affiché aux autres utilisateurs.",
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppTheme.inkSoft,
                          ),
                        ),
                      ),
                    ],
                  ),
                  GoogleSignInSection(
                    onSignedIn: _finish,
                    enabled: !_isSubmitting,
                  ),
                  const SizedBox(height: 10),
                  TextButton(
                    onPressed: _isSubmitting ? null : _openLogin,
                    child: const Text('Déjà un compte ? Se connecter'),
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
