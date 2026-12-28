import 'package:flutter/material.dart';

import '../../../core/storage/app_role.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui_kit.dart';
import '../../auth/auth_controller.dart';
import '../../auth/screens/login_screen.dart';
import '../../auth/screens/register_screen.dart';

/// Compte du client : connexion, changement d'espace, déconnexion.
class AccountTab extends StatelessWidget {
  const AccountTab({super.key});

  void _open(BuildContext context, Widget screen) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: AuthController.instance,
      builder: (context, _) {
        final auth = AuthController.instance;
        return ListView(
          primary: false,
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
          children: [
            const Text('Mon compte', style: AppTheme.display),
            const SizedBox(height: 20),
            switch (auth.status) {
              AuthStatus.checking => const Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: CircularProgressIndicator(color: AppTheme.primary),
                ),
              ),
              AuthStatus.unauthenticated => _signedOut(context),
              AuthStatus.authenticated => _signedIn(auth),
            },
            const SizedBox(height: 28),
            _AccountRow(
              icon: Icons.storefront_outlined,
              title: 'J\'ai une gargote',
              subtitle: 'Passer à l\'espace restaurateur',
              onTap: () => AppRoleController.instance.choose(AppRole.owner),
            ),
            if (auth.status == AuthStatus.authenticated) ...[
              const Divider(),
              _AccountRow(
                icon: Icons.logout_rounded,
                title: 'Se déconnecter',
                color: AppTheme.soldOut,
                onTap: auth.logout,
              ),
            ],
          ],
        );
      },
    );
  }

  Widget _signedOut(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Connectez-vous pour donner votre avis. '
          'Pour chercher où manger, pas besoin de compte.',
          style: TextStyle(fontSize: 16, color: AppTheme.inkSoft, height: 1.45),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: () =>
              _open(context, const LoginScreen(returnToCaller: true)),
          child: const Text('Se connecter'),
        ),
        const SizedBox(height: 10),
        OutlinedButton(
          onPressed: () =>
              _open(context, const RegisterScreen(returnToCaller: true)),
          child: const Text('Créer un compte'),
        ),
      ],
    );
  }

  Widget _signedIn(AuthController auth) {
    final name = auth.user?.fullName.trim() ?? '';
    final phone = auth.user?.phoneNumber;
    return Row(
      children: [
        CircleAvatar(
          radius: 30,
          backgroundColor: AppTheme.primary,
          child: Text(
            name.isEmpty ? 'U' : name.characters.first.toUpperCase(),
            style: AppTheme.title.copyWith(color: Colors.white),
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name.isEmpty ? 'Mon compte' : name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.heading,
              ),
              if (phone != null) ...[
                const SizedBox(height: 2),
                Text(
                  phone,
                  style: const TextStyle(fontSize: 14, color: AppTheme.inkSoft),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.color = AppTheme.ink,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final detail = subtitle;
    return PressableScale(
      onTap: onTap,
      borderRadius: 14,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
        child: Row(
          children: [
            Icon(icon, size: 24, color: color),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      color: color,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppTheme.inkSoft,
                      ),
                    ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppTheme.inkMuted),
          ],
        ),
      ),
    );
  }
}
