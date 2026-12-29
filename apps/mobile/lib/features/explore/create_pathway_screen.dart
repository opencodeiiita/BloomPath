import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bloompath/core/constants/app_colors.dart';
import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/features/explore/ai_generating_screen.dart';
import 'package:bloompath/providers/user_provider.dart';

/// Natural-language wellness goal input screen with validation, starter chips,
/// non-destructive profile preference overrides, and wellness disclaimer.
class CreatePathwayScreen extends ConsumerStatefulWidget {
  const CreatePathwayScreen({super.key});

  static const int minPromptLength = 10;
  static const int maxPromptLength = 300;

  static const List<String> starterGoals = <String>[
    'Improve my sleep routine.',
    'Build a consistent fitness habit.',
    'Improve my study focus.',
    'Reduce daily stress.',
    'Improve my skincare routine.',
    'Fix my desk posture.',
  ];

  static const List<String> experienceLevels = <String>[
    'beginner',
    'intermediate',
    'advanced',
  ];

  static const List<int> dailyMinuteOptions = <int>[10, 15, 20, 30, 45];

  static const List<String> environmentOptions = <String>[
    'home',
    'gym',
    'outdoors',
    'hostel',
  ];

  @override
  ConsumerState<CreatePathwayScreen> createState() =>
      _CreatePathwayScreenState();
}

class _CreatePathwayScreenState extends ConsumerState<CreatePathwayScreen> {
  final _formKey = GlobalKey<FormState>();
  final _goalController = TextEditingController();

  String? _overrideExperienceLevel;
  int? _overrideDailyMinutes;
  String? _overrideEnvironment;
  bool _preferencesExpanded = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _goalController.dispose();
    super.dispose();
  }

  String _resolveExperience(String? profileValue) {
    if (_overrideExperienceLevel != null) return _overrideExperienceLevel!;
    final normalized = profileValue?.trim().toLowerCase();
    if (normalized != null &&
        CreatePathwayScreen.experienceLevels.contains(normalized)) {
      return normalized;
    }
    return 'beginner';
  }

  int _resolveDailyMinutes(int? profileMinutes) {
    if (_overrideDailyMinutes != null) return _overrideDailyMinutes!;
    if (profileMinutes != null && profileMinutes > 0) {
      return profileMinutes;
    }
    return 15;
  }

  String _resolveEnvironment(String? profileEnvironment) {
    if (_overrideEnvironment != null) return _overrideEnvironment!;
    final normalized = profileEnvironment?.trim().toLowerCase();
    if (normalized != null &&
        CreatePathwayScreen.environmentOptions.contains(normalized)) {
      return normalized;
    }
    return 'home';
  }

  String? _validateGoal(String? value) {
    final trimmed = (value ?? '').trim();
    if (trimmed.isEmpty) {
      return 'Please enter a wellness goal.';
    }
    if (trimmed.length < CreatePathwayScreen.minPromptLength) {
      return 'Please enter at least '
          '${CreatePathwayScreen.minPromptLength} characters.';
    }
    if (trimmed.length > CreatePathwayScreen.maxPromptLength) {
      return 'Please keep your goal within '
          '${CreatePathwayScreen.maxPromptLength} characters.';
    }
    return null;
  }

  void _selectStarterGoal(String goal) {
    _goalController.value = TextEditingValue(
      text: goal,
      selection: TextSelection.collapsed(offset: goal.length),
    );
    setState(() {});
    _formKey.currentState?.validate();
  }

  Future<void> _submit({
    required String experienceLevel,
    required int dailyAvailableMinutes,
    required String environment,
  }) async {
    if (_isSubmitting) return;
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    final cleanedGoal = _goalController.text.trim();
    setState(() => _isSubmitting = true);

    try {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => AiGeneratingScreen(
            goal: cleanedGoal,
            experienceLevel: experienceLevel,
            dailyAvailableMinutes: dailyAvailableMinutes,
            environment: environment,
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;

    final profile = ref.watch(userProfileProvider);
    final effectiveExperience = _resolveExperience(profile?.experienceLevel);
    final effectiveMinutes = _resolveDailyMinutes(
      profile?.dailyAvailableMinutes,
    );
    final effectiveEnvironment = _resolveEnvironment(profile?.environment);

    final minuteChoices = <int>{
      ...CreatePathwayScreen.dailyMinuteOptions,
      effectiveMinutes,
    }.toList()..sort();

    final trimmedText = _goalController.text.trim();
    final trimmedLength = trimmedText.length;
    final hasOverrides =
        _overrideExperienceLevel != null ||
        _overrideDailyMinutes != null ||
        _overrideEnvironment != null;

    return Scaffold(
      appBar: AppBar(title: const Text('Create Custom Pathway')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                  AppSpacing.md,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Describe your wellness goal',
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        'Tell BloomPath what habit you want to build in plain '
                        'English for a structured daily plan.',
                        style: textTheme.bodySmall?.copyWith(
                          color: colorScheme.onSurfaceVariant,
                          height: 1.4,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextFormField(
                        controller: _goalController,
                        enabled: !_isSubmitting,
                        minLines: 3,
                        maxLines: 4,
                        textInputAction: TextInputAction.newline,
                        onChanged: (_) => setState(() {}),
                        validator: _validateGoal,
                        decoration: InputDecoration(
                          labelText: 'Your goal',
                          hintText:
                              'e.g., I want to fix my sleep schedule and wake up energized.',
                          alignLabelWithHint: true,
                          suffixIcon: trimmedText.isNotEmpty && !_isSubmitting
                              ? IconButton(
                                  tooltip: 'Clear goal',
                                  icon: const Icon(Icons.clear_rounded),
                                  onPressed: () {
                                    _goalController.clear();
                                    setState(() {});
                                  },
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Min ${CreatePathwayScreen.minPromptLength} characters',
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                          Semantics(
                            label:
                                '$trimmedLength of ${CreatePathwayScreen.maxPromptLength} characters',
                            child: Text(
                              '$trimmedLength / ${CreatePathwayScreen.maxPromptLength}',
                              style: textTheme.labelSmall?.copyWith(
                                color:
                                    trimmedLength >
                                        CreatePathwayScreen.maxPromptLength
                                    ? colorScheme.error
                                    : colorScheme.onSurfaceVariant,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Text(
                        'Quick starter goals',
                        style: textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.xs,
                        children: CreatePathwayScreen.starterGoals.map((goal) {
                          final isSelected = trimmedText == goal;
                          return ChoiceChip(
                            label: Text(goal),
                            visualDensity: VisualDensity.compact,
                            selected: isSelected,
                            onSelected: _isSubmitting
                                ? null
                                : (_) => _selectStarterGoal(goal),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Card(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(
                                AppSpacing.radiusCard,
                              ),
                              onTap: () => setState(
                                () => _preferencesExpanded =
                                    !_preferencesExpanded,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: AppSpacing.md,
                                  vertical: AppSpacing.sm + 4,
                                ),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.tune_rounded,
                                      size: 20,
                                      color: colorScheme.primary,
                                    ),
                                    const SizedBox(width: AppSpacing.sm + 2),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            'Session preferences',
                                            style: textTheme.labelLarge
                                                ?.copyWith(
                                                  fontWeight: FontWeight.w700,
                                                ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${_capitalize(effectiveExperience)} · '
                                            '$effectiveMinutes min · '
                                            '${_capitalize(effectiveEnvironment)}',
                                            style: textTheme.bodySmall
                                                ?.copyWith(
                                                  color: colorScheme
                                                      .onSurfaceVariant,
                                                ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (hasOverrides)
                                      TextButton(
                                        onPressed: _isSubmitting
                                            ? null
                                            : () {
                                                setState(() {
                                                  _overrideExperienceLevel =
                                                      null;
                                                  _overrideDailyMinutes = null;
                                                  _overrideEnvironment = null;
                                                });
                                              },
                                        child: const Text('Reset'),
                                      ),
                                    Icon(
                                      _preferencesExpanded
                                          ? Icons.expand_less_rounded
                                          : Icons.expand_more_rounded,
                                      color: colorScheme.onSurfaceVariant,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            if (_preferencesExpanded) ...[
                              Divider(
                                height: 1,
                                color: colorScheme.outlineVariant,
                              ),
                              Padding(
                                padding: AppSpacing.cardPadding,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Pre-filled from your profile. Overrides '
                                      'apply only to this pathway.',
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.sm),
                                    Text(
                                      'Experience level',
                                      style: textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Wrap(
                                      spacing: AppSpacing.sm,
                                      runSpacing: AppSpacing.xs,
                                      children: CreatePathwayScreen
                                          .experienceLevels
                                          .map((level) {
                                            return ChoiceChip(
                                              label: Text(_capitalize(level)),
                                              visualDensity:
                                                  VisualDensity.compact,
                                              selected:
                                                  effectiveExperience == level,
                                              onSelected: _isSubmitting
                                                  ? null
                                                  : (_) => setState(
                                                      () =>
                                                          _overrideExperienceLevel =
                                                              level,
                                                    ),
                                            );
                                          })
                                          .toList(),
                                    ),
                                    const SizedBox(height: AppSpacing.sm + 4),
                                    Text(
                                      'Daily available time',
                                      style: textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Wrap(
                                      spacing: AppSpacing.sm,
                                      runSpacing: AppSpacing.xs,
                                      children: minuteChoices.map((minutes) {
                                        return ChoiceChip(
                                          label: Text('$minutes min'),
                                          visualDensity: VisualDensity.compact,
                                          selected: effectiveMinutes == minutes,
                                          onSelected: _isSubmitting
                                              ? null
                                              : (_) => setState(
                                                  () => _overrideDailyMinutes =
                                                      minutes,
                                                ),
                                        );
                                      }).toList(),
                                    ),
                                    const SizedBox(height: AppSpacing.sm + 4),
                                    Text(
                                      'Environment',
                                      style: textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: AppSpacing.xs),
                                    Wrap(
                                      spacing: AppSpacing.sm,
                                      runSpacing: AppSpacing.xs,
                                      children: CreatePathwayScreen
                                          .environmentOptions
                                          .map((env) {
                                            return ChoiceChip(
                                              label: Text(_capitalize(env)),
                                              visualDensity:
                                                  VisualDensity.compact,
                                              selected:
                                                  effectiveEnvironment == env,
                                              onSelected: _isSubmitting
                                                  ? null
                                                  : (_) => setState(
                                                      () =>
                                                          _overrideEnvironment =
                                                              env,
                                                    ),
                                            );
                                          })
                                          .toList(),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm + 2,
                        ),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.warningContainerDark
                              : AppColors.warningContainerLight,
                          borderRadius: BorderRadius.circular(
                            AppSpacing.radiusMd,
                          ),
                          border: Border.all(
                            color:
                                (isDark
                                        ? AppColors.warningDark
                                        : AppColors.warning)
                                    .withValues(alpha: 0.35),
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.info_outline_rounded,
                              size: 18,
                              color: isDark
                                  ? AppColors.warningDark
                                  : AppColors.warning,
                            ),
                            const SizedBox(width: AppSpacing.sm + 2),
                            Expanded(
                              child: Text(
                                'BloomPath provides general wellness guidance '
                                'and is not a substitute for professional '
                                'medical advice, diagnosis or treatment.',
                                style: textTheme.bodySmall?.copyWith(
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.xs,
                AppSpacing.md,
                AppSpacing.md,
              ),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _isSubmitting
                      ? null
                      : () => _submit(
                          experienceLevel: effectiveExperience,
                          dailyAvailableMinutes: effectiveMinutes,
                          environment: effectiveEnvironment,
                        ),
                  icon: const Icon(Icons.auto_awesome),
                  label: Text(
                    _isSubmitting ? 'Starting...' : 'Generate My Pathway',
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }
}
