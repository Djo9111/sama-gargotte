import 'package:flutter/material.dart';

import '../../core/storage/app_role.dart';

/// Retour à l'écran de choix : passer de « manger » à « ma gargote ».
class SwitchRoleButton extends StatelessWidget {
  const SwitchRoleButton({super.key});

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: 'Changer de profil',
      icon: const Icon(Icons.swap_horiz_rounded),
      onPressed: () => AppRoleController.instance.choose(null),
    );
  }
}
