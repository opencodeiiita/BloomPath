import 'package:flutter/material.dart';

import 'package:bloompath/core/constants/app_colors.dart';

/// Semantic feedback states shared by [EmptyStateView] and [AppErrorBanner].
enum AppStateVariant {
  /// No items or pathways exist yet.
  empty,

  /// The device cannot reach the service right now.
  offline,

  /// An AI generation limit or quota has been reached.
  quotaExceeded,

  /// A general, recoverable failure occurred.
  error,
}

/// Shared accessible foreground colors for feedback states derived from
/// [theme] and [AppColors].
///
/// Darker amber and crimson shades are used on light tinted containers because
/// `AppColors.warning` and `AppColors.error` fall below 4.5:1 contrast there.
({
  Color warningBackground,
  Color warningBorder,
  Color warningIcon,
  Color warningAction,
  Color errorIcon,
  Color errorAction,
  Color brandAction,
})
resolveStateSemanticColors(ThemeData theme) {
  final isDark = theme.brightness == Brightness.dark;
  return (
    warningBackground: isDark
        ? AppColors.warningContainerDark
        : AppColors.warningContainerLight,
    warningBorder: (isDark ? AppColors.warningDark : AppColors.warning)
        .withValues(alpha: isDark ? 0.42 : 0.32),
    warningIcon: isDark ? AppColors.warningDark : const Color(0xFFB45309),
    warningAction: isDark ? AppColors.warningDark : const Color(0xFF92400E),
    errorIcon: isDark ? AppColors.errorDark : const Color(0xFFB91C1C),
    errorAction: isDark ? AppColors.errorDark : const Color(0xFF991B1B),
    brandAction: isDark ? AppColors.tealSoft : AppColors.emerald,
  );
}
