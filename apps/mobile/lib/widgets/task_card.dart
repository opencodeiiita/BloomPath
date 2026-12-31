import 'package:flutter/material.dart';
import 'package:bloompath/core/app_theme.dart';

class TaskCard extends StatelessWidget {
  const TaskCard({
    super.key,
    required this.title,
    required this.pathwayLabel,
    required this.durationMinutes,
    required this.reminderTime,
    required this.isCompleted,
    required this.isSkipped,
    this.onToggle,
    this.trailing,
  });

  final String title;
  final String pathwayLabel;
  final int durationMinutes;
  final String reminderTime;
  final bool isCompleted;
  final bool isSkipped;
  final VoidCallback? onToggle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final bool showCompleted = isCompleted;
    final bool showSkipped = !isCompleted && isSkipped;

    final Color cardBackground;
    final Color borderColor;
    final Color titleColor;
    final Color metaColor;
    final Color pillBackground;
    final Color pillForeground;

    if (showCompleted) {
      cardBackground = isDark
          ? const Color(0xFF132F2B)
          : const Color(0xFFECFDF5);
      borderColor = AppTheme.teal.withValues(alpha: isDark ? 0.55 : 0.65);
      titleColor = colorScheme.onSurface.withValues(alpha: 0.68);
      metaColor = colorScheme.onSurfaceVariant;
      pillBackground = AppTheme.teal.withValues(alpha: isDark ? 0.22 : 0.16);
      pillForeground = isDark ? const Color(0xFF5EEAD4) : AppTheme.emerald;
    } else if (showSkipped) {
      cardBackground = isDark
          ? const Color(0xFF1A2232)
          : const Color(0xFFF1F5F9);
      borderColor = colorScheme.outlineVariant;
      titleColor = colorScheme.onSurface.withValues(alpha: 0.58);
      metaColor = colorScheme.onSurfaceVariant.withValues(alpha: 0.8);
      pillBackground = colorScheme.surfaceContainerHighest.withValues(
        alpha: isDark ? 0.5 : 0.7,
      );
      pillForeground = colorScheme.onSurfaceVariant;
    } else {
      cardBackground = isDark ? AppTheme.slateSurface : Colors.white;
      borderColor = isDark
          ? AppTheme.teal.withValues(alpha: 0.28)
          : AppTheme.emerald.withValues(alpha: 0.18);
      titleColor = colorScheme.onSurface;
      metaColor = colorScheme.onSurfaceVariant;
      pillBackground = isDark
          ? AppTheme.teal.withValues(alpha: 0.16)
          : AppTheme.emerald.withValues(alpha: 0.10);
      pillForeground = isDark ? const Color(0xFF5EEAD4) : AppTheme.emerald;
    }

    final String statusLabel = showCompleted
        ? 'Completed'
        : showSkipped
        ? 'Skipped'
        : 'Pending';

    return Semantics(
      container: true,
      label:
          '$title, $pathwayLabel, $durationMinutes minutes, $reminderTime, $statusLabel',
      child: Material(
        color: cardBackground,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: borderColor, width: 1.2),
        ),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ToggleButton(
                isCompleted: showCompleted,
                isSkipped: showSkipped,
                isDark: isDark,
                onToggle: onToggle,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: titleColor,
                              decoration: showCompleted
                                  ? TextDecoration.lineThrough
                                  : TextDecoration.none,
                              decorationColor: titleColor,
                            ),
                          ),
                        ),
                        if (showCompleted || showSkipped) ...[
                          const SizedBox(width: 8),
                          _StatusBadge(
                            label: statusLabel,
                            isCompleted: showCompleted,
                            isDark: isDark,
                          ),
                        ],
                        if (trailing != null) ...[
                          const SizedBox(width: 4),
                          trailing!,
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: pillBackground,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            pathwayLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: pillForeground,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        _MetaItem(
                          icon: Icons.schedule_rounded,
                          text: '$durationMinutes min',
                          color: metaColor,
                        ),
                        _MetaItem(
                          icon: Icons.notifications_none_rounded,
                          text: reminderTime,
                          color: metaColor,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ToggleButton extends StatelessWidget {
  const _ToggleButton({
    required this.isCompleted,
    required this.isSkipped,
    required this.isDark,
    required this.onToggle,
  });

  final bool isCompleted;
  final bool isSkipped;
  final bool isDark;
  final VoidCallback? onToggle;

  @override
  Widget build(BuildContext context) {
    final ColorScheme colorScheme = Theme.of(context).colorScheme;
    final Color fillColor = isCompleted
        ? (isDark ? AppTheme.teal : AppTheme.emerald)
        : Colors.transparent;
    final Color outlineColor = isCompleted
        ? fillColor
        : isSkipped
        ? colorScheme.outline
        : (isDark ? AppTheme.teal : AppTheme.emerald);

    Widget glyph;
    if (isCompleted) {
      glyph = Icon(
        Icons.check_rounded,
        size: 18,
        color: isDark ? AppTheme.slate : Colors.white,
      );
    } else if (isSkipped) {
      glyph = Icon(
        Icons.fast_forward_rounded,
        size: 16,
        color: colorScheme.onSurfaceVariant,
      );
    } else {
      glyph = const SizedBox.shrink();
    }

    return Semantics(
      button: true,
      checked: isCompleted,
      label: isCompleted
          ? 'Mark task incomplete'
          : isSkipped
          ? 'Resume skipped task'
          : 'Mark task complete',
      child: InkWell(
        key: const Key('task_card_toggle'),
        onTap: onToggle,
        customBorder: const CircleBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 26,
              height: 26,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: fillColor,
                border: Border.all(color: outlineColor, width: 2),
              ),
              alignment: Alignment.center,
              child: glyph,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.isCompleted,
    required this.isDark,
  });

  final String label;
  final bool isCompleted;
  final bool isDark;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final Color bg = isCompleted
        ? AppTheme.teal.withValues(alpha: isDark ? 0.24 : 0.18)
        : theme.colorScheme.surfaceContainerHighest;
    final Color fg = isCompleted
        ? (isDark ? const Color(0xFF5EEAD4) : AppTheme.emerald)
        : theme.colorScheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: fg,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _MetaItem extends StatelessWidget {
  const _MetaItem({
    required this.icon,
    required this.text,
    required this.color,
  });

  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
            color: color,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
