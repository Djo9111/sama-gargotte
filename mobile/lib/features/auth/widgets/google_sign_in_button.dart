import 'package:flutter/material.dart';

import '../../../core/config/app_config.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../auth_controller.dart';

/// « ou » puis « Continuer avec Google ». N'affiche rien tant que la
/// connexion Google n'est pas configurée (GOOGLE_SERVER_CLIENT_ID).
class GoogleSignInSection extends StatefulWidget {
  const GoogleSignInSection({
    super.key,
    this.onSignedIn,
    this.enabled = true,
    this.separatorFirst = true,
  });

  /// Appelé une fois connecté (fermer l'écran de connexion, par exemple)
  final VoidCallback? onSignedIn;

  /// Faux pendant qu'un autre envoi est en cours sur l'écran
  final bool enabled;

  /// « ou » au-dessus du bouton (sous un formulaire), sinon en dessous
  final bool separatorFirst;

  @override
  State<GoogleSignInSection> createState() => _GoogleSignInSectionState();
}

class _GoogleSignInSectionState extends State<GoogleSignInSection> {
  bool _loading = false;

  Future<void> _signIn() async {
    setState(() => _loading = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      final signedIn = await AuthController.instance.loginWithGoogle();
      if (signedIn && mounted) widget.onSignedIn?.call();
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!AppConfig.googleSignInEnabled) return const SizedBox.shrink();

    const separator = Padding(
      padding: EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(child: Divider()),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('ou', style: TextStyle(color: AppTheme.inkSoft)),
          ),
          Expanded(child: Divider()),
        ],
      ),
    );

    final button = OutlinedButton(
      onPressed: widget.enabled && !_loading ? _signIn : null,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(52),
        backgroundColor: Colors.white,
        foregroundColor: AppTheme.ink,
      ),
      child: _loading
          ? const SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            )
          : const Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _GoogleLogo(),
                SizedBox(width: 12),
                Flexible(
                  child: Text(
                    'Continuer avec Google',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: widget.separatorFirst
          ? [separator, button]
          : [button, separator],
    );
  }
}

/// Le « G » de Google, dessiné : pas d'image à embarquer
class _GoogleLogo extends StatelessWidget {
  const _GoogleLogo();

  @override
  Widget build(BuildContext context) {
    return const SizedBox(
      width: 20,
      height: 20,
      child: CustomPaint(painter: _GoogleLogoPainter()),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const _GoogleLogoPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.2;
    final rect = Rect.fromLTWH(
      stroke / 2,
      stroke / 2,
      size.width - stroke,
      size.height - stroke,
    );
    Paint arc(Color color) => Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    const pi = 3.1415926535;
    // Rouge en haut, jaune à gauche, vert en bas, bleu à droite
    canvas.drawArc(
      rect,
      -pi * 0.78,
      pi * 0.56,
      false,
      arc(const Color(0xFFEA4335)),
    );
    canvas.drawArc(
      rect,
      -pi * 1.22,
      pi * 0.44,
      false,
      arc(const Color(0xFFFBBC05)),
    );
    canvas.drawArc(
      rect,
      pi * 0.22,
      pi * 0.56,
      false,
      arc(const Color(0xFF34A853)),
    );
    canvas.drawArc(rect, 0, pi * 0.22, false, arc(const Color(0xFF4285F4)));
    // La barre horizontale du G
    canvas.drawLine(
      Offset(size.width / 2, size.height / 2),
      Offset(size.width - stroke / 2, size.height / 2),
      arc(const Color(0xFF4285F4)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
