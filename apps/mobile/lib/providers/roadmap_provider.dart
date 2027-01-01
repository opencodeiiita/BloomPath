import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:bloompath/models/roadmap.dart';
import 'package:bloompath/models/task.dart';
import 'package:bloompath/providers/auth_provider.dart';
import 'package:bloompath/providers/theme_provider.dart';
import 'package:bloompath/services/firestore_service.dart';

/// Exposes the active [PathwayPersistenceService] ([MockFirestoreService] when
/// `USE_MOCK_AI=true` or Firebase is not initialized, [FirestoreService]
/// otherwise).
final firestoreServiceProvider = Provider<PathwayPersistenceService>((ref) {
  final prefs = ref.watch(sharedPreferencesProvider);
  if (shouldUseMockPersistence()) {
    final service = MockFirestoreService(prefs: prefs);
    ref.onDispose(service.dispose);
    return service;
  }
  return FirestoreService();
});

/// Reactive pathway state for the currently authenticated user.
@immutable
class RoadmapState {
  const RoadmapState({
    this.pathways = const <PersistedPathway>[],
    this.isLoading = false,
    this.isMutating = false,
    this.errorMessage,
  });

  final List<PersistedPathway> pathways;
  final bool isLoading;
  final bool isMutating;
  final String? errorMessage;

  List<PersistedPathway> get activePathways =>
      List<PersistedPathway>.unmodifiable(
        pathways.where((pathway) => pathway.status == PathwayStatus.active),
      );

  List<PersistedPathway> get pausedPathways =>
      List<PersistedPathway>.unmodifiable(
        pathways.where((pathway) => pathway.status == PathwayStatus.paused),
      );

  List<PersistedPathway> get archivedPathways =>
      List<PersistedPathway>.unmodifiable(
        pathways.where((pathway) => pathway.status == PathwayStatus.archived),
      );

  List<PersistedPathway> get completedPathways =>
      List<PersistedPathway>.unmodifiable(
        pathways.where((pathway) => pathway.status == PathwayStatus.completed),
      );

  List<Task> get activeTasks => List<Task>.unmodifiable(
    activePathways.expand((pathway) => pathway.allTasks),
  );

  /// Returns all persisted tasks belonging to [pathwayId] in order.
  List<Task> tasksForPathway(String pathwayId) {
    for (final pathway in pathways) {
      if (pathway.id == pathwayId) {
        return pathway.allTasks;
      }
    }
    return const <Task>[];
  }

  RoadmapState copyWith({
    List<PersistedPathway>? pathways,
    bool? isLoading,
    bool? isMutating,
    String? errorMessage,
    bool clearError = false,
  }) {
    return RoadmapState(
      pathways: pathways ?? this.pathways,
      isLoading: isLoading ?? this.isLoading,
      isMutating: isMutating ?? this.isMutating,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

/// Manages persisted user pathways and tasks integrated with [authStateProvider].
class RoadmapNotifier extends Notifier<RoadmapState> {
  StreamSubscription<List<PersistedPathway>>? _subscription;
  int _generation = 0;

  @override
  RoadmapState build() {
    final generation = ++_generation;
    var disposed = false;

    _subscription?.cancel();
    _subscription = null;

    ref.onDispose(() {
      disposed = true;
      _subscription?.cancel();
      _subscription = null;
    });

    final authAsync = ref.watch(authStateProvider);
    final service = ref.watch(firestoreServiceProvider);

    if (authAsync.isLoading) {
      return const RoadmapState(isLoading: true);
    }

    final user = authAsync.valueOrNull;
    if (user == null || user.id.trim().isEmpty) {
      return const RoadmapState(
        pathways: <PersistedPathway>[],
        isLoading: false,
      );
    }

    final uid = user.id.trim();
    _subscription = service
        .watchPathways(uid)
        .listen(
          (items) {
            if (disposed || generation != _generation) return;
            state = state.copyWith(
              pathways: List<PersistedPathway>.unmodifiable(items),
              isLoading: false,
              clearError: true,
            );
          },
          onError: (Object error, StackTrace _) {
            if (disposed || generation != _generation) return;
            state = state.copyWith(
              isLoading: false,
              errorMessage: 'Could not load your saved pathways.',
            );
          },
        );

    return const RoadmapState(isLoading: true);
  }

  /// Starts [roadmap] for the signed-in user and persists it atomically.
  Future<PersistedPathway> startPathway(
    Roadmap roadmap, {
    String source = 'template',
  }) async {
    final uid = _requireSignedInUid();
    final service = ref.read(firestoreServiceProvider);

    state = state.copyWith(isMutating: true, clearError: true);
    try {
      final saved = await service.saveRoadmap(uid, roadmap, source: source);
      final merged = <PersistedPathway>[
        saved,
        ...state.pathways.where((item) => item.id != saved.id),
      ];
      state = state.copyWith(
        pathways: List<PersistedPathway>.unmodifiable(merged),
        isLoading: false,
        isMutating: false,
        clearError: true,
      );
      return saved;
    } catch (error) {
      state = state.copyWith(
        isMutating: false,
        errorMessage: _friendlyError(
          error,
          fallback: 'Could not start pathway.',
        ),
      );
      rethrow;
    }
  }

  /// Archives [pathwayId] while preserving its task subcollection.
  Future<void> archivePathway(String pathwayId) =>
      _updateStatus(pathwayId, PathwayStatus.archived);

  Future<void> pausePathway(String pathwayId) =>
      _updateStatus(pathwayId, PathwayStatus.paused);

  Future<void> resumePathway(String pathwayId) =>
      _updateStatus(pathwayId, PathwayStatus.active);

  Future<void> _updateStatus(String pathwayId, PathwayStatus status) async {
    final uid = _requireSignedInUid();
    final service = ref.read(firestoreServiceProvider);

    final current = state.pathways.where((item) => item.id == pathwayId);
    if (current.isEmpty) throw StateError('Pathway no longer exists.');
    if (status == PathwayStatus.paused &&
            current.first.status != PathwayStatus.active ||
        status == PathwayStatus.active &&
            current.first.status != PathwayStatus.paused) {
      throw StateError('Cannot change this pathway to that status.');
    }
    final generation = _generation;
    state = state.copyWith(isMutating: true, clearError: true);
    try {
      await service.updatePathwayStatus(uid, pathwayId, status);
      if (generation != _generation) return;
      final now = DateTime.now().toUtc();
      final updated = state.pathways
          .map(
            (item) => item.id == pathwayId
                ? item.copyWith(status: status, updatedAt: now)
                : item,
          )
          .toList();
      state = state.copyWith(
        pathways: List<PersistedPathway>.unmodifiable(updated),
        isMutating: false,
        clearError: true,
      );
    } catch (error) {
      if (generation != _generation) rethrow;
      state = state.copyWith(
        isMutating: false,
        errorMessage: _friendlyError(
          error,
          fallback: 'Could not update pathway status.',
        ),
      );
      rethrow;
    }
  }

  /// Deletes [pathwayId] and its tasks subcollection.
  Future<void> deletePathway(String pathwayId) async {
    final uid = _requireSignedInUid();
    final service = ref.read(firestoreServiceProvider);

    state = state.copyWith(isMutating: true, clearError: true);
    try {
      await service.deletePathway(uid, pathwayId);
      final remaining = state.pathways
          .where((item) => item.id != pathwayId)
          .toList();
      state = state.copyWith(
        pathways: List<PersistedPathway>.unmodifiable(remaining),
        isMutating: false,
        clearError: true,
      );
    } catch (error) {
      state = state.copyWith(
        isMutating: false,
        errorMessage: _friendlyError(
          error,
          fallback: 'Could not delete pathway.',
        ),
      );
      rethrow;
    }
  }

  /// Re-fetches all persisted pathways for the active user.
  Future<void> refresh() async {
    final uid = ref.read(authStateProvider).valueOrNull?.id.trim();
    if (uid == null || uid.isEmpty) return;

    final service = ref.read(firestoreServiceProvider);
    state = state.copyWith(isLoading: true, clearError: true);
    try {
      final items = await service.fetchPathways(uid);
      state = state.copyWith(
        pathways: List<PersistedPathway>.unmodifiable(items),
        isLoading: false,
        clearError: true,
      );
    } catch (error) {
      state = state.copyWith(
        isLoading: false,
        errorMessage: _friendlyError(
          error,
          fallback: 'Could not refresh pathways.',
        ),
      );
    }
  }

  String _requireSignedInUid() {
    final uid = ref.read(authStateProvider).valueOrNull?.id.trim();
    if (uid == null || uid.isEmpty) {
      throw StateError('Please sign in before managing pathways.');
    }
    return uid;
  }

  String _friendlyError(Object error, {required String fallback}) {
    if (error is StateError) return error.message;
    return fallback;
  }
}

final roadmapProvider = NotifierProvider<RoadmapNotifier, RoadmapState>(
  RoadmapNotifier.new,
);
