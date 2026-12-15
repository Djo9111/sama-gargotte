import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/storage/app_role.dart';
import '../../core/theme/app_theme.dart';

/// Premier écran : on vient manger, ou on tient une gargote.
/// Le choix oriente toute l'appli ; on peut en changer plus tard.
class WelcomeScreen extends StatefulWidget {
  const WelcomeScreen({super.key});

  @override
  State<WelcomeScreen> createState() => _WelcomeScreenState();
}

class _WelcomeScreenState extends State<WelcomeScreen>
    with TickerProviderStateMixin {
  // Entrée en scène, une seule fois
  late final _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..forward();

  // Plats qui flottent en fond, en boucle
  late final _float = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat();

  @override
  void dispose() {
    _intro.dispose();
    _float.dispose();
    super.dispose();
  }

  Animation<double> _step(
    double begin,
    double end, [
    Curve curve = Curves.easeOutCubic,
  ]) => CurvedAnimation(
    parent: _intro,
    curve: Interval(begin, end, curve: curve),
  );

  @override
  Widget build(BuildContext context) {
    final logo = _step(0.0, 0.45, Curves.elasticOut);
    final title = _step(0.15, 0.5);
    final panel = _step(0.35, 0.75);
    final firstCard = _step(0.5, 0.85);
    final secondCard = _step(0.62, 1.0);

    return Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.accent,
                    AppTheme.primary,
                    AppTheme.primaryDark,
                  ],
                  stops: [0.0, 0.45, 1.0],
                ),
              ),
            ),
          ),
          Positioned.fill(child: _FloatingFood(animation: _float)),
          SafeArea(
            bottom: false,
            // Défilant si l'écran est trop court ; sinon les Spacer
            // répartissent l'espace comme sur un grand écran
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      children: [
                        const Spacer(),
                        ScaleTransition(scale: logo, child: const _Logo()),
                        const SizedBox(height: 20),
                        _FadeSlide(
                          animation: title,
                          child: const Column(
                            children: [
                              Text(
                                'Sama Gargotte',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: -0.5,
                                ),
                              ),
                              SizedBox(height: 8),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 40),
                                child: Text(
                                  'Le plat du jour du quartier,\nà portée de main',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 16,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        _FadeSlide(
                          animation: panel,
                          offset: 0.25,
                          child: Container(
                            width: double.infinity,
                            padding: EdgeInsets.fromLTRB(
                              20,
                              28,
                              20,
                              24 + MediaQuery.paddingOf(context).bottom,
                            ),
                            decoration: const BoxDecoration(
                              color: AppTheme.sand,
                              borderRadius: BorderRadius.vertical(
                                top: Radius.circular(32),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                const Text(
                                  'Vous venez pour…',
                                  style: TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: AppTheme.ink,
                                  ),
                                ),
                                const SizedBox(height: 16),
                                _FadeSlide(
                                  animation: firstCard,
                                  child: _ChoiceCard(
                                    emoji: '🍛',
                                    title: 'Manger',
                                    subtitle:
                                        'Trouver le plat du jour près de moi',
                                    color: AppTheme.primary,
                                    onTap: () => AppRoleController.instance
                                        .choose(AppRole.customer),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                _FadeSlide(
                                  animation: secondCard,
                                  child: _ChoiceCard(
                                    emoji: '👩🏾‍🍳',
                                    title: 'J\'ai une gargote',
                                    subtitle:
                                        'Publier mon menu et mon plat du jour',
                                    color: AppTheme.available,
                                    onTap: () => AppRoleController.instance
                                        .choose(AppRole.owner),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                const Text(
                                  'Vous pourrez changer à tout moment.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: AppTheme.inkSoft,
                                    fontSize: 13,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(34),
        boxShadow: const [
          BoxShadow(
            color: Color(0x40000000),
            blurRadius: 30,
            offset: Offset(0, 14),
          ),
        ],
      ),
      alignment: Alignment.center,
      child: const Text('🍲', style: TextStyle(fontSize: 52)),
    );
  }
}

/// Apparition en fondu, avec une légère montée.
class _FadeSlide extends StatelessWidget {
  const _FadeSlide({
    required this.animation,
    required this.child,
    this.offset = 0.3,
  });

  final Animation<double> animation;
  final Widget child;
  final double offset;

  @override
  Widget build(BuildContext context) {
    return FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(
          begin: Offset(0, offset),
          end: Offset.zero,
        ).animate(animation),
        child: child,
      ),
    );
  }
}

class _ChoiceCard extends StatefulWidget {
  const _ChoiceCard({
    required this.emoji,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final String emoji;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  State<_ChoiceCard> createState() => _ChoiceCardState();
}

class _ChoiceCardState extends State<_ChoiceCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedScale(
      scale: _pressed ? 0.96 : 1,
      duration: const Duration(milliseconds: 120),
      child: Material(
        color: Colors.white,
        elevation: _pressed ? 1 : 4,
        shadowColor: widget.color.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: widget.onTap,
          onHighlightChanged: (value) => setState(() => _pressed = value),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Container(
                  width: 60,
                  height: 60,
                  decoration: BoxDecoration(
                    color: widget.color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    widget.emoji,
                    style: const TextStyle(fontSize: 32),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        widget.subtitle,
                        style: const TextStyle(color: AppTheme.inkSoft),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                CircleAvatar(
                  radius: 18,
                  backgroundColor: widget.color,
                  child: const Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 20,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Plats en fond qui montent et descendent doucement, chacun à son rythme.
class _FloatingFood extends StatelessWidget {
  const _FloatingFood({required this.animation});

  final Animation<double> animation;

  static const _items = [
    // emoji, x, y (fractions de l'écran), taille, déphasage
    ('🍗', 0.08, 0.08, 40.0, 0.0),
    ('🐟', 0.80, 0.06, 36.0, 0.3),
    ('🥘', 0.86, 0.30, 44.0, 0.6),
    ('🍚', 0.05, 0.34, 34.0, 0.15),
    ('🌶️', 0.70, 0.44, 30.0, 0.8),
    ('🥗', 0.18, 0.50, 32.0, 0.45),
  ];

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) => AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            final t = animation.value * 2 * math.pi;
            return Stack(
              children: [
                for (final (emoji, x, y, size, phase) in _items)
                  Positioned(
                    left: x * constraints.maxWidth,
                    top:
                        y * constraints.maxHeight +
                        math.sin(t + phase * 2 * math.pi) * 10,
                    child: Transform.rotate(
                      angle: math.sin(t + phase * 4) * 0.15,
                      child: Opacity(
                        opacity: 0.85,
                        child: Text(emoji, style: TextStyle(fontSize: size)),
                      ),
                    ),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }
}
