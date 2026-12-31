import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bloompath/models/phase.dart';
import 'package:bloompath/models/task.dart';
import 'package:bloompath/providers/roadmap_provider.dart';
import 'package:bloompath/providers/user_provider.dart';
import 'package:bloompath/services/firestore_service.dart';

const List<String> _weekdayCodes = <String>[
  'mon',
  'tue',
  'wed',
  'thu',
  'fri',
  'sat',
  'sun',
];

final RegExp _twentyFourHourRe = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$');

/// Local dashboard overrides for a single task occurrence.
/// Full Firestore persistence and streak updates belong to a follow-up issue.
@immutable
class DashboardTaskOverride {
  const DashboardTaskOverride({
    this.isCompleted,
    this.isSkipped,
    this.customTitle,
    this.customDurationMinutes,
    this.customReminderTime,
  });

  final bool? isCompleted;
  final bool? isSkipped;
  final String? customTitle;
  final int? customDurationMinutes;
  final String? customReminderTime;

  DashboardTaskOverride copyWith({
    bool? isCompleted,
    bool? isSkipped,
    String? customTitle,
    int? customDurationMinutes,
    String? customReminderTime,
  }) {
    return DashboardTaskOverride(
      isCompleted: isCompleted ?? this.isCompleted,
      isSkipped: isSkipped ?? this.isSkipped,
      customTitle: customTitle ?? this.customTitle,
      customDurationMinutes:
          customDurationMinutes ?? this.customDurationMinutes,
      customReminderTime: customReminderTime ?? this.customReminderTime,
    );
  }
}

/// View model for one task rendered in Today's Checklist.
@immutable
class DashboardTaskItem {
  const DashboardTaskItem({
    required this.keyId,
    required this.pathwayId,
    required this.pathwayTitle,
    required this.task,
    required this.title,
    required this.durationMinutes,
    required this.reminderTime,
    required this.isCompleted,
    required this.isSkipped,
  });

  final String keyId;
  final String pathwayId;
  final String pathwayTitle;
  final Task task;
  final String title;
  final int durationMinutes;
  final String reminderTime;
  final bool isCompleted;
  final bool isSkipped;

  bool get isHandled => isCompleted || isSkipped;
}

/// Progress summary for an active pathway card on the dashboard.
@immutable
class DashboardPathwaySummary {
  const DashboardPathwaySummary({
    required this.pathway,
    required this.completedCount,
    required this.totalCount,
  });

  final PersistedPathway pathway;
  final int completedCount;
  final int totalCount;

  double get progress =>
      totalCount <= 0 ? 0.0 : (completedCount / totalCount).clamp(0.0, 1.0);
}

/// Immutable state exposed by [dashboardProvider].
@immutable
class DashboardState {
  const DashboardState({
    this.isLoading = false,
    this.errorMessage,
    this.pathways = const <DashboardPathwaySummary>[],
    this.todayTasks = const <DashboardTaskItem>[],
  });

  final bool isLoading;
  final String? errorMessage;
  final List<DashboardPathwaySummary> pathways;
  final List<DashboardTaskItem> todayTasks;

  bool get hasActivePathways => pathways.isNotEmpty;

  int get totalTaskCount => todayTasks.length;

  int get completedTaskCount =>
      todayTasks.where((item) => item.isCompleted).length;

  int get skippedTaskCount =>
      todayTasks.where((item) => !item.isCompleted && item.isSkipped).length;

  int get handledTaskCount => todayTasks.where((item) => item.isHandled).length;

  double get completionRatio => totalTaskCount <= 0
      ? 0.0
      : (handledTaskCount / totalTaskCount).clamp(0.0, 1.0);

  int get completionPercent => (completionRatio * 100).round();

  bool get isAllComplete =>
      totalTaskCount > 0 && handledTaskCount == totalTaskCount;
}

/// Formats a task's 24-hour (`HH:mm`) or display reminder string cleanly.
String formatReminderLabel(
  String? rawTime, {
  String? fallbackTime,
  String defaultLabel = 'Flexible',
}) {
  final candidate = (rawTime?.trim().isNotEmpty ?? false)
      ? rawTime!.trim()
      : (fallbackTime?.trim().isNotEmpty ?? false)
      ? fallbackTime!.trim()
      : '';
  if (candidate.isEmpty) {
    return defaultLabel;
  }

  final match = _twentyFourHourRe.firstMatch(candidate);
  if (match == null) {
    return candidate;
  }

  final hour24 = int.parse(match.group(1)!);
  final minute = match.group(2)!;
  final period = hour24 < 12 ? 'AM' : 'PM';
  final hour12 = hour24 % 12 == 0 ? 12 : hour24 % 12;
  return '$hour12:$minute $period';
}

/// Selects today's tasks for [pathway] using its current active phase and
/// weekday schedule, with safe fallback to the active phase's tasks when none
/// match the exact weekday.
List<Task> selectTodayTasksForPathway(
  PersistedPathway pathway, {
  DateTime? now,
}) {
  final phases = pathway.roadmap.phases;
  if (phases.isEmpty) {
    return const <Task>[];
  }

  final referenceNow = (now ?? DateTime.now()).toLocal();
  final createdLocal = pathway.createdAt.toLocal();
  final elapsedDays = referenceNow.difference(createdLocal).inDays;
  final weekIndex = elapsedDays <= 0
      ? 0
      : (elapsedDays ~/ 7).clamp(0, phases.length - 1);

  Phase activePhase = phases[weekIndex];
  if (activePhase.tasks.isEmpty) {
    final nonEmpty = phases.where((phase) => phase.tasks.isNotEmpty);
    if (nonEmpty.isEmpty) {
      return const <Task>[];
    }
    activePhase = nonEmpty.first;
  }

  final todayCode = _weekdayCodes[referenceNow.weekday - 1];
  final scheduledToday = activePhase.tasks.where((task) {
    if (task.dayOfWeek.isEmpty) {
      return true;
    }
    return task.dayOfWeek.any((day) {
      final normalized = day.trim().toLowerCase();
      return normalized == todayCode || normalized.startsWith(todayCode);
    });
  }).toList();

  if (scheduledToday.isNotEmpty) {
    return List<Task>.unmodifiable(scheduledToday);
  }
  return List<Task>.unmodifiable(activePhase.tasks);
}

String buildDashboardTaskKey(String pathwayId, Task task, int index) {
  final cleanTaskId = task.taskId.trim();
  return cleanTaskId.isEmpty
      ? '$pathwayId::idx_$index'
      : '$pathwayId::$cleanTaskId';
}

/// Holds local completion, skip, task modification, and reminder overrides
/// layered cleanly over [roadmapProvider] without mutating Firestore directly.
class DashboardController extends Notifier<Map<String, DashboardTaskOverride>> {
  @override
  Map<String, DashboardTaskOverride> build() {
    ref.watch(
      roadmapProvider.select(
        (roadmapState) =>
            roadmapState.activePathways.map((p) => p.id).join(','),
      ),
    );
    return const <String, DashboardTaskOverride>{};
  }

  void toggleComplete(DashboardTaskItem item) {
    final current = state[item.keyId] ?? const DashboardTaskOverride();
    final nextCompleted = !item.isCompleted;
    state = <String, DashboardTaskOverride>{
      ...state,
      item.keyId: current.copyWith(
        isCompleted: nextCompleted,
        isSkipped: false,
      ),
    };
  }

  void toggleSkip(DashboardTaskItem item) {
    final current = state[item.keyId] ?? const DashboardTaskOverride();
    final nextSkipped = !item.isSkipped;
    state = <String, DashboardTaskOverride>{
      ...state,
      item.keyId: current.copyWith(isCompleted: false, isSkipped: nextSkipped),
    };
  }

  void updateTaskDetails(
    DashboardTaskItem item, {
    required String title,
    required int durationMinutes,
  }) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) return;

    final safeDuration = durationMinutes < 1 ? 1 : durationMinutes;
    final current = state[item.keyId] ?? const DashboardTaskOverride();
    state = <String, DashboardTaskOverride>{
      ...state,
      item.keyId: current.copyWith(
        customTitle: trimmed,
        customDurationMinutes: safeDuration,
      ),
    };
  }

  void updateReminderTime(DashboardTaskItem item, String reminderTime) {
    final trimmed = reminderTime.trim();
    if (trimmed.isEmpty) return;

    final current = state[item.keyId] ?? const DashboardTaskOverride();
    state = <String, DashboardTaskOverride>{
      ...state,
      item.keyId: current.copyWith(customReminderTime: trimmed),
    };
  }
}

final dashboardControllerProvider =
    NotifierProvider<DashboardController, Map<String, DashboardTaskOverride>>(
      DashboardController.new,
    );

/// Derived dashboard state combining active pathways, user reminder defaults,
/// and immediate local task interactions.
final dashboardProvider = Provider<DashboardState>((ref) {
  final roadmapState = ref.watch(roadmapProvider);
  final overrides = ref.watch(dashboardControllerProvider);
  final preferredReminder = ref.watch(
    userProfileProvider.select((profile) => profile?.preferredReminderTime),
  );

  final activePathways = roadmapState.activePathways;
  if (roadmapState.isLoading && roadmapState.pathways.isEmpty) {
    return const DashboardState(isLoading: true);
  }
  if (roadmapState.errorMessage != null && roadmapState.pathways.isEmpty) {
    return DashboardState(errorMessage: roadmapState.errorMessage);
  }

  final todayTasks = <DashboardTaskItem>[];
  final pathwaySummaries = <DashboardPathwaySummary>[];

  for (final pathway in activePathways) {
    final selectedTasks = selectTodayTasksForPathway(pathway);
    final seenTaskKeys = <String>{};
    final completedTaskKeys = <String>{};

    for (var i = 0; i < selectedTasks.length; i++) {
      final task = selectedTasks[i];
      var keyId = buildDashboardTaskKey(pathway.id, task, i);
      if (!seenTaskKeys.add(keyId)) {
        keyId = '$keyId#$i';
        seenTaskKeys.add(keyId);
      }

      final override = overrides[keyId];
      final isCompleted = override?.isCompleted ?? task.isCompleted;
      if (isCompleted) {
        completedTaskKeys.add(keyId);
      }
      final isSkipped = override?.isSkipped ?? false;
      final title = override?.customTitle ?? task.title;
      final durationMinutes =
          override?.customDurationMinutes ?? task.durationMinutes;
      final reminderTime = formatReminderLabel(
        override?.customReminderTime ??
            task.customReminderTime ??
            task.recommendedTime,
        fallbackTime: preferredReminder,
      );

      todayTasks.add(
        DashboardTaskItem(
          keyId: keyId,
          pathwayId: pathway.id,
          pathwayTitle: pathway.roadmap.title,
          task: task,
          title: title,
          durationMinutes: durationMinutes,
          reminderTime: reminderTime,
          isCompleted: isCompleted,
          isSkipped: isSkipped,
        ),
      );
    }

    // Compute overall pathway progress incorporating local completion overrides.
    final allTasks = pathway.allTasks;
    final seenAllKeys = <String>{};
    var pathwayCompleted = 0;
    for (var i = 0; i < allTasks.length; i++) {
      final task = allTasks[i];
      var keyId = buildDashboardTaskKey(pathway.id, task, i);
      if (!seenAllKeys.add(keyId)) {
        keyId = '$keyId#$i';
        seenAllKeys.add(keyId);
      }
      final override = overrides[keyId];
      if (override?.isCompleted ?? task.isCompleted) {
        pathwayCompleted++;
      }
    }

    pathwaySummaries.add(
      DashboardPathwaySummary(
        pathway: pathway,
        completedCount: pathwayCompleted,
        totalCount: allTasks.length,
      ),
    );
  }

  return DashboardState(
    pathways: List<DashboardPathwaySummary>.unmodifiable(pathwaySummaries),
    todayTasks: List<DashboardTaskItem>.unmodifiable(todayTasks),
  );
});
