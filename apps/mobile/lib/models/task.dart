import 'package:flutter/foundation.dart';

/// Single actionable habit or routine task inside a [Phase].
@immutable
class Task {
  const Task({
    required this.taskId,
    required this.title,
    this.description = '',
    this.durationMinutes = 0,
    this.frequency = 'daily',
    this.dayOfWeek = const <String>[],
    this.recommendedTime,
    this.equipmentNeeded = const <String>[],
    this.customReminderTime,
    this.completedAt,
    this.isCompleted = false,
    this.isSkipped = false,
    this.safetyNote,
    this.sets,
    this.repetitions,
    this.restBetweenSets,
    this.mainVariation,
    this.easierVariation,
    this.progressionTip,
    this.holdDurationSeconds,
  });

  final String taskId;
  final String title;
  final String description;
  final int durationMinutes;
  final String frequency;
  final List<String> dayOfWeek;
  final String? recommendedTime;
  final List<String> equipmentNeeded;
  final String? customReminderTime;
  final DateTime? completedAt;
  final bool isCompleted;
  final bool isSkipped;
  final String? safetyNote;
  final int? sets;
  final int? repetitions;
  final String? restBetweenSets;
  final String? mainVariation;
  final String? easierVariation;
  final String? progressionTip;
  final int? holdDurationSeconds;

  factory Task.fromJson(Map<String, dynamic> json) {
    final completedAtRaw = json['completedAt'];
    final completedAt = _parseDateTime(completedAtRaw);
    final rawDays = json['dayOfWeek'];
    final rawEquipment = json['equipmentNeeded'];

    return Task(
      taskId: _asString(json['taskId'] ?? json['id']),
      title: _asString(json['title']),
      description: _asString(json['description']),
      durationMinutes: _asInt(json['durationMinutes']) ?? 0,
      frequency: _asString(json['frequency'], fallback: 'daily'),
      dayOfWeek: _asStringList(rawDays),
      recommendedTime: _asNullableString(json['recommendedTime']),
      equipmentNeeded: _asStringList(rawEquipment),
      customReminderTime: _asNullableString(json['customReminderTime']),
      completedAt: completedAt,
      isCompleted: json['isCompleted'] as bool? ?? completedAt != null,
      isSkipped: json['isSkipped'] as bool? ?? false,
      safetyNote: _asNullableString(json['safetyNote'] ?? json['safetyNotes']),
      sets: _asInt(json['sets']),
      repetitions: _asInt(json['repetitions']),
      restBetweenSets: _asNullableString(json['restBetweenSets']),
      mainVariation: _asNullableString(json['mainVariation']),
      easierVariation: _asNullableString(json['easierVariation']),
      progressionTip: _asNullableString(json['progressionTip']),
      holdDurationSeconds: _asInt(json['holdDurationSeconds']),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'taskId': taskId,
      'title': title,
      'description': description,
      'durationMinutes': durationMinutes,
      'frequency': frequency,
      'dayOfWeek': List<String>.from(dayOfWeek),
      if (recommendedTime != null) 'recommendedTime': recommendedTime,
      'equipmentNeeded': List<String>.from(equipmentNeeded),
      if (customReminderTime != null) 'customReminderTime': customReminderTime,
      if (completedAt != null) 'completedAt': completedAt!.toIso8601String(),
      'isCompleted': isCompleted,
      'isSkipped': isSkipped,
      if (safetyNote != null) 'safetyNote': safetyNote,
      if (sets != null) 'sets': sets,
      if (repetitions != null) 'repetitions': repetitions,
      if (restBetweenSets != null) 'restBetweenSets': restBetweenSets,
      if (mainVariation != null) 'mainVariation': mainVariation,
      if (easierVariation != null) 'easierVariation': easierVariation,
      if (progressionTip != null) 'progressionTip': progressionTip,
      if (holdDurationSeconds != null)
        'holdDurationSeconds': holdDurationSeconds,
    };
  }

  Task copyWith({
    String? taskId,
    String? title,
    String? description,
    int? durationMinutes,
    String? frequency,
    List<String>? dayOfWeek,
    String? recommendedTime,
    bool clearRecommendedTime = false,
    List<String>? equipmentNeeded,
    String? customReminderTime,
    bool clearCustomReminderTime = false,
    DateTime? completedAt,
    bool clearCompletedAt = false,
    bool? isCompleted,
    bool? isSkipped,
    String? safetyNote,
    int? sets,
    int? repetitions,
    String? restBetweenSets,
    String? mainVariation,
    String? easierVariation,
    String? progressionTip,
    int? holdDurationSeconds,
  }) {
    return Task(
      taskId: taskId ?? this.taskId,
      title: title ?? this.title,
      description: description ?? this.description,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      frequency: frequency ?? this.frequency,
      dayOfWeek: List<String>.unmodifiable(dayOfWeek ?? this.dayOfWeek),
      recommendedTime: clearRecommendedTime
          ? null
          : (recommendedTime ?? this.recommendedTime),
      equipmentNeeded: List<String>.unmodifiable(
        equipmentNeeded ?? this.equipmentNeeded,
      ),
      customReminderTime: clearCustomReminderTime
          ? null
          : (customReminderTime ?? this.customReminderTime),
      completedAt: clearCompletedAt ? null : (completedAt ?? this.completedAt),
      isCompleted: isCompleted ?? this.isCompleted,
      isSkipped: isSkipped ?? this.isSkipped,
      safetyNote: safetyNote ?? this.safetyNote,
      sets: sets ?? this.sets,
      repetitions: repetitions ?? this.repetitions,
      restBetweenSets: restBetweenSets ?? this.restBetweenSets,
      mainVariation: mainVariation ?? this.mainVariation,
      easierVariation: easierVariation ?? this.easierVariation,
      progressionTip: progressionTip ?? this.progressionTip,
      holdDurationSeconds: holdDurationSeconds ?? this.holdDurationSeconds,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Task &&
        other.taskId == taskId &&
        other.title == title &&
        other.description == description &&
        other.durationMinutes == durationMinutes &&
        other.frequency == frequency &&
        listEquals(other.dayOfWeek, dayOfWeek) &&
        other.recommendedTime == recommendedTime &&
        listEquals(other.equipmentNeeded, equipmentNeeded) &&
        other.customReminderTime == customReminderTime &&
        other.completedAt == completedAt &&
        other.isCompleted == isCompleted &&
        other.isSkipped == isSkipped &&
        other.safetyNote == safetyNote &&
        other.sets == sets &&
        other.repetitions == repetitions &&
        other.restBetweenSets == restBetweenSets &&
        other.mainVariation == mainVariation &&
        other.easierVariation == easierVariation &&
        other.progressionTip == progressionTip &&
        other.holdDurationSeconds == holdDurationSeconds;
  }

  @override
  int get hashCode => Object.hashAll(<Object?>[
    taskId,
    title,
    description,
    durationMinutes,
    frequency,
    Object.hashAll(dayOfWeek),
    recommendedTime,
    Object.hashAll(equipmentNeeded),
    customReminderTime,
    completedAt,
    isCompleted,
    isSkipped,
    safetyNote,
    sets,
    repetitions,
    restBetweenSets,
    mainVariation,
    easierVariation,
    progressionTip,
    holdDurationSeconds,
  ]);
}

String _asString(Object? value, {String fallback = ''}) {
  if (value is String) return value;
  return value?.toString() ?? fallback;
}

String? _asNullableString(Object? value) {
  if (value == null) return null;
  final str = value.toString();
  return str.isEmpty ? null : str;
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value);
  return null;
}

List<String> _asStringList(Object? value) {
  if (value is Iterable) {
    return List<String>.unmodifiable(value.map((item) => item.toString()));
  }
  return const <String>[];
}

DateTime? _parseDateTime(Object? value) {
  if (value is DateTime) return value;
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  return null;
}
