import 'package:flutter/material.dart';

import '../../core/storage/app_role.dart';
import '../../core/theme/app_theme.dart';

/// Retour à l'écran de choix : passer de « manger » à « ma gargote ».
class SwitchRoleButton extends StatelessWidget {
  const SwitchRoleButton({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: IconButton(
        tooltip: 'Changer d\'espace',
        style: IconButton.styleFrom(
          backgroundColor: AppTheme.surface,
          foregroundColor: AppTheme.ink,
          side: const BorderSide(color: AppTheme.border),
          minimumSize: const Size(38, 38),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: const Icon(Icons.swap_horiz_rounded, size: 20),
        onPressed: () => AppRoleController.instance.choose(null),
      ),
    );
  }
}
