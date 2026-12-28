import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bloompath/models/milestone.dart';
import 'package:bloompath/models/phase.dart';
import 'package:bloompath/models/roadmap.dart';
import 'package:bloompath/models/task.dart';

/// Thrown when the AI service refuses a request due to wellness safety guardrails.
///
/// Callers must respect this refusal and must not bypass it with a fallback.
class AISafetyRefusalException implements Exception {
  const AISafetyRefusalException(this.message);

  final String message;

  @override
  String toString() => 'AISafetyRefusalException: $message';
}

/// Categorizes recoverable AI generation failures.
enum AIServiceErrorKind { offline, rateLimited, unavailable, network, unknown }

/// Thrown when AI generation fails due to a recoverable service or network issue.
class AIServiceException implements Exception {
  const AIServiceException(
    this.message, {
    this.statusCode,
    this.kind = AIServiceErrorKind.unknown,
  });

  final String message;
  final int? statusCode;
  final AIServiceErrorKind kind;

  @override
  String toString() =>
      'AIServiceException($kind, statusCode: $statusCode): $message';
}

/// Contract for generating personalized roadmaps and adapting individual tasks.
abstract class AIService {
  Future<Roadmap> generateRoadmap({
    required String goal,
    String? category,
    int durationWeeks = 2,
    String? experienceLevel,
    int? dailyAvailableMinutes,
    String? environment,
  });

  Future<Task> adaptTask({required Task task, required String reason});
}

/// Offline mock implementation returning realistic, schema-valid Dart models
/// so contributors can run the full app with `USE_MOCK_AI=true` and zero keys.
class MockAIService implements AIService {
  const MockAIService();

  static const List<String> _allDays = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  Future<Roadmap> generateRoadmap({
    required String goal,
    String? category,
    int durationWeeks = 2,
    String? experienceLevel,
    int? dailyAvailableMinutes,
    String? environment,
  }) async {
    final cleanedGoal = goal.trim().isEmpty
        ? 'Build a consistent daily wellness routine'
        : goal.trim();
    final resolvedCategory = _resolveCategory(cleanedGoal, category);
    final weeks = durationWeeks < 1 ? 1 : durationWeeks;
    final slug = _slugify(cleanedGoal);

    return Roadmap(
      id: 'mock-$resolvedCategory-$slug',
      title: _buildTitle(cleanedGoal, resolvedCategory, weeks),
      category: resolvedCategory,
      description:
          'A structured $weeks-week starter pathway tailored to "$cleanedGoal" '
          'with small, repeatable daily actions.',
      targetAudience:
          'Beginners building a sustainable $resolvedCategory habit',
      estimatedDurationWeeks: weeks,
      safetyDisclaimer:
          'This plan provides general habit guidance and is not medical advice. '
          'Adjust intensity to your comfort level and consult a professional if needed.',
      createdAt: DateTime.utc(2026, 1, 1),
      milestones: <Milestone>[
        Milestone(
          weekNumber: 1,
          title: 'Week 1 Consistency Anchor',
          rewardBadge: 'Steady Starter',
          goal: 'Complete core daily habits for 5 days in week 1',
        ),
        if (weeks >= 2)
          Milestone(
            weekNumber: weeks,
            title: 'Habit Rhythm Locked In',
            rewardBadge: 'Pathway Finisher',
            goal: 'Maintain your full routine through week $weeks',
          ),
      ],
      phases: _buildPhases(resolvedCategory, cleanedGoal),
    );
  }

  @override
  Future<Task> adaptTask({required Task task, required String reason}) async {
    final normalizedReason = reason.trim().toLowerCase();
    final wantsShorter =
        normalizedReason.contains('time') ||
        normalizedReason.contains('busy') ||
        normalizedReason.contains('short') ||
        normalizedReason.contains('quick') ||
        normalizedReason.contains('minute');
    final wantsEasier =
        normalizedReason.contains('tired') ||
        normalizedReason.contains('hard') ||
        normalizedReason.contains('sore') ||
        normalizedReason.contains('energy') ||
        normalizedReason.contains('stress');

    final reducedMinutes = task.durationMinutes > 5
        ? (task.durationMinutes / 2).ceil().clamp(3, task.durationMinutes)
        : (task.durationMinutes > 0 ? task.durationMinutes : 5);

    final adaptedDescription = task.easierVariation != null && wantsEasier
        ? 'Adapted for today ($reason): ${task.easierVariation}'
        : wantsShorter
        ? 'Quick version ($reason): focus on the core step of "${task.title}" '
              'for $reducedMinutes minutes to keep your streak alive.'
        : 'Adapted ($reason): ${task.description}';

    return task.copyWith(
      title: wantsShorter
          ? '${task.title} (Quick Version)'
          : '${task.title} (Adapted)',
      description: adaptedDescription,
      durationMinutes: (wantsShorter || wantsEasier)
          ? reducedMinutes
          : task.durationMinutes,
      isCompleted: false,
      clearCompletedAt: true,
      easierVariation:
          task.easierVariation ??
          'Do a gentle 3-minute starter version instead.',
      progressionTip:
          task.progressionTip ??
          'Return to the full version once your schedule eases.',
    );
  }

  String _resolveCategory(String goal, String? explicitCategory) {
    if (explicitCategory != null && explicitCategory.trim().isNotEmpty) {
      return explicitCategory.trim().toLowerCase();
    }
    final lower = goal.toLowerCase();
    if (lower.contains('sleep') ||
        lower.contains('bed') ||
        lower.contains('circadian')) {
      return 'sleep';
    }
    if (lower.contains('run') ||
        lower.contains('workout') ||
        lower.contains('fitness') ||
        lower.contains('strength') ||
        lower.contains('walk')) {
      return 'fitness';
    }
    if (lower.contains('skin') ||
        lower.contains('acne') ||
        lower.contains('spf')) {
      return 'skincare';
    }
    if (lower.contains('study') ||
        lower.contains('focus') ||
        lower.contains('exam')) {
      return 'study';
    }
    if (lower.contains('water') || lower.contains('hydrat')) {
      return 'hydration';
    }
    if (lower.contains('posture') ||
        lower.contains('desk') ||
        lower.contains('neck')) {
      return 'ergonomics';
    }
    if (lower.contains('journal') ||
        lower.contains('breath') ||
        lower.contains('stress')) {
      return 'mental';
    }
    return 'wellness';
  }

  String _buildTitle(String goal, String category, int weeks) {
    final trimmed = goal.length > 48
        ? '${goal.substring(0, 45).trim()}...'
        : goal;
    return '$weeks-Week ${_capitalize(category)} Plan: $trimmed';
  }

  List<Phase> _buildPhases(String category, String goal) {
    if (category == 'sleep') {
      return <Phase>[
        const Phase(
          phaseNumber: 1,
          title: 'Phase 1: Morning Anchor & Cutoffs',
          durationWeeks: 1,
          tasks: <Task>[
            Task(
              taskId: 'mock-sleep-p1-t1',
              title: '10-Minute Morning Sunlight',
              description:
                  'Get natural daylight within 30 minutes of waking to anchor your circadian rhythm.',
              durationMinutes: 10,
              frequency: 'daily',
              dayOfWeek: _allDays,
              recommendedTime: '08:00',
              easierVariation:
                  'Sit by a bright window for 5 minutes after waking.',
            ),
            Task(
              taskId: 'mock-sleep-p1-t2',
              title: 'Afternoon Caffeine Cutoff',
              description: 'Switch to water or herbal tea after 2:00 PM.',
              durationMinutes: 5,
              frequency: 'daily',
              dayOfWeek: _allDays,
              recommendedTime: '14:00',
            ),
          ],
        ),
        const Phase(
          phaseNumber: 2,
          title: 'Phase 2: Evening Wind-Down',
          durationWeeks: 1,
          tasks: <Task>[
            Task(
              taskId: 'mock-sleep-p2-t1',
              title: 'Dim Screens Before Bed',
              description:
                  'Lower room lighting and put your phone away 30 minutes before sleep.',
              durationMinutes: 30,
              frequency: 'daily',
              dayOfWeek: _allDays,
              recommendedTime: '22:30',
              easierVariation:
                  'Enable night mode and dim brightness 15 minutes before bed.',
            ),
          ],
        ),
      ];
    }

    if (category == 'fitness') {
      return <Phase>[
        const Phase(
          phaseNumber: 1,
          title: 'Phase 1: Build Movement Consistency',
          durationWeeks: 1,
          tasks: <Task>[
            Task(
              taskId: 'mock-fitness-p1-t1',
              title: '10-Minute Mobility Warm-Up',
              description:
                  'Gentle joint circles, cat-cow stretches, and bodyweight squats to wake up your body.',
              durationMinutes: 10,
              frequency: 'daily',
              dayOfWeek: _allDays,
              recommendedTime: '07:30',
              sets: 2,
              repetitions: 10,
              easierVariation: 'Do 1 light round for 5 minutes.',
            ),
            Task(
              taskId: 'mock-fitness-p1-t2',
              title: 'Brisk 15-Minute Walk',
              description:
                  'Walk at a conversational pace outdoors or on a treadmill.',
              durationMinutes: 15,
              frequency: 'specific_days',
              dayOfWeek: <String>['Mon', 'Wed', 'Fri'],
              recommendedTime: '18:00',
              easierVariation: 'Take a relaxed 8-minute walk around the block.',
            ),
          ],
        ),
        const Phase(
          phaseNumber: 2,
          title: 'Phase 2: Progressive Endurance',
          durationWeeks: 1,
          tasks: <Task>[
            Task(
              taskId: 'mock-fitness-p2-t1',
              title: '20-Minute Bodyweight Circuit',
              description:
                  'Alternate incline push-ups, glute bridges, and plank holds with controlled breathing.',
              durationMinutes: 20,
              frequency: 'specific_days',
              dayOfWeek: <String>['Tue', 'Thu', 'Sat'],
              recommendedTime: '18:00',
              sets: 3,
              repetitions: 8,
              restBetweenSets: '60s',
              easierVariation: 'Complete 2 sets with wall push-ups.',
            ),
          ],
        ),
      ];
    }

    return <Phase>[
      Phase(
        phaseNumber: 1,
        title: 'Phase 1: Starter Foundation',
        durationWeeks: 1,
        tasks: <Task>[
          Task(
            taskId: 'mock-$category-p1-t1',
            title: '10-Minute Daily Starter Block',
            description:
                'Dedicate 10 distraction-free minutes toward "$goal" at the same time each day.',
            durationMinutes: 10,
            frequency: 'daily',
            dayOfWeek: _allDays,
            recommendedTime: '09:00',
            easierVariation:
                'Commit to just 5 minutes to keep the habit chain intact.',
          ),
          Task(
            taskId: 'mock-$category-p1-t2',
            title: 'Quick Evening Check-In',
            description:
                'Log one thing that worked well today and prep tomorrow\'s environment.',
            durationMinutes: 5,
            frequency: 'daily',
            dayOfWeek: _allDays,
            recommendedTime: '21:00',
            equipmentNeeded: const <String>['Notebook'],
          ),
        ],
      ),
      Phase(
        phaseNumber: 2,
        title: 'Phase 2: Deepen the Routine',
        durationWeeks: 1,
        tasks: <Task>[
          Task(
            taskId: 'mock-$category-p2-t1',
            title: '15-Minute Focused Session',
            description:
                'Expand your core "$goal" session to 15 minutes with a clear single outcome.',
            durationMinutes: 15,
            frequency: 'specific_days',
            dayOfWeek: const <String>['Mon', 'Wed', 'Fri', 'Sun'],
            recommendedTime: '09:00',
            easierVariation: 'Drop back to an 8-minute review session.',
          ),
        ],
      ),
    ];
  }

  String _slugify(String input) {
    final cleaned = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    if (cleaned.isEmpty) return 'routine';
    return cleaned.length > 24 ? cleaned.substring(0, 24) : cleaned;
  }

  String _capitalize(String value) {
    if (value.isEmpty) return value;
    return value[0].toUpperCase() + value.substring(1);
  }
}

/// Riverpod provider exposing the active [AIService] implementation.
final aiServiceProvider = Provider<AIService>((ref) {
  return const MockAIService();
});
