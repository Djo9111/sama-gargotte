import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/storage/app_role.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/ui_kit.dart';

/// Premier écran : on vient manger, ou on tient une gargote.
/// Le choix oriente toute l'appli ; on peut en changer à tout moment.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppTheme.primaryDark,
        body: Stack(
          children: [
            const _DishPhoto(),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: constraints.maxHeight,
                    ),
                    child: const Padding(
                      padding: EdgeInsets.fromLTRB(20, 20, 20, 20),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: BrandMark(size: 56, inverted: true),
                          ),
                          _Choices(),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Le thiéboudiène en grand, fondu dans la terre cuite du bas d'écran.
class _DishPhoto extends StatelessWidget {
  const _DishPhoto();

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: FractionallySizedBox(
        heightFactor: 0.64,
        widthFactor: 1,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              AppTheme.heroAsset,
              fit: BoxFit.cover,
              alignment: Alignment.center,
              errorBuilder: (_, _, _) => const SizedBox.shrink(),
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x597E2D19),
                    Color(0x007E2D19),
                    Color(0x007E2D19),
                    AppTheme.primaryDark,
                  ],
                  stops: [0, 0.25, 0.55, 1],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 24),
        Text(
          'Sama Gargotte',
          style: AppTheme.display.copyWith(
            color: Colors.white,
            fontSize: 44,
            letterSpacing: -1.4,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'Le plat du jour du quartier, à portée de main.',
          style: TextStyle(color: Colors.white, fontSize: 18, height: 1.35),
        ),
        const SizedBox(height: 26),
        _ChoiceCard(
          icon: Icons.restaurant_rounded,
          title: 'Manger',
          subtitle: 'Trouver le plat du jour près de moi',
          filled: true,
          onTap: () => AppRoleController.instance.choose(AppRole.customer),
        ),
        const SizedBox(height: 12),
        _ChoiceCard(
          icon: Icons.storefront_rounded,
          title: 'J\'ai une gargote',
          subtitle: 'Publier mon menu et mon plat du jour',
          filled: false,
          onTap: () => AppRoleController.instance.choose(AppRole.owner),
        ),
        const SizedBox(height: 14),
        const Text(
          'Vous pourrez changer à tout moment.',
          textAlign: TextAlign.center,
          style: TextStyle(color: Color(0xFFF0D5CB), fontSize: 14),
        ),
      ],
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.filled,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;

  /// Vrai pour le choix principal : carte blanche pleine.
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = filled ? AppTheme.ink : Colors.white;
    return PressableScale(
      onTap: onTap,
      borderRadius: 20,
      child: Ink(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: filled ? Colors.white : const Color(0x1AFFFFFF),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: filled ? Colors.white : const Color(0x80FFFFFF),
          ),
        ),
        child: Row(
          children: [
            Icon(icon, size: 28, color: filled ? AppTheme.primary : fg),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTheme.heading.copyWith(color: fg)),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 14,
                      color: filled ? AppTheme.inkSoft : fg,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Icon(Icons.chevron_right_rounded, color: fg),
          ],
        ),
      ),
    );
  }
}
