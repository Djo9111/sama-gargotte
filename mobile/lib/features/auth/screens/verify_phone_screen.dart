import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import '../auth_controller.dart';

class VerifyPhoneScreen extends StatefulWidget {
  const VerifyPhoneScreen({
    super.key,
    required this.phoneNumber,
    this.returnToCaller = false,
  });

  final String phoneNumber;
  final bool returnToCaller;

  @override
  State<VerifyPhoneScreen> createState() => _VerifyPhoneScreenState();
}

class _VerifyPhoneScreenState extends State<VerifyPhoneScreen> {
  static const _codeLength = 6;
  static const _resendDelay = 60;

  final _codeController = TextEditingController();
  final _focusNode = FocusNode();

  Timer? _timer;
  int _secondsLeft = _resendDelay;
  bool _isSubmitting = false;
  bool _isResending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startCountdown(_resendDelay);
    _focusNode.addListener(() {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _codeController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _startCountdown(int seconds) {
    _timer?.cancel();
    setState(() => _secondsLeft = seconds);

    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      setState(() => _secondsLeft -= 1);
      if (_secondsLeft <= 0) timer.cancel();
    });
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      await AuthController.instance.verifyPhone(
        phoneNumber: widget.phoneNumber,
        code: _codeController.text.trim(),
      );

      if (mounted) {
        if (widget.returnToCaller) {
          Navigator.of(context).pop(true);
        } else {
          Navigator.of(context).popUntil((route) => route.isFirst);
        }
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.message;
        _codeController.clear();
      });
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  Future<void> _resend() async {
    if (_isResending || _secondsLeft > 0) return;

    setState(() {
      _isResending = true;
      _error = null;
    });

    try {
      await AuthController.instance.resendCode(widget.phoneNumber);
      _startCountdown(_resendDelay);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Un nouveau code vient d\'être envoyé')),
        );
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      _startCountdown(error.retryAfterSeconds ?? _resendDelay);
      setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _isResending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final digits = _codeController.text.trim();
    final canSubmit = digits.length == _codeLength && !_isSubmitting;

    return Scaffold(
      appBar: AppBar(title: const Text('Vérification')),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 68,
                      height: 68,
                      decoration: BoxDecoration(
                        color: AppTheme.primarySoft,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.mark_chat_read_outlined,
                        size: 32,
                        color: AppTheme.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Entrez le code reçu par SMS',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: AppTheme.fontDisplay,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.ink,
                      letterSpacing: -0.4,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Code à $_codeLength chiffres envoyé au ${widget.phoneNumber}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppTheme.inkSoft),
                  ),
                  const SizedBox(height: 28),
                  // Champ unique superposé aux 6 cases : conserve le collage,
                  // l'autocomplétion SMS et la saisie fluide sans saut de focus.
                  GestureDetector(
                    onTap: () => _focusNode.requestFocus(),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Row(
                          children: [
                            for (var i = 0; i < _codeLength; i++) ...[
                              if (i > 0) const SizedBox(width: 8),
                              Expanded(
                                child: _OtpDigitBox(
                                  digit: i < digits.length ? digits[i] : '',
                                  isFocused:
                                      _focusNode.hasFocus &&
                                      (i == digits.length ||
                                          (digits.length == _codeLength &&
                                              i == _codeLength - 1)),
                                  isFilled: i < digits.length,
                                ),
                              ),
                            ],
                          ],
                        ),
                        Opacity(
                          opacity: 0.0,
                          child: TextField(
                            controller: _codeController,
                            focusNode: _focusNode,
                            keyboardType: TextInputType.number,
                            autofocus: true,
                            autocorrect: false,
                            enableSuggestions: false,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            maxLength: _codeLength,
                            enabled: !_isSubmitting,
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                            ],
                            decoration: const InputDecoration(counterText: ''),
                            onChanged: (value) {
                              setState(() {});
                              if (value.trim().length == _codeLength) {
                                _submit();
                              }
                            },
                            onSubmitted: (_) => canSubmit ? _submit() : null,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 18),
                    AlertBanner(message: _error!),
                  ],
                  const SizedBox(height: 28),
                  FilledButton(
                    onPressed: canSubmit ? _submit : null,
                    child: _isSubmitting
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Valider le code'),
                  ),
                  const SizedBox(height: 14),
                  TextButton.icon(
                    onPressed: _secondsLeft > 0 || _isResending
                        ? null
                        : _resend,
                    icon: Icon(
                      _secondsLeft > 0
                          ? Icons.timer_outlined
                          : Icons.refresh_rounded,
                      size: 18,
                    ),
                    label: Text(
                      _secondsLeft > 0
                          ? 'Renvoyer le code dans $_secondsLeft s'
                          : 'Renvoyer un code',
                    ),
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

class _OtpDigitBox extends StatelessWidget {
  const _OtpDigitBox({
    required this.digit,
    required this.isFocused,
    required this.isFilled,
  });

  final String digit;
  final bool isFocused;
  final bool isFilled;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: 48,
      height: 58,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isFocused
              ? AppTheme.primary
              : isFilled
              ? AppTheme.borderStrong
              : AppTheme.border,
          width: isFocused ? 1.8 : 1.0,
        ),
        boxShadow: isFocused ? AppTheme.softShadow : null,
      ),
      child: Text(
        digit,
        style: const TextStyle(
          fontFamily: AppTheme.fontDisplay,
          fontSize: 24,
          fontWeight: FontWeight.w800,
          color: AppTheme.ink,
        ),
      ),
    );
  }
}
