import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:bloompath/models/milestone.dart';
import 'package:bloompath/models/phase.dart';
import 'package:bloompath/models/roadmap.dart';
import 'package:bloompath/models/task.dart';

const bool _useMockPersistenceEnv = bool.fromEnvironment(
  'USE_MOCK_AI',
  defaultValue: false,
);

/// Returns whether local mock persistence should be used instead of Firestore.
bool shouldUseMockPersistence() {
  if (_useMockPersistenceEnv) return true;
  try {
    return Firebase.apps.isEmpty;
  } catch (_) {
    return true;
  }
}

/// Lifecycle status of a persisted user pathway.
enum PathwayStatus { active, paused, archived, completed }

/// Parses a persisted status string safely, defaulting to [PathwayStatus.active].
PathwayStatus parsePathwayStatus(String? raw) {
  switch (raw?.trim().toLowerCase()) {
    case 'paused':
      return PathwayStatus.paused;
    case 'archived':
      return PathwayStatus.archived;
    case 'completed':
      return PathwayStatus.completed;
    case 'active':
    default:
      return PathwayStatus.active;
  }
}

/// Normalizes a roadmap origin string to `'ai'` or `'template'`.
String normalizePathwaySource(String? source) {
  return source?.trim().toLowerCase() == 'ai' ? 'ai' : 'template';
}

/// A persisted user pathway together with its reconstructed [Roadmap] and tasks.
@immutable
class PersistedPathway {
  const PersistedPathway({
    required this.id,
    required this.uid,
    required this.roadmap,
    required this.source,
    required this.status,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String uid;
  final Roadmap roadmap;
  final String source;
  final PathwayStatus status;
  final DateTime createdAt;
  final DateTime updatedAt;

  bool get isAiGenerated => normalizePathwaySource(source) == 'ai';

  /// Flattened ordered list of every task belonging to this pathway.
  List<Task> get allTasks =>
      List<Task>.unmodifiable(roadmap.phases.expand((phase) => phase.tasks));

  int get taskCount => allTasks.length;

  int get completedTaskCount =>
      allTasks.where((task) => task.isCompleted).length;

  /// Fraction of tasks completed, from 0.0 to 1.0.
  double get progress => taskCount == 0 ? 0 : completedTaskCount / taskCount;

  PersistedPathway copyWith({
    String? id,
    String? uid,
    Roadmap? roadmap,
    String? source,
    PathwayStatus? status,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return PersistedPathway(
      id: id ?? this.id,
      uid: uid ?? this.uid,
      roadmap: roadmap ?? this.roadmap,
      source: source ?? this.source,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is PersistedPathway &&
        other.id == id &&
        other.uid == uid &&
        other.roadmap == roadmap &&
        other.source == source &&
        other.status == status &&
        other.createdAt == createdAt &&
        other.updatedAt == updatedAt;
  }

  @override
  int get hashCode =>
      Object.hash(id, uid, roadmap, source, status, createdAt, updatedAt);
}

/// Persistence contract for saving, watching, fetching, archiving, and
/// deleting user pathways and their flattened task subcollections.
abstract class PathwayPersistenceService {
  Future<PersistedPathway> saveRoadmap(
    String uid,
    Roadmap roadmap, {
    String source = 'template',
  });

  Stream<List<PersistedPathway>> watchPathways(String uid);

  Future<List<PersistedPathway>> fetchPathways(String uid);

  Future<void> archivePathway(String uid, String pathwayId);

  Future<void> deletePathway(String uid, String pathwayId);

  /// Updates the lifecycle [status] of a pathway (pause / resume / archive).
  Future<void> updatePathwayStatus(
    String uid,
    String pathwayId,
    PathwayStatus status,
  ) {
    throw UnimplementedError('updatePathwayStatus is not implemented.');
  }

  /// Persists mutable fields of one [task] (completion, skip, reminder).
  Future<void> updateTask(String uid, String pathwayId, Task task) {
    throw UnimplementedError('updateTask is not implemented.');
  }
}

class _FlattenedTaskDoc {
  const _FlattenedTaskDoc({required this.docId, required this.data});

  final String docId;
  final Map<String, dynamic> data;
}

class _FlattenedPathwayPayload {
  const _FlattenedPathwayPayload({
    required this.pathwayId,
    required this.pathwayData,
    required this.taskDocs,
    required this.persistedPathway,
  });

  final String pathwayId;
  final Map<String, dynamic> pathwayData;
  final List<_FlattenedTaskDoc> taskDocs;
  final PersistedPathway persistedPathway;
}

_FlattenedPathwayPayload _flattenRoadmap({
  required String uid,
  required String pathwayId,
  required Roadmap roadmap,
  required String source,
  required DateTime now,
}) {
  final normalizedSource = normalizePathwaySource(source);
  final usedTaskDocIds = <String>{};
  final flattenedTasks = <_FlattenedTaskDoc>[];
  final phaseMetadata = <Map<String, dynamic>>[];

  var orderIndex = 0;
  var completedTaskCount = 0;

  for (final phase in roadmap.phases) {
    final phaseTaskIds = <String>[];

    for (final task in phase.tasks) {
      final baseId = _sanitizeTaskDocId(
        task.taskId,
        phaseNumber: phase.phaseNumber,
        orderIndex: orderIndex,
      );
      var uniqueDocId = baseId;
      var suffix = 1;
      while (!usedTaskDocIds.add(uniqueDocId)) {
        uniqueDocId = '${baseId}_$suffix';
        suffix++;
      }

      if (task.isCompleted) {
        completedTaskCount++;
      }
      phaseTaskIds.add(uniqueDocId);

      final taskMap = task.toJson()
        ..['taskId'] = task.taskId.trim().isEmpty ? uniqueDocId : task.taskId
        ..['pathwayId'] = pathwayId
        ..['phaseNumber'] = phase.phaseNumber
        ..['orderIndex'] = orderIndex
        ..['createdAt'] = now.toIso8601String()
        ..['updatedAt'] = now.toIso8601String();

      flattenedTasks.add(_FlattenedTaskDoc(docId: uniqueDocId, data: taskMap));
      orderIndex++;
    }

    phaseMetadata.add(<String, dynamic>{
      'phaseNumber': phase.phaseNumber,
      'title': phase.title,
      if (phase.description != null) 'description': phase.description,
      if (phase.weeks != null) 'weeks': phase.weeks,
      if (phase.durationWeeks != null) 'durationWeeks': phase.durationWeeks,
      'taskIds': phaseTaskIds,
    });
  }

  final pathwayData = <String, dynamic>{
    'id': pathwayId,
    'pathwayId': pathwayId,
    'templateId': roadmap.id,
    'uid': uid,
    'title': roadmap.title,
    'category': roadmap.category,
    'description': roadmap.description,
    'targetAudience': roadmap.targetAudience,
    'estimatedDurationWeeks': roadmap.estimatedDurationWeeks,
    'safetyDisclaimer': roadmap.safetyDisclaimer,
    'status': PathwayStatus.active.name,
    'source': normalizedSource,
    'phases': phaseMetadata,
    'milestones': roadmap.milestones.map((m) => m.toJson()).toList(),
    if (roadmap.weeklySchedule != null)
      'weeklySchedule': Map<String, dynamic>.from(roadmap.weeklySchedule!),
    'taskCount': flattenedTasks.length,
    'completedTaskCount': completedTaskCount,
    'createdAt': now.toIso8601String(),
    'updatedAt': now.toIso8601String(),
  };

  final persisted = PersistedPathway(
    id: pathwayId,
    uid: uid,
    roadmap: roadmap.copyWith(id: pathwayId, createdAt: now),
    source: normalizedSource,
    status: PathwayStatus.active,
    createdAt: now,
    updatedAt: now,
  );

  return _FlattenedPathwayPayload(
    pathwayId: pathwayId,
    pathwayData: pathwayData,
    taskDocs: flattenedTasks,
    persistedPathway: persisted,
  );
}

PersistedPathway _reconstructPersistedPathway({
  required String pathwayId,
  required String uid,
  required Map<String, dynamic> pathwayData,
  required List<Map<String, dynamic>> taskDocs,
}) {
  final sortedTaskDocs = List<Map<String, dynamic>>.from(taskDocs)
    ..sort((a, b) {
      final orderA = _asInt(a['orderIndex']);
      final orderB = _asInt(b['orderIndex']);
      if (orderA != null && orderB != null && orderA != orderB) {
        return orderA.compareTo(orderB);
      }
      final phaseA = _asInt(a['phaseNumber']) ?? 1;
      final phaseB = _asInt(b['phaseNumber']) ?? 1;
      return phaseA.compareTo(phaseB);
    });

  final tasksByPhase = <int, List<Task>>{};
  for (final taskMap in sortedTaskDocs) {
    final phaseNumber = _asInt(taskMap['phaseNumber']) ?? 1;
    tasksByPhase
        .putIfAbsent(phaseNumber, () => <Task>[])
        .add(Task.fromJson(taskMap));
  }

  final phases = <Phase>[];
  final seenPhases = <int>{};
  final rawPhases = pathwayData['phases'];
  if (rawPhases is Iterable) {
    for (final item in rawPhases.whereType<Map>()) {
      final phaseMap = Map<String, dynamic>.from(item);
      final phaseNumber =
          _asInt(phaseMap['phaseNumber']) ?? (phases.length + 1);
      seenPhases.add(phaseNumber);
      final inlineRawTasks = phaseMap['tasks'];
      final subcollectionTasks = tasksByPhase[phaseNumber];
      final tasks = subcollectionTasks != null
          ? List<Task>.unmodifiable(subcollectionTasks)
          : (inlineRawTasks is Iterable
                ? List<Task>.unmodifiable(
                    inlineRawTasks.whereType<Map>().map(
                      (t) => Task.fromJson(Map<String, dynamic>.from(t)),
                    ),
                  )
                : const <Task>[]);

      phases.add(
        Phase(
          phaseNumber: phaseNumber,
          title: (phaseMap['title'] as String?) ?? 'Phase $phaseNumber',
          description: phaseMap['description'] as String?,
          weeks: phaseMap['weeks'] as String?,
          durationWeeks: _asInt(phaseMap['durationWeeks']),
          tasks: tasks,
        ),
      );
    }
  }

  // Include any orphan tasks whose phase metadata was missing.
  final extraPhaseNumbers =
      tasksByPhase.keys
          .where((phaseNum) => !seenPhases.contains(phaseNum))
          .toList()
        ..sort();
  for (final phaseNumber in extraPhaseNumbers) {
    phases.add(
      Phase(
        phaseNumber: phaseNumber,
        title: 'Phase $phaseNumber',
        tasks: List<Task>.unmodifiable(tasksByPhase[phaseNumber]!),
      ),
    );
  }

  final rawMilestones = pathwayData['milestones'];
  final milestones = rawMilestones is Iterable
      ? List<Milestone>.unmodifiable(
          rawMilestones.whereType<Map>().map(
            (m) => Milestone.fromJson(Map<String, dynamic>.from(m)),
          ),
        )
      : const <Milestone>[];

  final rawSchedule = pathwayData['weeklySchedule'];
  final schedule = rawSchedule is Map
      ? Map<String, dynamic>.unmodifiable(
          Map<String, dynamic>.from(rawSchedule),
        )
      : null;

  final createdAt = _parseDateTime(pathwayData['createdAt']) ?? DateTime.now();
  final updatedAt = _parseDateTime(pathwayData['updatedAt']) ?? createdAt;

  final roadmap = Roadmap(
    id: pathwayId,
    title: (pathwayData['title'] as String?) ?? '',
    category: (pathwayData['category'] as String?) ?? 'wellness',
    description: (pathwayData['description'] as String?) ?? '',
    targetAudience: (pathwayData['targetAudience'] as String?) ?? '',
    estimatedDurationWeeks: _asInt(pathwayData['estimatedDurationWeeks']) ?? 1,
    safetyDisclaimer: (pathwayData['safetyDisclaimer'] as String?) ?? '',
    milestones: milestones,
    phases: List<Phase>.unmodifiable(phases),
    weeklySchedule: schedule,
    createdAt: createdAt,
  );

  return PersistedPathway(
    id: pathwayId,
    uid: uid,
    roadmap: roadmap,
    source: normalizePathwaySource(pathwayData['source'] as String?),
    status: parsePathwayStatus(pathwayData['status'] as String?),
    createdAt: createdAt,
    updatedAt: updatedAt,
  );
}

/// Production Cloud Firestore implementation using atomic [WriteBatch] writes
/// under `users/{uid}/pathways/{pathwayId}` and `tasks/{taskId}`.
class FirestoreService implements PathwayPersistenceService {
  FirestoreService({FirebaseFirestore? firestore, DateTime Function()? clock})
    : _injectedFirestore = firestore,
      _clock = clock ?? _defaultUtcClock;

  final FirebaseFirestore? _injectedFirestore;
  final DateTime Function() _clock;

  FirebaseFirestore get _db => _injectedFirestore ?? FirebaseFirestore.instance;

  CollectionReference<Map<String, dynamic>> _pathwaysRef(String uid) {
    return _db.collection('users').doc(uid).collection('pathways');
  }

  @override
  Future<PersistedPathway> saveRoadmap(
    String uid,
    Roadmap roadmap, {
    String source = 'template',
  }) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) {
      throw ArgumentError.value(uid, 'uid', 'User ID must not be empty.');
    }
    if (roadmap.title.trim().isEmpty) {
      throw ArgumentError('Roadmap title must not be empty.');
    }

    final pathwayRef = _pathwaysRef(cleanUid).doc();
    final now = _clock();
    final flattened = _flattenRoadmap(
      uid: cleanUid,
      pathwayId: pathwayRef.id,
      roadmap: roadmap,
      source: source,
      now: now,
    );

    if (flattened.taskDocs.length + 1 > 500) {
      throw StateError(
        'Roadmap exceeds the single-batch 500-document Firestore limit.',
      );
    }

    final firestorePathwayData =
        Map<String, dynamic>.from(flattened.pathwayData)
          ..['createdAt'] = FieldValue.serverTimestamp()
          ..['updatedAt'] = FieldValue.serverTimestamp();

    final batch = _db.batch();
    batch.set(pathwayRef, firestorePathwayData);

    final tasksRef = pathwayRef.collection('tasks');
    for (final taskDoc in flattened.taskDocs) {
      final firestoreTaskData = Map<String, dynamic>.from(taskDoc.data)
        ..['createdAt'] = FieldValue.serverTimestamp()
        ..['updatedAt'] = FieldValue.serverTimestamp();
      batch.set(tasksRef.doc(taskDoc.docId), firestoreTaskData);
    }

    await batch.commit();
    return flattened.persistedPathway;
  }

  @override
  Stream<List<PersistedPathway>> watchPathways(String uid) {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) {
      return Stream<List<PersistedPathway>>.value(const <PersistedPathway>[]);
    }

    return _pathwaysRef(cleanUid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .asyncMap(
          (snapshot) => Future.wait(
            snapshot.docs.map((doc) => _hydratePathwayDoc(cleanUid, doc)),
          ),
        );
  }

  @override
  Future<List<PersistedPathway>> fetchPathways(String uid) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) return const <PersistedPathway>[];

    final snapshot = await _pathwaysRef(
      cleanUid,
    ).orderBy('createdAt', descending: true).get();

    return Future.wait(
      snapshot.docs.map((doc) => _hydratePathwayDoc(cleanUid, doc)),
    );
  }

  @override
  Future<void> archivePathway(String uid, String pathwayId) async {
    final cleanUid = uid.trim();
    final cleanPathwayId = pathwayId.trim();
    if (cleanUid.isEmpty || cleanPathwayId.isEmpty) {
      throw ArgumentError('uid and pathwayId must not be empty.');
    }

    await _pathwaysRef(cleanUid).doc(cleanPathwayId).update(<String, dynamic>{
      'status': PathwayStatus.archived.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> updatePathwayStatus(
    String uid,
    String pathwayId,
    PathwayStatus status,
  ) async {
    final cleanUid = uid.trim();
    final cleanPathwayId = pathwayId.trim();
    if (cleanUid.isEmpty || cleanPathwayId.isEmpty) {
      throw ArgumentError('uid and pathwayId must not be empty.');
    }

    await _pathwaysRef(cleanUid).doc(cleanPathwayId).update(<String, dynamic>{
      'status': status.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  @override
  Future<void> updateTask(String uid, String pathwayId, Task task) async {
    final cleanUid = uid.trim();
    final cleanPathwayId = pathwayId.trim();
    if (cleanUid.isEmpty || cleanPathwayId.isEmpty) {
      throw ArgumentError('uid and pathwayId must not be empty.');
    }

    final tasksRef = _pathwaysRef(
      cleanUid,
    ).doc(cleanPathwayId).collection('tasks');
    final snapshot = await tasksRef
        .where('taskId', isEqualTo: task.taskId)
        .limit(1)
        .get();
    if (snapshot.docs.isEmpty) {
      throw StateError('Task "${task.taskId}" not found for pathway.');
    }

    final data = task.toJson()..['updatedAt'] = FieldValue.serverTimestamp();
    if (task.completedAt == null) {
      data['completedAt'] = FieldValue.delete();
    }
    if (task.customReminderTime == null) {
      data['customReminderTime'] = FieldValue.delete();
    }
    await snapshot.docs.first.reference.update(data);
  }

  @override
  Future<void> deletePathway(String uid, String pathwayId) async {
    final cleanUid = uid.trim();
    final cleanPathwayId = pathwayId.trim();
    if (cleanUid.isEmpty || cleanPathwayId.isEmpty) {
      throw ArgumentError('uid and pathwayId must not be empty.');
    }

    final pathwayRef = _pathwaysRef(cleanUid).doc(cleanPathwayId);
    final taskSnapshot = await pathwayRef.collection('tasks').get();

    const chunkLimit = 450;
    final taskRefs = taskSnapshot.docs.map((doc) => doc.reference).toList();

    for (var i = 0; i < taskRefs.length; i += chunkLimit) {
      final batch = _db.batch();
      final end = (i + chunkLimit < taskRefs.length)
          ? i + chunkLimit
          : taskRefs.length;
      for (var j = i; j < end; j++) {
        batch.delete(taskRefs[j]);
      }
      final isFinalBatch = end == taskRefs.length;
      if (isFinalBatch) {
        batch.delete(pathwayRef);
      }
      await batch.commit();
    }

    if (taskRefs.isEmpty) {
      final batch = _db.batch();
      batch.delete(pathwayRef);
      await batch.commit();
    }
  }

  Future<PersistedPathway> _hydratePathwayDoc(
    String uid,
    QueryDocumentSnapshot<Map<String, dynamic>> doc,
  ) async {
    final tasksSnapshot = await doc.reference
        .collection('tasks')
        .orderBy('orderIndex')
        .get();

    return _reconstructPersistedPathway(
      pathwayId: doc.id,
      uid: uid,
      pathwayData: doc.data(),
      taskDocs: tasksSnapshot.docs.map((t) => t.data()).toList(),
    );
  }
}

/// Local [SharedPreferences]-backed persistence mirror used when
/// `USE_MOCK_AI=true` or Firebase is not initialized (e.g. Chrome preview and
/// unit/widget tests).
class MockFirestoreService implements PathwayPersistenceService {
  MockFirestoreService({this.prefs, DateTime Function()? clock})
    : _clock = clock ?? _defaultUtcClock;

  static const String storageKeyPrefix = 'bloompath_mock_pathways_v1';

  final SharedPreferences? prefs;
  final DateTime Function() _clock;
  final Map<String, StreamController<List<PersistedPathway>>> _controllers =
      <String, StreamController<List<PersistedPathway>>>{};
  final Map<String, List<Map<String, dynamic>>> _memoryFallback =
      <String, List<Map<String, dynamic>>>{};
  int _idSequence = 0;

  static String storageKeyFor(String uid) =>
      '${storageKeyPrefix}_${uid.trim()}';

  @override
  Future<PersistedPathway> saveRoadmap(
    String uid,
    Roadmap roadmap, {
    String source = 'template',
  }) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) {
      throw ArgumentError.value(uid, 'uid', 'User ID must not be empty.');
    }
    if (roadmap.title.trim().isEmpty) {
      throw ArgumentError('Roadmap title must not be empty.');
    }

    final now = _clock();
    _idSequence++;
    final sanitizedId = _sanitizeIdSegment(roadmap.id);
    final baseSlug = sanitizedId.isEmpty ? 'pathway' : sanitizedId;
    final pathwayId = '${baseSlug}_${now.microsecondsSinceEpoch}_$_idSequence';

    final flattened = _flattenRoadmap(
      uid: cleanUid,
      pathwayId: pathwayId,
      roadmap: roadmap,
      source: source,
      now: now,
    );

    final records = await _readRecords(cleanUid);
    records.insert(0, <String, dynamic>{
      'pathway': flattened.pathwayData,
      'tasks': flattened.taskDocs.map((t) => t.data).toList(),
    });
    await _writeRecords(cleanUid, records);
    _notify(cleanUid, records);

    return flattened.persistedPathway;
  }

  @override
  Stream<List<PersistedPathway>> watchPathways(String uid) async* {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) {
      yield const <PersistedPathway>[];
      return;
    }

    yield await fetchPathways(cleanUid);
    final controller = _controllers.putIfAbsent(
      cleanUid,
      () => StreamController<List<PersistedPathway>>.broadcast(),
    );
    yield* controller.stream;
  }

  @override
  Future<List<PersistedPathway>> fetchPathways(String uid) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) return const <PersistedPathway>[];

    final records = await _readRecords(cleanUid);
    return _decodeRecords(cleanUid, records);
  }

  @override
  Future<void> archivePathway(String uid, String pathwayId) async {
    final cleanUid = uid.trim();
    final cleanPathwayId = pathwayId.trim();
    if (cleanUid.isEmpty || cleanPathwayId.isEmpty) {
      throw ArgumentError('uid and pathwayId must not be empty.');
    }

    final records = await _readRecords(cleanUid);
    var updated = false;
    final nowIso = _clock().toIso8601String();

    for (final record in records) {
      final pathwayMap = record['pathway'];
      if (pathwayMap is Map && pathwayMap['id'] == cleanPathwayId) {
        pathwayMap['status'] = PathwayStatus.archived.name;
        pathwayMap['updatedAt'] = nowIso;
        updated = true;
        break;
      }
    }

    if (!updated) {
      throw StateError('Pathway "$cleanPathwayId" not found for user.');
    }

    await _writeRecords(cleanUid, records);
    _notify(cleanUid, records);
  }

  @override
  Future<void> updatePathwayStatus(
    String uid,
    String pathwayId,
    PathwayStatus status,
  ) async {
    final cleanUid = uid.trim();
    final cleanPathwayId = pathwayId.trim();
    if (cleanUid.isEmpty || cleanPathwayId.isEmpty) {
      throw ArgumentError('uid and pathwayId must not be empty.');
    }

    final records = await _readRecords(cleanUid);
    var updated = false;
    final nowIso = _clock().toIso8601String();

    for (final record in records) {
      final pathwayMap = record['pathway'];
      if (pathwayMap is Map && pathwayMap['id'] == cleanPathwayId) {
        pathwayMap['status'] = status.name;
        pathwayMap['updatedAt'] = nowIso;
        updated = true;
        break;
      }
    }

    if (!updated) {
      throw StateError('Pathway "$cleanPathwayId" not found for user.');
    }

    await _writeRecords(cleanUid, records);
    _notify(cleanUid, records);
  }

  @override
  Future<void> updateTask(String uid, String pathwayId, Task task) async {
    final cleanUid = uid.trim();
    final cleanPathwayId = pathwayId.trim();
    if (cleanUid.isEmpty || cleanPathwayId.isEmpty) {
      throw ArgumentError('uid and pathwayId must not be empty.');
    }

    final records = await _readRecords(cleanUid);
    var updated = false;
    final nowIso = _clock().toIso8601String();

    for (final record in records) {
      final pathwayMap = record['pathway'];
      if (pathwayMap is! Map || pathwayMap['id'] != cleanPathwayId) {
        continue;
      }
      final tasksRaw = record['tasks'];
      if (tasksRaw is! List) break;
      for (var i = 0; i < tasksRaw.length; i++) {
        final taskMap = tasksRaw[i];
        if (taskMap is Map && taskMap['taskId'] == task.taskId) {
          final merged = Map<String, dynamic>.from(taskMap)
            ..addAll(task.toJson())
            ..['pathwayId'] = cleanPathwayId
            ..['updatedAt'] = nowIso;
          if (task.completedAt == null) merged.remove('completedAt');
          if (task.customReminderTime == null) {
            merged.remove('customReminderTime');
          }
          tasksRaw[i] = merged;
          updated = true;
          break;
        }
      }
      if (updated) {
        pathwayMap['updatedAt'] = nowIso;
        pathwayMap['completedTaskCount'] = tasksRaw
            .whereType<Map>()
            .where((t) => t['isCompleted'] == true)
            .length;
      }
      break;
    }

    if (!updated) {
      throw StateError('Task "${task.taskId}" not found for pathway.');
    }

    await _writeRecords(cleanUid, records);
    _notify(cleanUid, records);
  }

  @override
  Future<void> deletePathway(String uid, String pathwayId) async {
    final cleanUid = uid.trim();
    final cleanPathwayId = pathwayId.trim();
    if (cleanUid.isEmpty || cleanPathwayId.isEmpty) {
      throw ArgumentError('uid and pathwayId must not be empty.');
    }

    final records = await _readRecords(cleanUid);
    records.removeWhere((record) {
      final pathwayMap = record['pathway'];
      return pathwayMap is Map && pathwayMap['id'] == cleanPathwayId;
    });

    await _writeRecords(cleanUid, records);
    _notify(cleanUid, records);
  }

  void dispose() {
    for (final controller in _controllers.values) {
      controller.close();
    }
    _controllers.clear();
  }

  void _notify(String uid, List<Map<String, dynamic>> records) {
    final controller = _controllers[uid];
    if (controller == null || controller.isClosed) return;
    controller.add(_decodeRecords(uid, records));
  }

  List<PersistedPathway> _decodeRecords(
    String uid,
    List<Map<String, dynamic>> records,
  ) {
    final decoded = <PersistedPathway>[];
    for (final record in records) {
      final pathwayRaw = record['pathway'];
      if (pathwayRaw is! Map) continue;
      final pathwayData = Map<String, dynamic>.from(pathwayRaw);
      final pathwayId = (pathwayData['id'] as String?) ?? '';
      if (pathwayId.isEmpty) continue;

      final tasksRaw = record['tasks'];
      final taskDocs = tasksRaw is Iterable
          ? tasksRaw
                .whereType<Map>()
                .map((t) => Map<String, dynamic>.from(t))
                .toList()
          : const <Map<String, dynamic>>[];

      decoded.add(
        _reconstructPersistedPathway(
          pathwayId: pathwayId,
          uid: uid,
          pathwayData: pathwayData,
          taskDocs: taskDocs,
        ),
      );
    }

    decoded.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return List<PersistedPathway>.unmodifiable(decoded);
  }

  Future<List<Map<String, dynamic>>> _readRecords(String uid) async {
    final store = await _resolvePrefs();
    final key = storageKeyFor(uid);
    final raw = store?.getString(key);
    if (raw == null || raw.isEmpty) {
      final cached = _memoryFallback[uid];
      if (cached == null) return <Map<String, dynamic>>[];
      return cached
          .map(
            (item) => Map<String, dynamic>.from(jsonDecode(jsonEncode(item))),
          )
          .toList();
    }

    try {
      final parsed = jsonDecode(raw);
      if (parsed is Iterable) {
        return parsed
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      }
    } catch (_) {
      // Treat corrupted local mock storage as empty rather than crashing.
    }
    return <Map<String, dynamic>>[];
  }

  Future<void> _writeRecords(
    String uid,
    List<Map<String, dynamic>> records,
  ) async {
    _memoryFallback[uid] = records
        .map((item) => Map<String, dynamic>.from(jsonDecode(jsonEncode(item))))
        .toList();
    final store = await _resolvePrefs();
    if (store != null) {
      await store.setString(storageKeyFor(uid), jsonEncode(records));
    }
  }

  Future<SharedPreferences?> _resolvePrefs() async {
    if (prefs != null) return prefs;
    try {
      return await SharedPreferences.getInstance();
    } catch (_) {
      return null;
    }
  }
}

DateTime _defaultUtcClock() => DateTime.now().toUtc();

String _sanitizeTaskDocId(
  String rawTaskId, {
  required int phaseNumber,
  required int orderIndex,
}) {
  final sanitized = _sanitizeIdSegment(rawTaskId);
  if (sanitized.isEmpty) {
    return 'p${phaseNumber}_t$orderIndex';
  }
  return sanitized;
}

String _sanitizeIdSegment(String raw) {
  final cleaned = raw
      .trim()
      .replaceAll('/', '_')
      .replaceAll(RegExp(r'\s+'), '_')
      .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '');
  if (cleaned.isEmpty) return '';
  return cleaned.length > 48 ? cleaned.substring(0, 48) : cleaned;
}

int? _asInt(Object? value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value.trim());
  return null;
}

DateTime? _parseDateTime(Object? value) {
  if (value is DateTime) return value;
  if (value is Timestamp) return value.toDate();
  if (value is String && value.isNotEmpty) return DateTime.tryParse(value);
  if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
  return null;
}
