import 'package:flutter/material.dart';

class AdminSectionIntro extends StatelessWidget {
  const AdminSectionIntro({
    super.key,
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: colors.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: colors.primary, size: 26),
          const SizedBox(height: 12),
          Semantics(
              header: true,
              child: Text(title, style: theme.textTheme.headlineSmall)),
          const SizedBox(height: 4),
          Text(description,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: colors.onSurfaceVariant)),
        ],
      ),
    );
  }
}
