import 'package:flutter/material.dart';
import '../theme/app_personalization_provider.dart';

/// Unified Liquid Glass profile avatar button used across primary tab headers
/// (Home, Planner, Calendar, Tasks). Automatically tints with the user's
/// selected [AppAccentPreset].
class AppProfileAvatarButton extends StatelessWidget {
  final String? fullName;
  final VoidCallback onTap;
  final double size;
  final String tooltip;

  const AppProfileAvatarButton({
    super.key,
    required this.fullName,
    required this.onTap,
    this.size = 38.0,
    this.tooltip = 'Profile & Study Spaces',
  });

  @override
  Widget build(BuildContext context) {
    final accent = PersonalizationScope.of(context).accent;
    final trimmed = fullName?.trim();
    final initial = (trimmed != null && trimmed.isNotEmpty)
        ? trimmed[0].toUpperCase()
        : 'S';

    return Tooltip(
      message: tooltip,
      child: InkWell(
        borderRadius: BorderRadius.circular(size / 2),
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: accent.gradient,
            border: Border.all(
              color: Colors.white.withValues(alpha: 0.42),
              width: 1.0,
            ),
            boxShadow: [
              BoxShadow(
                color: accent.primary.withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Center(
            child: Text(
              initial,
              style: TextStyle(
                fontSize: size * 0.39,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
