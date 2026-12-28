import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bloompath/core/constants/app_colors.dart';
import 'package:bloompath/core/constants/app_spacing.dart';
import 'package:bloompath/core/utils/fallback_matcher.dart';
import 'package:bloompath/features/explore/template_detail_sheet.dart';
import 'package:bloompath/models/roadmap.dart';
import 'package:bloompath/providers/template_provider.dart';
import 'package:bloompath/services/ai_service.dart';

enum _GenerationPhase { loading, success, fallback, safetyRefusal, error }

/// Coordinates AI pathway generation, calming breathing loader, cancellation
/// safety, and deterministic fallback matching.
class AiGeneratingScreen extends ConsumerStatefulWidget {
  const AiGeneratingScreen({
    super.key,
    required this.goal,
    this.experienceLevel,
    this.dailyAvailableMinutes,
    this.environment,
    this.matcher = const FallbackMatcher(),
  });

  final String goal;
  final String? experienceLevel;
  final int? dailyAvailableMinutes;
  final String? environment;
  final FallbackMatcher matcher;

  @override
  ConsumerState<AiGeneratingScreen> createState() => _AiGeneratingScreenState();
}

class _AiGeneratingScreenState extends ConsumerState<AiGeneratingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathController;
  late final Animation<double> _scaleAnimation;
  late final Animation<double> _opacityAnimation;

  _GenerationPhase _phase = _GenerationPhase.loading;
  Roadmap? _roadmap;
  List<String> _fallbackReasons = const <String>[];
  String? _statusMessage;
  bool _isCancelled = false;
  bool _isGenerating = false;

  @override
  void initState() {
    super.initState();
    _breathController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
    )..repeat(reverse: true);

    final curved = CurvedAnimation(
      parent: _breathController,
      curve: Curves.easeInOutSine,
    );
    _scaleAnimation = Tween<double>(begin: 0.90, end: 1.10).animate(curved);
    _opacityAnimation = Tween<double>(begin: 0.45, end: 0.95).animate(curved);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isCancelled && mounted) {
        _startGeneration();
      }
    });
  }

  @override
  void dispose() {
    _isCancelled = true;
    _breathController.dispose();
    super.dispose();
  }

  void _cancelGeneration() {
    _isCancelled = true;
    if (_breathController.isAnimating) {
      _breathController.stop();
    }
  }

  Future<void> _startGeneration() async {
    if (_isCancelled || !mounted || _isGenerating) return;

    setState(() {
      _isGenerating = true;
      _phase = _GenerationPhase.loading;
      _roadmap = null;
      _fallbackReasons = const <String>[];
      _statusMessage = null;
    });

    if (!_breathController.isAnimating) {
      _breathController.repeat(reverse: true);
    }

    try {
      final aiService = ref.read(aiServiceProvider);
      final generated = await aiService.generateRoadmap(
        goal: widget.goal,
        experienceLevel: widget.experienceLevel,
        dailyAvailableMinutes: widget.dailyAvailableMinutes,
        environment: widget.environment,
      );

      if (_isCancelled || !mounted) return;
      _breathController.stop();
      setState(() {
        _phase = _GenerationPhase.success;
        _roadmap = generated;
      });
    } on AISafetyRefusalException catch (refusal) {
      if (_isCancelled || !mounted) return;
      _breathController.stop();
      setState(() {
        _phase = _GenerationPhase.safetyRefusal;
        _statusMessage = refusal.message;
      });
    } catch (_) {
      if (_isCancelled || !mounted) return;
      await _attemptFallbackMatch();
    } finally {
      if (mounted) {
        _isGenerating = false;
      }
    }
  }

  Future<void> _attemptFallbackMatch() async {
    if (_isCancelled || !mounted) return;

    try {
      final templates = await ref.read(curatedTemplatesProvider.future);
      if (_isCancelled || !mounted) return;

      final result = widget.matcher.match(widget.goal, templates);
      _breathController.stop();

      if (result.hasMatch) {
        setState(() {
          _phase = _GenerationPhase.fallback;
          _roadmap = result.roadmap;
          _fallbackReasons = result.matchReasons;
        });
        return;
      }

      setState(() {
        _phase = _GenerationPhase.error;
        _statusMessage =
            'AI generation is currently unavailable and no curated template '
            'closely matched your goal. Please try rephrasing or retry shortly.';
      });
    } catch (_) {
      if (_isCancelled || !mounted) return;
      _breathController.stop();
      setState(() {
        _phase = _GenerationPhase.error;
        _statusMessage =
            'We could not reach the AI service or load fallback templates. '
            'Please check your connection and try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = switch (_phase) {
      _GenerationPhase.loading => 'Crafting Pathway',
      _GenerationPhase.success => 'Your AI Pathway',
      _GenerationPhase.fallback => 'Reviewed Pathway Match',
      _GenerationPhase.safetyRefusal => 'Wellness Safety Notice',
      _GenerationPhase.error => 'Generation Unavailable',
    };

    return PopScope(
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _cancelGeneration();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(title),
          leading: IconButton(
            tooltip: 'Back',
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () {
              _cancelGeneration();
              Navigator.of(context).maybePop();
            },
          ),
        ),
        body: SafeArea(
          child: switch (_phase) {
            _GenerationPhase.loading => _BreathingLoaderView(
              goal: widget.goal,
              scaleAnimation: _scaleAnimation,
              opacityAnimation: _opacityAnimation,
              onCancel: () {
                _cancelGeneration();
                Navigator.of(context).maybePop();
              },
            ),
            _GenerationPhase.success => _RoadmapResultView(
              roadmap: _roadmap!,
              isFallback: false,
              fallbackReasons: const <String>[],
              dailyAvailableMinutes: widget.dailyAvailableMinutes,
              onRetryAi: null,
            ),
            _GenerationPhase.fallback => _RoadmapResultView(
              roadmap: _roadmap!,
              isFallback: true,
              fallbackReasons: _fallbackReasons,
              dailyAvailableMinutes: widget.dailyAvailableMinutes,
              onRetryAi: _startGeneration,
            ),
            _GenerationPhase.safetyRefusal => _StatusFeedbackView(
              icon: Icons.health_and_safety_outlined,
              isSafetyRefusal: true,
              heading: 'Outside BloomPath Wellness Scope',
              message:
                  _statusMessage ??
                  'BloomPath cannot generate a plan for this request. '
                      'Please consult a qualified healthcare professional for '
                      'medical advice or diagnosis.',
              onPrimaryAction: () {
                _cancelGeneration();
                Navigator.of(context).maybePop();
              },
              primaryLabel: 'Edit Goal',
              onSecondaryAction: null,
              secondaryLabel: null,
            ),
            _GenerationPhase.error => _StatusFeedbackView(
              icon: Icons.cloud_off_rounded,
              isSafetyRefusal: false,
              heading: 'No Matching Pathway Available',
              message:
                  _statusMessage ??
                  'Unable to generate a pathway right now. Please try again.',
              onPrimaryAction: _startGeneration,
              primaryLabel: 'Try Again',
              onSecondaryAction: () {
                _cancelGeneration();
                Navigator.of(context).maybePop();
              },
              secondaryLabel: 'Back to Goal Input',
            ),
          },
        ),
      ),
    );
  }
}

class _BreathingLoaderView extends StatelessWidget {
  const _BreathingLoaderView({
    required this.goal,
    required this.scaleAnimation,
    required this.opacityAnimation,
    required this.onCancel,
  });

  final String goal;
  final Animation<double> scaleAnimation;
  final Animation<double> opacityAnimation;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;

    return Center(
      child: SingleChildScrollView(
        padding: AppSpacing.screenPadding,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Semantics(
              liveRegion: true,
              label: 'Creating your personalized wellness pathway',
              child: AnimatedBuilder(
                animation: scaleAnimation,
                builder: (context, child) {
                  return Transform.scale(
                    scale: scaleAnimation.value,
                    child: Opacity(
                      opacity: opacityAnimation.value,
                      child: child,
                    ),
                  );
                },
                child: Container(
                  width: 148,
                  height: 148,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        colorScheme.primary.withValues(alpha: 0.28),
                        colorScheme.secondary.withValues(alpha: 0.14),
                      ],
                    ),
                    border: Border.all(
                      color: colorScheme.primary.withValues(alpha: 0.55),
                      width: 3,
                    ),
                  ),
                  child: Center(
                    child: Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: colorScheme.primaryContainer,
                      ),
                      child: Icon(
                        Icons.spa_rounded,
                        size: 38,
                        color: colorScheme.onPrimaryContainer,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xl),
            Text(
              'Building your personalized pathway...',
              textAlign: TextAlign.center,
              style: textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              'Breathe in... Breathe out...',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(
                color: colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              padding: AppSpacing.cardPadding,
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainer,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(color: colorScheme.outlineVariant),
              ),
              child: Text(
                '"$goal"',
                textAlign: TextAlign.center,
                style: textTheme.bodyMedium?.copyWith(
                  color: colorScheme.onSurfaceVariant,
                  fontStyle: FontStyle.italic,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            TextButton(
              onPressed: onCancel,
              child: const Text('Cancel and edit goal'),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoadmapResultView extends StatelessWidget {
  const _RoadmapResultView({
    required this.roadmap,
    required this.isFallback,
    required this.fallbackReasons,
    required this.dailyAvailableMinutes,
    required this.onRetryAi,
  });

  final Roadmap roadmap;
  final bool isFallback;
  final List<String> fallbackReasons;
  final int? dailyAvailableMinutes;
  final VoidCallback? onRetryAi;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;

    final totalTaskMinutes = roadmap.phases
        .expand((p) => p.tasks)
        .fold<int>(0, (sum, t) => sum + t.durationMinutes);
    final totalTaskCount = roadmap.phases.fold<int>(
      0,
      (sum, p) => sum + p.tasks.length,
    );
    final avgMinutes = totalTaskCount > 0
        ? (totalTaskMinutes / totalTaskCount).round()
        : null;

    return SingleChildScrollView(
      padding: AppSpacing.screenPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isFallback)
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              padding: AppSpacing.cardPadding,
              decoration: BoxDecoration(
                color: isDark
                    ? AppColors.warningContainerDark
                    : AppColors.warningContainerLight,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
                border: Border.all(
                  color: (isDark ? AppColors.warningDark : AppColors.warning)
                      .withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.verified_outlined,
                    size: 20,
                    color: isDark ? AppColors.warningDark : AppColors.warning,
                  ),
                  const SizedBox(width: AppSpacing.sm + 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Reviewed Template Matched',
                          style: textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          'AI generation was unavailable, so BloomPath matched '
                          'a reviewed curated template instead of AI-generated content.',
                          style: textTheme.bodySmall?.copyWith(height: 1.4),
                        ),
                        if (fallbackReasons.isNotEmpty) ...[
                          const SizedBox(height: AppSpacing.xs),
                          Text(
                            fallbackReasons.first,
                            style: textTheme.labelSmall?.copyWith(
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            )
          else
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.sm + 2,
              ),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(AppSpacing.radiusMd),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.auto_awesome,
                    size: 18,
                    color: colorScheme.onPrimaryContainer,
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Expanded(
                    child: Text(
                      'AI-Generated Pathway',
                      style: textTheme.labelLarge?.copyWith(
                        color: colorScheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          Card(
            child: Padding(
              padding: AppSpacing.cardPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      Chip(
                        label: Text(
                          exploreCategoryLabels[roadmap.categoryType] ??
                              roadmap.category,
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      Chip(
                        avatar: const Icon(Icons.schedule_rounded, size: 16),
                        label: Text(
                          '${roadmap.estimatedDurationWeeks} week plan',
                        ),
                        visualDensity: VisualDensity.compact,
                      ),
                      if (avgMinutes != null && avgMinutes > 0)
                        Chip(
                          avatar: const Icon(Icons.timer_outlined, size: 16),
                          label: Text('~$avgMinutes min/task'),
                          visualDensity: VisualDensity.compact,
                        )
                      else if (dailyAvailableMinutes != null)
                        Chip(
                          avatar: const Icon(Icons.timer_outlined, size: 16),
                          label: Text('$dailyAvailableMinutes min/day'),
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(roadmap.title, style: textTheme.titleLarge),
                  if (roadmap.description.trim().isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.sm),
                    Text(
                      roadmap.description,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colorScheme.onSurfaceVariant,
                        height: 1.45,
                      ),
                    ),
                  ],
                  if (roadmap.milestones.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Milestones',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ...roadmap.milestones.map(
                      (m) => Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.flag_outlined,
                              size: 18,
                              color: colorScheme.primary,
                            ),
                            const SizedBox(width: AppSpacing.sm),
                            Expanded(
                              child: Text(
                                'Week ${m.weekNumber}: ${m.title}',
                                style: textTheme.bodyMedium,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (roadmap.phases.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.md),
                    Text(
                      'Activities',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    ...roadmap.phases.map(
                      (phase) => Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              phase.title,
                              style: textTheme.labelLarge?.copyWith(
                                color: colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            ...phase.tasks.map(
                              (task) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.check_circle_outline,
                                      size: 16,
                                    ),
                                    const SizedBox(width: AppSpacing.sm),
                                    Expanded(
                                      child: Text(
                                        task.title,
                                        style: textTheme.bodySmall,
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
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FilledButton.icon(
            onPressed: () => showTemplateDetailSheet(context, roadmap),
            icon: const Icon(Icons.visibility_outlined),
            label: const Text('Preview & Adopt Pathway'),
          ),
          if (onRetryAi != null) ...[
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: onRetryAi,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry AI Generation'),
            ),
          ],
        ],
      ),
    );
  }
}

class _StatusFeedbackView extends StatelessWidget {
  const _StatusFeedbackView({
    required this.icon,
    required this.isSafetyRefusal,
    required this.heading,
    required this.message,
    required this.onPrimaryAction,
    required this.primaryLabel,
    required this.onSecondaryAction,
    required this.secondaryLabel,
  });

  final IconData icon;
  final bool isSafetyRefusal;
  final String heading;
  final String message;
  final VoidCallback onPrimaryAction;
  final String primaryLabel;
  final VoidCallback? onSecondaryAction;
  final String? secondaryLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final textTheme = theme.textTheme;
    final isDark = theme.brightness == Brightness.dark;

    final accent = isSafetyRefusal
        ? (isDark ? AppColors.warningDark : AppColors.warning)
        : colorScheme.error;

    return Center(
      child: SingleChildScrollView(
        padding: AppSpacing.screenPadding,
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 48, color: accent),
                const SizedBox(height: AppSpacing.md),
                Text(
                  heading,
                  textAlign: TextAlign.center,
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: colorScheme.onSurfaceVariant,
                    height: 1.45,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                FilledButton(
                  onPressed: onPrimaryAction,
                  child: Text(primaryLabel),
                ),
                if (onSecondaryAction != null && secondaryLabel != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  TextButton(
                    onPressed: onSecondaryAction,
                    child: Text(secondaryLabel!),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
